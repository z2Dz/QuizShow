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

    public int TotalRodadas => Modos.Count;
    public string ModoAtual => Rodada >= 0 && Rodada < Modos.Count ? Modos[Rodada] : "classica";
    public string TemaAtual => Rodada >= 0 && Rodada < Categorias.Count ? Categorias[Rodada] : "";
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
    [JsonPropertyName("respondeu")] public bool Respondeu { get; set; }
    [JsonPropertyName("vidas")] public int Vidas { get; set; }
    [JsonPropertyName("eliminado")] public bool Eliminado { get; set; }
    [JsonPropertyName("avatar")] public string? Avatar { get; set; }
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
public sealed record ModoRodada(string Id, string Nome, string Icone, string Regra);

public static class ModosRodada
{
    static readonly Dictionary<string, ModoRodada> todos = new[]
    {
        new ModoRodada("classica", "Clássica", "🎯",
            "Acertou, ganhou 100 pontos + até 50 de bônus por rapidez."),
        new ModoRodada("dobro", "Pontos em dobro", "💰",
            "Rodada final: todo acerto vale o dobro. Hora da virada!"),
        new ModoRodada("roubo", "Roubo", "🦝",
            "Escolha um alvo: se acertar, rouba 100 pontos dele."),
        new ModoRodada("vidas", "Sobrevivência", "❤️",
            "Todos têm 3 vidas. Escolha um alvo: se acertar, tira uma vida dele. " +
            "Perdeu todas: eliminado da rodada e −100. Quem sobreviver ganha +100."),
        new ModoRodada("simnao", "Sim ou Não", "👍",
            "Só duas opções e 10 segundos para responder."),
        new ModoRodada("relampago", "Relâmpago", "⚡",
            "Quem acertar primeiro leva 200 e a pergunta acaba na hora. Os outros não pontuam!"),
        new ModoRodada("tudo_ou_nada", "Tudo ou nada", "💣",
            "Acertou: 150 + bônus. Errou ou não respondeu: perde 100."),
    }.ToDictionary(m => m.Id);

    public static ModoRodada Obter(string? id) =>
        id is not null && todos.TryGetValue(id, out var m) ? m : todos["classica"];
}

/// <summary>Metas que o host pode escolher (precisam bater com criar_sala no schema.sql).</summary>
public static class Metas
{
    public static readonly (int Pontos, int Rodadas, string Duracao)[] Opcoes =
    [
        (1000, 3, "rápida"),
        (2000, 5, "média"),
        (3000, 7, "longa"),
    ];
}
