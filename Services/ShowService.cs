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
    bool carregado;

    public bool Som { get; private set; } = true;
    public bool Narrador { get; private set; } = true;
    /// <summary>Mostrar o pinguim apresentador.</summary>
    public bool Boneco { get; private set; } = true;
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
        }
        catch { /* sem localStorage: fica tudo ligado */ }
        Aplicar();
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
    public void Narrar(string texto) => Chamar("show.narrar", texto);
    public void Calar() => Chamar("show.calar");
    public void Confete(int quantidade = 140) => Chamar("show.confete", quantidade);
    public void Vibrar(int ms) => Chamar("show.vibrar", ms);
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
