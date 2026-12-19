using System.Text.Json.Serialization;
using Supabase.Postgrest.Attributes;
using Supabase.Postgrest.Models;

namespace QuizShow.Models;

/// <summary>Linha da tabela "salas" (leitura liberada pela RLS; escrita só pelas funções SQL).</summary>
[Table("salas")]
public class Sala : BaseModel
{
    [PrimaryKey("id", false)] public Guid Id { get; set; }
    [Column("codigo")] public string Codigo { get; set; } = "";
    [Column("host_id")] public Guid HostId { get; set; }
    [Column("estado")] public string Estado { get; set; } = EstadoSala.Lobby;
    [Column("perguntas_ids")] public List<long> PerguntasIds { get; set; } = new();
    [Column("indice")] public int Indice { get; set; } = -1;
    [Column("pergunta_inicio")] public DateTimeOffset? PerguntaInicio { get; set; }
    [Column("pergunta_fim")] public DateTimeOffset? PerguntaFim { get; set; }
    [Column("meta_pontos")] public int MetaPontos { get; set; }
    [Column("por_rodada")] public int PorRodada { get; set; } = 5;
    [Column("rodada")] public int Rodada { get; set; } = -1;
    [Column("modos")] public List<string> Modos { get; set; } = new();
    [Column("categorias")] public List<string> Categorias { get; set; } = new();
    [Column("resolvida")] public int Resolvida { get; set; } = -1;
    [Column("temas_opcoes")] public List<string> TemasOpcoes { get; set; } = new();
    [Column("escolhe_tema")] public Guid? EscolheTema { get; set; }
    /// <summary>Batata quente: quem está com a bomba (só ele responde).</summary>
    [Column("batata")] public Guid? Batata { get; set; }
    /// <summary>Aposta (1) / Duelo (2): quem responde a pergunta atual.</summary>
    [Column("escalados")] public List<Guid> Escalados { get; set; } = new();
    /// <summary>Modo de vitória: pontos | ultimo | matamata.</summary>
    [Column("vitoria")] public string Vitoria { get; set; } = ModosVitoria.Pontos;
    /// <summary>Itens de sabotagem ligados.</summary>
    [Column("itens")] public bool Itens { get; set; }
    /// <summary>Modos de rodada e itens ligados pelo host (nulo = todos).</summary>
    [Column("modos_permitidos")] public List<string>? ModosPermitidos { get; set; }
    [Column("itens_permitidos")] public List<string>? ItensPermitidos { get; set; }
    /// <summary>Até quando dá para usar itens na pergunta atual.</summary>
    [Column("itens_ate")] public DateTimeOffset? ItensAte { get; set; }

    public int TotalRodadas => Modos.Count;
    public string ModoAtual => Rodada >= 0 && Rodada < Modos.Count ? Modos[Rodada] : "classica";
    public string TemaAtual => Rodada >= 0 && Rodada < Categorias.Count ? Categorias[Rodada] : "";
    public bool UltimoDePe => Vitoria == ModosVitoria.Ultimo;
    public bool MataMata => Vitoria == ModosVitoria.MataMata;
    /// <summary>Mata-mata: a última rodada (duelo) é a Grande final.</summary>
    public bool EhFinal(int rodada) => MataMata && rodada == Modos.Count - 1 && rodada < Modos.Count && Modos[rodada] == "duelo";
    /// <summary>Rodada dos itens: de 2 em 2 rodadas, nunca na Grande final (igual a rodada_de_itens no schema.sql).</summary>
    public bool RodadaDeItens(int rodada) => Itens && rodada % 2 == 1 && !(MataMata && rodada + 1 >= Modos.Count);
}

public static class EstadoSala
{
    public const string Lobby = "lobby";
    public const string Rodada = "rodada";
    public const string Pergunta = "pergunta";
    public const string Fim = "fim";
}

