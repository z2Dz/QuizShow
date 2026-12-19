using Microsoft.JSInterop;

namespace QuizShow.Services;

/// <summary>
/// Sons, narrador e efeitos visuais (implementados em wwwroot/js/show.js).
/// As preferências (som e narrador ligados/desligados) ficam no localStorage.
/// </summary>
public sealed class ShowService(IJSRuntime js)
{
    const string ChaveSom = "quizshow.som";
    const string ChaveNarrador = "quizshow.narrador";
    const string ChaveBoneco = "quizshow.boneco";
    const string ChaveAvatar = "quizshow.avatar";
    bool carregado;

    public bool Som { get; private set; } = true;
    public bool Narrador { get; private set; } = true;
    /// <summary>Mostrar o pinguim apresentador.</summary>
    public bool Boneco { get; private set; } = true;
    /// <summary>Avatar guardado no aparelho (aparece no topo).</summary>
    public string? Avatar { get; private set; }
    public event Action? Mudou;

    // No Blazor WebAssembly as chamadas JS podem ser síncronas (mais rápido para efeitos).
    IJSInProcessRuntime JsSync => (IJSInProcessRuntime)js;

    public void Carregar()
    {
        if (carregado) return;
        carregado = true;
        try
        {
            Som = JsSync.Invoke<string?>("localStorage.getItem", ChaveSom) != "0";
            Narrador = JsSync.Invoke<string?>("localStorage.getItem", ChaveNarrador) != "0";
            Boneco = JsSync.Invoke<string?>("localStorage.getItem", ChaveBoneco) != "0";
            Avatar = JsSync.Invoke<string?>("localStorage.getItem", ChaveAvatar);
        }
        catch { /* sem localStorage: fica tudo ligado */ }
        Aplicar();
    }

    public void DefinirAvatar(string? id)
    {
        Avatar = id;
        try { JsSync.InvokeVoid("localStorage.setItem", ChaveAvatar, id ?? ""); } catch { /* sem localStorage */ }
        Mudou?.Invoke();
    }

    public void AlternarSom()
    {
        Som = !Som;
        Salvar(ChaveSom, Som);
        Aplicar();
        if (Som) Tocar("entrou");
    }

    public void AlternarNarrador()
    {
        Narrador = !Narrador;
        Salvar(ChaveNarrador, Narrador);
        Aplicar();
        if (Narrador) Narrar("Narrador ligado!");
    }

    /// <summary>Vozes em português do aparelho, da mais natural para a mais robótica.</summary>
    public List<VozNarrador> ListarVozes()
    {
        try { return JsSync.Invoke<List<VozNarrador>>("show.vozes") ?? new(); }
        catch { return new(); }
    }

    public void DefinirVoz(string nome)
    {
        Chamar("show.definirVoz", nome);
        TestarVoz();
    }

    public double Velocidade
    {
        get { try { return JsSync.Invoke<double>("show.velocidade"); } catch { return 1; } }
        set => Chamar("show.definirVelocidade", value);
    }

    /// <summary>Volume do narrador, de 0 a 1 (os efeitos sonoros não mudam).</summary>
    public double VolumeNarrador
    {
        get { try { return JsSync.Invoke<double>("show.volumeNarrador"); } catch { return 1; } }
        set => Chamar("show.definirVolumeNarrador", value);
    }

    public void TestarVoz() => Chamar("show.testarVoz");

    /// <summary>Situação da voz IA (Piper rodando no navegador).</summary>
    public EstadoVozIA VozIA
    {
        get
        {
            try { return JsSync.Invoke<EstadoVozIA>("show.vozIA"); }
            catch { return new EstadoVozIA(false, "indisponivel", null, false, 0); }
        }
    }

    public void DefinirVozIA(bool ligar) => Chamar("show.definirVozIA", ligar);

    public void AlternarBoneco()
    {
        Boneco = !Boneco;
        Salvar(ChaveBoneco, Boneco);
        Mudou?.Invoke();
    }

