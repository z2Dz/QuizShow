using System.Text.RegularExpressions;
using QuizShow.Models;
using Supabase.Realtime.PostgresChanges;
using static Supabase.Realtime.PostgresChanges.PostgresChangesOptions;

namespace QuizShow.Services;

/// <summary>
/// Estado do jogo no cliente. Toda regra (pontos, tempo, quem pode avançar)
/// roda no Supabase, nas funções de supabase/schema.sql. Aqui só chamamos
/// essas funções e ouvimos as mudanças em tempo real.
/// </summary>
public sealed class GameService(Supabase.Client sb, SupabaseConfig config, ILogger<GameService> log)
{
    bool logado;
    bool realtimeConectado;
    Supabase.Realtime.RealtimeChannel? canal;
    int visita;   // muda a cada entrada ou saída: quem saiu enquanto a sala carregava não mexe mais em nada

    public bool Configurado => config.Valido;
    public Sala? Sala { get; private set; }
    public PerguntaAtual? Pergunta { get; private set; }
    public List<ItemPlacar> Placar { get; private set; } = new();

    /// <summary>Diferença entre o relógio do servidor e o do aparelho.</summary>
    public TimeSpan DiferencaRelogio { get; private set; }
    public DateTimeOffset AgoraServidor => DateTimeOffset.UtcNow + DiferencaRelogio;

    public Guid? MeuId => Guid.TryParse(sb.Auth.CurrentUser?.Id, out var id) ? id : null;
    public bool SouHost => Sala is not null && Sala.HostId == MeuId;

    public event Action? Mudou;

    // ---------- Login ----------

    public async Task GarantirLoginAsync()
    {
        if (logado) return;
        await sb.InitializeAsync();
        if (sb.Auth.CurrentSession is null)
            await sb.Auth.SignInAnonymously();
        logado = true;
    }

    // ---------- Antes de entrar na sala ----------

    public async Task<List<Categoria>> ListarCategoriasAsync()
    {
        await GarantirLoginAsync();
        return await sb.Rpc<List<Categoria>>("listar_categorias", new Dictionary<string, object>()) ?? new();
    }

    public async Task<string> CriarSalaAsync(int rodadas, string apelido, string? avatar = null, string vitoria = ModosVitoria.Pontos, bool itens = false,
        string[]? modos = null, string[]? tiposItens = null)
    {
        await GarantirLoginAsync();
        var args = new Dictionary<string, object>
        {
            ["p_rodadas"] = rodadas,
            ["p_nome"] = apelido.Trim(),
            ["p_vitoria"] = vitoria,
            ["p_itens"] = itens,
        };
        if (avatar is not null) args["p_avatar"] = avatar;
        // sem lista = todos ligados
        if (modos is not null) args["p_modos"] = modos;
        if (tiposItens is not null) args["p_tipos_itens"] = tiposItens;
        return (await sb.Rpc<string>("criar_sala", args))!;
    }

    public async Task<string> EntrarSalaAsync(string codigo, string apelido, string? avatar = null)
    {
        await GarantirLoginAsync();
        var args = new Dictionary<string, object>
        {
            ["p_codigo"] = codigo.Trim().ToUpperInvariant(),
            ["p_nome"] = apelido.Trim(),
        };
        if (avatar is not null) args["p_avatar"] = avatar;
        return (await sb.Rpc<string>("entrar_sala", args))!;
    }

    // ---------- Dentro da sala ----------

    /// <summary>Abre a sala e começa a ouvir mudanças. Retorna false se o jogador não faz parte dela.</summary>
    public async Task<bool> AbrirSalaAsync(string codigo)
    {
        await GarantirLoginAsync();
        await SairDaSalaAsync();
        var minhaVisita = visita;

        codigo = codigo.Trim().ToUpperInvariant();
        var sala = await sb.From<Sala>().Where(s => s.Codigo == codigo).Single()
                   ?? throw new InvalidOperationException("Sala não encontrada.");
        if (minhaVisita != visita) return true;

        Sala = sala;
        await CarregarPlacarAsync();
        if (minhaVisita != visita) return true;
        if (!Placar.Any(j => j.UserId == MeuId))
        {
            Sala = null;
            Placar = new();
            return false;
        }

        if (sala.Estado == EstadoSala.Pergunta)
            await CarregarPerguntaAsync();
        if (minhaVisita != visita) return true;

        // Não espera o Realtime para mostrar a sala: se ele demorar, a recarga periódica cobre.
        _ = AssinarRealtimeAsync(sala.Id, minhaVisita);
        Mudou?.Invoke();
        return true;
    }