/// <summary>Resultado da função pergunta_atual (gabarito, pontos e eventos só depois da revelação).</summary>
public class PerguntaAtual
{
    [JsonPropertyName("indice")] public int Indice { get; set; }
    [JsonPropertyName("total")] public int Total { get; set; }
    [JsonPropertyName("rodada")] public int Rodada { get; set; }
    [JsonPropertyName("total_rodadas")] public int TotalRodadas { get; set; }
    [JsonPropertyName("modo")] public string Modo { get; set; } = "classica";
    [JsonPropertyName("categoria")] public string Categoria { get; set; } = "";
    [JsonPropertyName("numero_na_rodada")] public int NumeroNaRodada { get; set; }
    [JsonPropertyName("por_rodada")] public int PorRodada { get; set; }
    [JsonPropertyName("texto")] public string Texto { get; set; } = "";
    [JsonPropertyName("opcoes")] public string[] Opcoes { get; set; } = [];
    [JsonPropertyName("tempo_segundos")] public int TempoSegundos { get; set; }
    [JsonPropertyName("inicio")] public DateTimeOffset Inicio { get; set; }
    [JsonPropertyName("fim")] public DateTimeOffset Fim { get; set; }
    [JsonPropertyName("agora")] public DateTimeOffset Agora { get; set; }
    [JsonPropertyName("resposta_correta")] public int? RespostaCorreta { get; set; }
    [JsonPropertyName("minha_opcao")] public int? MinhaOpcao { get; set; }
    [JsonPropertyName("meus_pontos")] public int? MeusPontos { get; set; }
    [JsonPropertyName("eventos")] public string[] Eventos { get; set; } = [];
    [JsonPropertyName("fim_de_jogo")] public bool FimDeJogo { get; set; }
    /// <summary>Roubo / Sobrevivência: quem acertou primeiro e está escolhendo a vítima.</summary>
    [JsonPropertyName("escolhe_alvo")] public Guid? EscolheAlvo { get; set; }
    [JsonPropertyName("alvo_ate")] public DateTimeOffset? AlvoAte { get; set; }
    /// <summary>Quando a resposta foi revelada; o jogo avança sozinho 10 s depois.</summary>
    [JsonPropertyName("revelada_em")] public DateTimeOffset? ReveladaEm { get; set; }
    /// <summary>Itens: até quando dá para usar (antes do narrador ler).</summary>
    [JsonPropertyName("itens_ate")] public DateTimeOffset? ItensAte { get; set; }
    /// <summary>Itens que usaram em mim nesta pergunta.</summary>
    [JsonPropertyName("efeitos")] public string[] Efeitos { get; set; } = [];
    /// <summary>50/50: posições das respostas que somem para mim.</summary>
    [JsonPropertyName("ocultas")] public int[] Ocultas { get; set; } = [];
    /// <summary>Quem usou o quê em quem: "item|quem|alvo|id do alvo".</summary>
    [JsonPropertyName("sabotagens")] public string[] Sabotagens { get; set; } = [];

    public bool Revelada => RespostaCorreta is not null;
    public bool Acertei => Revelada && MinhaOpcao == RespostaCorreta;
    public bool UltimaDaRodada => NumeroNaRodada >= PorRodada;
}

