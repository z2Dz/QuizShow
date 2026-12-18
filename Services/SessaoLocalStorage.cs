using Microsoft.JSInterop;
using System.Text.Json;
using Supabase.Gotrue;
using Supabase.Gotrue.Interfaces;

namespace QuizShow.Services;

/// <summary>
/// Guarda a sessão do Supabase no localStorage do navegador, para o jogador
/// continuar sendo o mesmo usuário (anônimo) depois de recarregar a página.
/// </summary>
public sealed class SessaoLocalStorage(IJSRuntime js) : IGotrueSessionPersistence<Session>
{
    const string Chave = "quizshow.sessao";

    // No Blazor WebAssembly as chamadas JS podem ser síncronas.
    IJSInProcessRuntime JsSync => (IJSInProcessRuntime)js;

    public void SaveSession(Session session)
    {
        try { JsSync.InvokeVoid("localStorage.setItem", Chave, JsonSerializer.Serialize(session)); }
        catch { /* sem localStorage (ex.: navegação privada restrita): a sessão fica só na memória */ }
    }

    public void DestroySession()
    {
        try { JsSync.InvokeVoid("localStorage.removeItem", Chave); }
        catch { }
    }

    public Session? LoadSession()
    {
        try
        {
            var json = JsSync.Invoke<string?>("localStorage.getItem", Chave);
            return string.IsNullOrEmpty(json) ? null : JsonSerializer.Deserialize<Session>(json);
        }
        catch
        {
            return null; // sessão corrompida: começa do zero
        }
    }

    public Task SaveSessionAsync(Session session, CancellationToken cancellationToken = default)
    {
        SaveSession(session);
        return Task.CompletedTask;
    }

    public Task DestroySessionAsync(CancellationToken cancellationToken = default)
    {
        DestroySession();
        return Task.CompletedTask;
    }

    public Task<Session?> LoadSessionAsync(CancellationToken cancellationToken = default) =>
        Task.FromResult(LoadSession());
}