    public async Task SairDaSalaAsync()
    {
        visita++;
        if (canal is not null)
        {
            try { canal.Unsubscribe(); } catch (Exception ex) { log.LogWarning(ex, "Erro ao sair do canal"); }
            canal = null;
        }
        Sala = null;
        Pergunta = null;
        Placar = new();
    }

    /// <summary>
    /// Avança o jogo. Com estado/índice, só avança se o jogo ainda estiver nesse momento
    /// (todos os jogadores chamam quando o prazo acaba; o servidor avança uma vez só).
    /// </summary>
    public Task AvancarAsync(string? estado = null, int? indice = null)
    {
        var args = new Dictionary<string, object> { ["p_sala"] = Sala!.Id };
        if (estado is not null) { args["p_estado"] = estado; args["p_indice"] = indice ?? Sala.Indice; }
        return sb.Rpc("proxima_pergunta", args);
    }

    /// <summary>"Próxima": já vi a resposta. Quando todos confirmam, o servidor avança na hora.</summary>
    public async Task ConfirmarProximaAsync(int indice)
    {
        await sb.Rpc("confirmar_proxima", new Dictionary<string, object>
        {
            ["p_sala"] = Sala!.Id,
            ["p_indice"] = indice,
        });
        await CarregarPlacarAsync();
        Mudou?.Invoke();
    }

    /// <summary>Aposta / Duelo: palpite de quem está de fora (dá para trocar até as opções aparecerem).</summary>
    public async Task ApostarAsync(string palpite, int valor)
    {
        await sb.Rpc("apostar", new Dictionary<string, object>
        {
            ["p_sala"] = Sala!.Id,
            ["p_palpite"] = palpite,
            ["p_valor"] = valor,
        });
        await CarregarPlacarAsync();
        Mudou?.Invoke();
    }

    public async Task ResponderAsync(int opcao)
    {
        await sb.Rpc("responder", new Dictionary<string, object>
        {
            ["p_sala"] = Sala!.Id,
            ["p_opcao"] = opcao,
        });
        await CarregarPerguntaAsync();
        await CarregarPlacarAsync();
        Mudou?.Invoke();
    }

    /// <summary>Roubo / Sobrevivência: quem acertou primeiro escolhe a vítima.</summary>
    public async Task EscolherAlvoAsync(Guid alvo)
    {
        await sb.Rpc("escolher_alvo", new Dictionary<string, object> { ["p_sala"] = Sala!.Id, ["p_alvo"] = alvo });
        await AtualizarRodadaAsync();
    }

    /// <summary>Usa um item da mochila nos 3 s antes da pergunta.</summary>
    public async Task UsarItemAsync(string item, Guid? alvo)
    {
        var args = new Dictionary<string, object> { ["p_sala"] = Sala!.Id, ["p_item"] = item };
        if (alvo is { } a) args["p_alvo"] = a;
        await sb.Rpc("usar_item", args);
        await AtualizarRodadaAsync();
    }

    /// <summary>Quem foi sorteado escolhe o tema; a rodada começa na hora.</summary>
    public async Task EscolherTemaAsync(string tema)
    {
        await sb.Rpc("definir_tema", new Dictionary<string, object> { ["p_sala"] = Sala!.Id, ["p_tema"] = tema });
        await RecarregarSalaAsync();
    }