/// <summary>Resultado da função placar.</summary>
public class ItemPlacar
{
    [JsonPropertyName("user_id")] public Guid UserId { get; set; }
    [JsonPropertyName("nome")] public string Nome { get; set; } = "";
    [JsonPropertyName("pontos")] public int Pontos { get; set; }
    [JsonPropertyName("respondeu")] public bool? RespondeuJson { get => Respondeu; set => Respondeu = value ?? false; }
    [JsonIgnore] public bool Respondeu { get; set; }
    [JsonPropertyName("vidas")] public int Vidas { get; set; }
    [JsonPropertyName("eliminado")] public bool? EliminadoJson { get => Eliminado; set => Eliminado = value ?? false; }
    [JsonIgnore] public bool Eliminado { get; set; }
    [JsonPropertyName("avatar")] public string? Avatar { get; set; }
    /// <summary>Quanto tempo levou para responder a pergunta atual (ms), se respondeu.</summary>
    [JsonPropertyName("tempo_ms")] public int? TempoMs { get; set; }
    /// <summary>Se acertou a pergunta atual (só depois da revelação).</summary>
    [JsonPropertyName("acertou")] public bool? Acertou { get; set; }
    /// <summary>Batata quente: está com a bomba.</summary>
    [JsonPropertyName("batata")] public bool? BatataJson { get => Batata; set => Batata = value ?? false; }
    [JsonIgnore] public bool Batata { get; set; }
    /// <summary>Já apertou "Próxima" depois da revelação.</summary>
    [JsonPropertyName("pronto")] public bool? ProntoJson { get => Pronto; set => Pronto = value ?? false; }
    [JsonIgnore] public bool Pronto { get; set; }
    /// <summary>Aposta / Duelo: foi escalado para responder.</summary>
    [JsonPropertyName("escalado")] public bool? EscaladoJson { get => Escalado; set => Escalado = value ?? false; }
    [JsonIgnore] public bool Escalado { get; set; }
    /// <summary>Aposta: "acerta" | "erra"; Duelo: id de quem vai vencer (o dos outros só depois que fecha).</summary>
    [JsonPropertyName("palpite")] public string? Palpite { get; set; }
    [JsonPropertyName("valor_aposta")] public int? ValorAposta { get; set; }
    /// <summary>Último de pé / Mata-mata: fora do jogo (continua assistindo).</summary>
    [JsonPropertyName("fora")] public bool? ForaJson { get => Fora; set => Fora = value ?? false; }
    [JsonIgnore] public bool Fora { get; set; }
    /// <summary>Em que pergunta (índice) saiu do jogo.</summary>
    [JsonPropertyName("fora_em")] public int? ForaEm { get; set; }
    /// <summary>Itens na mochila (todos veem os de todos).</summary>
    [JsonPropertyName("itens")] public List<string>? Itens { get; set; }
    [JsonPropertyName("qtd_itens")] public int QtdItens { get; set; }
    [JsonPropertyName("turbo")] public bool? TurboJson { get => Turbo; set => Turbo = value ?? false; }
    [JsonIgnore] public bool Turbo { get; set; }
}

/// <summary>Item de sabotagem (precisa bater com usar_item no schema.sql).</summary>
public sealed record Item(string Id, string Nome, string Icone, string Descricao, bool PrecisaAlvo, string Verbo);

public static class Itens
{
    public static readonly Item[] Todos =
    [
        new("congelar", "Congelar", "floco", "As respostas do alvo aparecem 3 segundos depois.", true, "congelou"),
        new("tinta", "Tinta", "gota", "Uma mancha cobre as respostas do alvo. Ele pode limpar esfregando.", true, "jogou tinta em"),
        new("embaralhar", "Embaralhar", "embaralhar", "No meio da pergunta, as respostas do alvo trocam de lugar.", true, "embaralhou"),
        new("silencio", "Silêncio", "mudo", "O narrador não lê a pergunta para o alvo.", true, "silenciou"),
        new("ladrao", "Ladrão", "mascara", "Rouba um item do alvo.", true, "roubou um item de"),
        new("cinquenta", "50/50", "metade", "Some com respostas erradas: sobram duas, uma delas é a certa.", false, "usou 50/50"),
        new("turbo", "Turbo", "foguete", "Seu próximo acerto vale o dobro.", false, "ligou o turbo"),
    ];

    public static Item Obter(string id) => Todos.FirstOrDefault(i => i.Id == id) ?? Todos[0];
}