    public void Tocar(string som) => Chamar("show.tocar", som);
    /// <summary>Toca o som de cada item usado, um depois do outro.</summary>
    public void TocarItens(string[] itens) => Chamar("show.tocarItens", (object)itens);
    public void Narrar(string texto) => Chamar("show.narrar", texto);
    /// <summary>Fala quando o narrador terminar o que está dizendo (não corta a fala atual).</summary>
    public void NarrarDepois(string texto) => Chamar("show.narrarDepois", texto);
    public void Calar() => Chamar("show.calar");
    public void Confete(int quantidade = 140) => Chamar("show.confete", quantidade);
    /// <summary>Itens: manchas de tinta sobre a cruz de respostas (o jogador limpa esfregando).</summary>
    public void Tinta() => Chamar("show.tinta", ".cruz");
    public void LimparTinta() => Chamar("show.limparTinta");
    public void Vibrar(int ms) => Chamar("show.vibrar", ms);

    /// <summary>Roubo: animação do ímã puxando os pontos (ladrao, vitima: CenaJogador).</summary>
    public void CenaRoubo(CenaJogador ladrao, CenaJogador vitima, int quantidade) =>
        Chamar("show.cenaRoubo", new { ladrao, vitima, qtd = quantidade });

    /// <summary>Batata quente: a bomba voa de um jogador para o outro (para = null: ficou) e pode explodir.</summary>
    public void CenaBatata(CenaJogador de, CenaJogador? para, CenaJogador? explodiu, int perda) =>
        Chamar("show.cenaBatata", new { de, para, explodiu, perda });

    /// <summary>Sobrevivência: animação do ataque (e do fantasma, se o alvo foi eliminado).</summary>
    public void CenaEliminacao(CenaJogador atacante, CenaJogador vitima, bool eliminado) =>
        Chamar("show.cenaEliminacao", new { atacante, vitima, eliminado });
    public void AnimarPlacar() => Chamar("show.flip", ".placar, .placar-lateral");
    public void AvisarSeSomBloqueado() => Chamar("show.avisarSeBloqueado");

    public async Task<bool> CompartilharAsync(string titulo, string texto, string url)
    {
        try { return await js.InvokeAsync<bool>("show.compartilhar", titulo, texto, url); }
        catch { return false; }
    }

    void Aplicar()
    {
        Chamar("show.configurar", Som, Narrador);
        Mudou?.Invoke();
    }

    void Salvar(string chave, bool valor) => Chamar("localStorage.setItem", chave, valor ? "1" : "0");

    void Chamar(string funcao, params object?[] args)
    {
        try { JsSync.InvokeVoid(funcao, args); }
        catch { /* efeito é enfeite: nunca pode derrubar o jogo */ }
    }
}

/// <summary>Jogador numa cena animada: nome, foto (ou inicial e cor).</summary>
public sealed record CenaJogador(
    [property: System.Text.Json.Serialization.JsonPropertyName("nome")] string Nome,
    [property: System.Text.Json.Serialization.JsonPropertyName("img")] string? Img,
    [property: System.Text.Json.Serialization.JsonPropertyName("inicial")] string Inicial,
    [property: System.Text.Json.Serialization.JsonPropertyName("cor")] string Cor);

public sealed record VozNarrador(
    [property: System.Text.Json.Serialization.JsonPropertyName("nome")] string Nome,
    [property: System.Text.Json.Serialization.JsonPropertyName("rotulo")] string Rotulo,
    [property: System.Text.Json.Serialization.JsonPropertyName("atual")] bool Atual);

public sealed record EstadoVozIA(
    [property: System.Text.Json.Serialization.JsonPropertyName("ligada")] bool Ligada,
    [property: System.Text.Json.Serialization.JsonPropertyName("estado")] string Estado,
    [property: System.Text.Json.Serialization.JsonPropertyName("erro")] string? Erro,
    [property: System.Text.Json.Serialization.JsonPropertyName("suportada")] bool Suportada,
    [property: System.Text.Json.Serialization.JsonPropertyName("progresso")] double Progresso);