    /// <summary>Busca a sala de novo (usado quando chega aviso do Realtime e como reserva, a cada poucos segundos).</summary>
    public async Task RecarregarSalaAsync()
    {
        if (Sala is null) return;
        var id = Sala.Id;
        var nova = await sb.From<Sala>().Where(s => s.Id == id).Single();
        if (nova is null || Sala?.Id != id) return;

        var mudouRodada = nova.Estado != Sala.Estado || nova.Indice != Sala.Indice || nova.Rodada != Sala.Rodada
                          || nova.PerguntaFim != Sala.PerguntaFim || nova.Resolvida != Sala.Resolvida;
        Sala = nova;

        if (mudouRodada)
        {
            if (nova.Estado == EstadoSala.Pergunta) await CarregarPerguntaAsync();
            else Pergunta = null;
        }
        await CarregarPlacarAsync();
        Mudou?.Invoke();
    }

    /// <summary>Chamado quando o tempo acaba, para receber a resposta correta e o placar novo.</summary>
    public async Task AtualizarRodadaAsync()
    {
        await CarregarPerguntaAsync();
        await CarregarPlacarAsync();
        Mudou?.Invoke();
    }

    public double SegundosRestantes =>
        Pergunta is null ? 0 : Math.Max(0, (Pergunta.Fim - AgoraServidor).TotalSeconds);

    async Task CarregarPerguntaAsync()
    {
        if (Sala is null) return;
        var r = await sb.Rpc<List<PerguntaAtual>>("pergunta_atual",
            new Dictionary<string, object> { ["p_sala"] = Sala.Id });
        Pergunta = r?.FirstOrDefault();
        if (Pergunta is not null)
            DiferencaRelogio = Pergunta.Agora - DateTimeOffset.UtcNow;
    }

    async Task CarregarPlacarAsync()
    {
        if (Sala is null) return;
        Placar = await sb.Rpc<List<ItemPlacar>>("placar",
            new Dictionary<string, object> { ["p_sala"] = Sala.Id }) ?? new();
    }

    async Task AssinarRealtimeAsync(Guid salaId, int minhaVisita)
    {
        try
        {
            if (!realtimeConectado)
            {
                await sb.Realtime.ConnectAsync();
                realtimeConectado = true;
            }
            if (minhaVisita != visita) return;
            // Garante que o Realtime use o token do jogador (a RLS vale também para os avisos).
            if (sb.Auth.CurrentSession?.AccessToken is { } token)
                sb.Realtime.SetAuth(token);

            var novo = canal = sb.Realtime.Channel($"sala-{salaId}");
            novo.OnPostgresChange((_, _) => _ = AoMudarAsync(), ListenType.All,
                new PostgresChangesFilter { Schema = "public", Table = "salas", Filter = $"id=eq.{salaId}" });
            novo.OnPostgresChange((_, _) => _ = AoMudarAsync(), ListenType.All,
                new PostgresChangesFilter { Schema = "public", Table = "jogadores", Filter = $"sala_id=eq.{salaId}" });
            await novo.Subscribe();
        }
        catch (Exception ex)
        {
            // Sem Realtime o jogo continua funcionando pela recarga periódica da tela da sala.
            log.LogWarning(ex, "Não foi possível assinar o Realtime");
        }
    }

    async Task AoMudarAsync()
    {
        try { await RecarregarSalaAsync(); }
        catch (Exception ex) { log.LogWarning(ex, "Erro ao atualizar a sala"); }
    }

    // ---------- Utilidades ----------

    /// <summary>Extrai a mensagem amigável que as funções SQL mandam com "raise exception".</summary>
    public static string Mensagem(Exception ex)
    {
        if (ex is HttpRequestException) return "Sem conexão com o servidor. Verifique sua internet.";
        var m = Regex.Match(ex.Message, "\"message\"\\s*:\\s*\"((?:[^\"\\\\]|\\\\.)*)\"");
        return m.Success ? Regex.Unescape(m.Groups[1].Value) : ex.Message;
    }
}

public sealed record SupabaseConfig(string Url, string AnonKey)
{
    public bool Valido =>
        Uri.TryCreate(Url, UriKind.Absolute, out _) && !Url.Contains("SEU-PROJETO") &&
        !string.IsNullOrWhiteSpace(AnonKey) && !AnonKey.Contains("SUA-CHAVE");
}