/// <summary>Imagens de avatar (wwwroot/img/avatares/&lt;id&gt;.webp).</summary>
public static class Avatares
{
    public static readonly (string Id, string Nome)[] Todos =
    [
        ("burro", "Burro"), ("caramelo", "Caramelo"), ("melancia", "Melancia"), ("focinho", "Focinho"),
        ("moai", "Moai"), ("moai-terno", "Moai de terno"), ("pinguim", "Pinguim"), ("gala", "Galã"),
        ("ruivo", "Ruivo"), ("urso-charada", "Urso Charada"), ("urso-lutador", "Urso Lutador"),
        ("urso-heroi", "Urso Herói"), ("urso-terno", "Urso de Terno"),
        ("cavalo", "Cavalo"), ("gato-sabido", "Gato Sabido"), ("gato-relogio", "Gato Pontual"),
    ];

    public static bool Existe(string? id) => id is not null && Todos.Any(a => a.Id == id);
    public static string Url(string id) => $"img/avatares/{id}.webp";
}

/// <summary>Resultado da função listar_categorias.</summary>
public class Categoria
{
    [JsonPropertyName("categoria")] public string Nome { get; set; } = "";
    [JsonPropertyName("quantidade")] public int Quantidade { get; set; }
}

/// <summary>Nome, ícone e regra de cada modo de rodada (as regras valem de verdade no schema.sql).</summary>
/// <param name="Icone">Nome do ícone (Components/Icones.cs).</param>
public sealed record ModoRodada(string Id, string Nome, string Icone, string Regra);

public static class ModosRodada
{
    static readonly Dictionary<string, ModoRodada> todos = new[]
    {
        new ModoRodada("classica", "Clássica", "alvo",
            "Acertou, ganhou 100 pontos + até 50 de bônus por rapidez."),
        new ModoRodada("dobro", "Pontos em dobro", "moedas",
            "Todo acerto vale o dobro: 200 pontos + até 100 de bônus por rapidez. Hora da virada!"),
        new ModoRodada("roubo", "Roubo", "mascara",
            "Quem acertar primeiro encerra a pergunta e escolhe de quem roubar 100 pontos."),
        new ModoRodada("vidas", "Sobrevivência", "coracao",
            "Quem acertar primeiro encerra a pergunta e escolhe quem perde uma vida. " +
            "Sem vidas, está fora da rodada. O último sobrevivente ganha 300!"),
        new ModoRodada("simnao", "Sim ou Não", "polegar",
            "Só duas opções e 10 segundos para responder."),
        new ModoRodada("relampago", "Relâmpago", "raio",
            "Quem acertar primeiro leva 200 e a pergunta acaba na hora. Os outros não pontuam!"),
        new ModoRodada("tudo_ou_nada", "Tudo ou nada", "bomba",
            "Acertou: 150 + bônus. Errou ou não respondeu: perde 100."),
        new ModoRodada("batata", "Batata quente", "tnt",
            "Uma bomba fica com um jogador e só ele responde. Acertou: ganha 100 + bônus e passa a bomba " +
            "para o próximo. Errou: a bomba continua com ele. Na última pergunta da rodada ela explode " +
            "com quem estiver segurando: -200 pontos!"),
        new ModoRodada("aposta", "Aposta", "fichas",
            "A cada pergunta, um jogador da vez responde sozinho e vale 150 + bônus. Os outros têm 10 segundos " +
            "para apostar 100, 150, 200 ou 250 se ele vai acertar ou errar: acertou o palpite, ganha; errou, perde."),
        new ModoRodada("resgate", "Resgate", "coracao",
            "Aqui ninguém perde vida! Acertou, recupera uma vida, até 5. E quem estava fora volta para o jogo se acertar."),
        new ModoRodada("duelo", "Duelo", "espadas",
            "A cada pergunta, dois jogadores sorteados se enfrentam: quem acertar mais rápido leva 200. " +
            "Os outros têm 10 segundos para apostar no vencedor (100 a 250). Se ninguém acertar, as apostas voltam."),
    }.ToDictionary(m => m.Id);

    /// <summary>Todos os modos, na ordem da vitrine da tela inicial.</summary>
    public static readonly string[] Ordem = ["classica", "roubo", "vidas", "batata", "aposta", "duelo", "relampago", "tudo_ou_nada", "simnao", "dobro", "resgate"];

    /// <summary>Modos que podem ser sorteados em cada jeito de ganhar (iguais a modos_do_jogo no schema.sql, mais o Resgate).</summary>
    public static string[] Para(string vitoria) => vitoria switch
    {
        ModosVitoria.Ultimo => ["classica", "roubo", "vidas", "relampago", "tudo_ou_nada", "simnao", "dobro", "resgate"],
        ModosVitoria.MataMata => ["classica", "roubo", "relampago", "tudo_ou_nada", "simnao", "dobro"],
        _ => ["classica", "roubo", "vidas", "batata", "aposta", "duelo", "relampago", "tudo_ou_nada", "simnao", "dobro"],
    };

    /// <summary>Mata-mata: a última rodada é um duelo entre os dois finalistas.</summary>
    public static readonly ModoRodada GrandeFinal = new("duelo", "Grande final", "trofeu",
        "Os dois finalistas se enfrentam em todas as perguntas: quem acertar mais rápido vence o duelo. " +
        "Quem vencer mais duelos é o campeão! Quem está fora aposta no vencedor.");

    /// <summary>O modo da rodada, contando a Grande final do mata-mata.</summary>
    public static ModoRodada Da(Sala? sala, int rodada, string? id) =>
        sala is not null && sala.EhFinal(rodada) ? GrandeFinal : Obter(id);

    /// <summary>Modos em que alguns respondem e os outros apostam.</summary>
    public static bool TemApostas(string? id) => id is "aposta" or "duelo";

    /// <summary>Valores que dá para apostar (precisam bater com apostar() no schema.sql).</summary>
    public static readonly int[] ValoresAposta = [100, 150, 200, 250];

    public static ModoRodada Obter(string? id) =>
        id is not null && todos.TryGetValue(id, out var m) ? m : todos["classica"];
}

/// <summary>Como se ganha a partida (precisa bater com criar_sala no schema.sql).</summary>
public sealed record ModoVitoria(string Id, string Nome, string Icone, string Resumo, string Regra);

public static class ModosVitoria
{
    public const string Pontos = "pontos", Ultimo = "ultimo", MataMata = "matamata";

    public static readonly ModoVitoria[] Todos =
    [
        new(Pontos, "Mais pontos", "moedas", "Quem tiver mais pontos no fim",
            "Joguem todas as rodadas, sem limite de pontos: no fim, quem tiver mais pontos vence."),
        new(Ultimo, "Último de pé", "coracao", "5 vidas, o último vivo vence",
            "Todos começam com 5 vidas para o jogo todo. Errou ou não respondeu, perde uma vida. " +
            "Nas rodadas de Resgate dá para recuperar vidas e até voltar ao jogo. O último vivo vence!"),
        new(MataMata, "Mata-mata", "espadas", "Sai um por rodada, final no duelo",
            "No fim de cada rodada, quem tem menos pontos é eliminado e passa a torcer. " +
            "Quando sobram dois, vem a Grande final em duelo: quem vencer leva!"),
    ];

    public static ModoVitoria Obter(string? id) => Todos.FirstOrDefault(v => v.Id == id) ?? Todos[0];
}

/// <summary>Quantas rodadas o host pode escolher (precisam bater com criar_sala no schema.sql).</summary>
public static class Duracoes
{
    public static (int Rodadas, string Nome, string Icone)[] Para(string vitoria) => vitoria == ModosVitoria.Ultimo
        ? [(3, "rápida", "raio"), (5, "média", "fogo"), (7, "longa", "trofeu")]
        : [(7, "rápida", "raio"), (10, "média", "fogo"), (15, "longa", "trofeu")];
}

// ---------- Conta ----------

/// <summary>Resultado de meu_perfil.</summary>
public class Perfil
{
    [JsonPropertyName("nome")] public string Nome { get; set; } = "";
    [JsonPropertyName("avatar")] public string? Avatar { get; set; }
    [JsonPropertyName("conta")] public bool? Conta { get; set; }
    [JsonPropertyName("email")] public string? Email { get; set; }
    [JsonPropertyName("admin")] public bool? Admin { get; set; }
    [JsonIgnore] public bool TemConta => Conta == true;
    [JsonIgnore] public bool EhAdmin => Admin == true;
}

/// <summary>Resultado de minhas_estatisticas.</summary>
public class Estatisticas
{
    [JsonPropertyName("partidas")] public int Partidas { get; set; }
    [JsonPropertyName("vitorias")] public int Vitorias { get; set; }
    [JsonPropertyName("podios")] public int Podios { get; set; }
    [JsonPropertyName("pontos_total")] public int PontosTotal { get; set; }
    [JsonPropertyName("maior_pontuacao")] public int MaiorPontuacao { get; set; }
    [JsonPropertyName("acertos")] public int Acertos { get; set; }
    [JsonPropertyName("respondidas")] public int Respondidas { get; set; }
    [JsonPropertyName("melhor_tema")] public string? MelhorTema { get; set; }
    [JsonPropertyName("melhor_tema_pct")] public int? MelhorTemaPct { get; set; }
    [JsonPropertyName("pior_tema")] public string? PiorTema { get; set; }
    [JsonPropertyName("pior_tema_pct")] public int? PiorTemaPct { get; set; }
    [JsonPropertyName("tempo_medio_ms")] public int? TempoMedioMs { get; set; }
    [JsonPropertyName("tempo_medio_acerto_ms")] public int? TempoMedioAcertoMs { get; set; }
    [JsonIgnore] public int PctAcertos => Respondidas == 0 ? 0 : (int)Math.Round(100.0 * Acertos / Respondidas);
}

/// <summary>Uma linha de meu_historico.</summary>
public class PartidaJogada
{
    [JsonPropertyName("sala_id")] public Guid SalaId { get; set; }
    [JsonPropertyName("codigo")] public string Codigo { get; set; } = "";
    [JsonPropertyName("terminou_em")] public DateTimeOffset TerminouEm { get; set; }
    [JsonPropertyName("vitoria")] public string Vitoria { get; set; } = "";
    [JsonPropertyName("rodadas")] public int Rodadas { get; set; }
    [JsonPropertyName("colocacao")] public int Colocacao { get; set; }
    [JsonPropertyName("total_jogadores")] public int TotalJogadores { get; set; }
    [JsonPropertyName("pontos")] public int Pontos { get; set; }
    [JsonPropertyName("acertos")] public int Acertos { get; set; }
    [JsonPropertyName("respondidas")] public int Respondidas { get; set; }
    [JsonPropertyName("vencedor")] public string Vencedor { get; set; } = "";
    [JsonPropertyName("jogadores")] public string[] Jogadores { get; set; } = [];
}

// ---------- Painel do admin ----------

public class AdminResumo
{
    [JsonPropertyName("salas_ao_vivo")] public int SalasAoVivo { get; set; }
    [JsonPropertyName("jogando_agora")] public int JogandoAgora { get; set; }
    [JsonPropertyName("partidas_hoje")] public int PartidasHoje { get; set; }
    [JsonPropertyName("jogadores_hoje")] public int JogadoresHoje { get; set; }
    [JsonPropertyName("contas")] public int Contas { get; set; }
    [JsonPropertyName("partidas_total")] public int PartidasTotal { get; set; }
}

public class AdminSala
{
    [JsonPropertyName("id")] public Guid Id { get; set; }
    [JsonPropertyName("codigo")] public string Codigo { get; set; } = "";
    [JsonPropertyName("estado")] public string Estado { get; set; } = "";
    [JsonPropertyName("vitoria")] public string Vitoria { get; set; } = "";
    [JsonPropertyName("itens")] public bool? Itens { get; set; }
    [JsonPropertyName("rodada")] public int Rodada { get; set; }
    [JsonPropertyName("total_rodadas")] public int TotalRodadas { get; set; }
    [JsonPropertyName("modo")] public string Modo { get; set; } = "";
    [JsonPropertyName("categoria")] public string Categoria { get; set; } = "";
    [JsonPropertyName("indice")] public int Indice { get; set; }
    [JsonPropertyName("total_perguntas")] public int TotalPerguntas { get; set; }
    [JsonPropertyName("jogadores")] public int Jogadores { get; set; }
    [JsonPropertyName("nomes")] public string[] Nomes { get; set; } = [];
    [JsonPropertyName("host")] public string? Host { get; set; }
    [JsonPropertyName("lider")] public string? Lider { get; set; }
    [JsonPropertyName("lider_pontos")] public int? LiderPontos { get; set; }
    [JsonPropertyName("criada_em")] public DateTimeOffset CriadaEm { get; set; }
    [JsonPropertyName("ultima_atividade")] public DateTimeOffset UltimaAtividade { get; set; }
    [JsonPropertyName("ao_vivo")] public bool? AoVivo { get; set; }
}

public class AdminJogador
{
    [JsonPropertyName("user_id")] public Guid UserId { get; set; }
    [JsonPropertyName("nome")] public string Nome { get; set; } = "";
    [JsonPropertyName("avatar")] public string? Avatar { get; set; }
    [JsonPropertyName("pontos")] public int Pontos { get; set; }
    [JsonPropertyName("vidas")] public int Vidas { get; set; }
    [JsonPropertyName("fora")] public bool? Fora { get; set; }
    [JsonPropertyName("itens")] public string[]? Itens { get; set; }
    [JsonPropertyName("turbo")] public bool? Turbo { get; set; }
    [JsonPropertyName("conta")] public bool? Conta { get; set; }
    [JsonPropertyName("host")] public bool? Host { get; set; }
    [JsonPropertyName("respondeu")] public bool? Respondeu { get; set; }
    [JsonPropertyName("opcao")] public int? Opcao { get; set; }
    [JsonPropertyName("acertou")] public bool? Acertou { get; set; }
    [JsonPropertyName("tempo_ms")] public int? TempoMs { get; set; }
}

public class AdminPergunta
{
    [JsonPropertyName("indice")] public int Indice { get; set; }
    [JsonPropertyName("rodada")] public int Rodada { get; set; }
    [JsonPropertyName("total_rodadas")] public int TotalRodadas { get; set; }
    [JsonPropertyName("modo")] public string Modo { get; set; } = "";
    [JsonPropertyName("categoria")] public string Categoria { get; set; } = "";
    [JsonPropertyName("numero_na_rodada")] public int NumeroNaRodada { get; set; }
    [JsonPropertyName("por_rodada")] public int PorRodada { get; set; }
    [JsonPropertyName("texto")] public string Texto { get; set; } = "";
    [JsonPropertyName("opcoes")] public string[] Opcoes { get; set; } = [];
    [JsonPropertyName("correta")] public int Correta { get; set; }
    [JsonPropertyName("inicio")] public DateTimeOffset Inicio { get; set; }
    [JsonPropertyName("fim")] public DateTimeOffset Fim { get; set; }
    [JsonPropertyName("agora")] public DateTimeOffset Agora { get; set; }
    [JsonPropertyName("revelada")] public bool? Revelada { get; set; }
    [JsonPropertyName("sabotagens")] public string[] Sabotagens { get; set; } = [];
}

public class AdminEvento
{
    [JsonPropertyName("indice")] public int Indice { get; set; }
    [JsonPropertyName("texto")] public string Texto { get; set; } = "";
    [JsonPropertyName("criada_em")] public DateTimeOffset CriadaEm { get; set; }
}
