using QuizShow.Models;
using Supabase.Gotrue;
using Supabase.Gotrue.Exceptions;

namespace QuizShow.Services;

/// <summary>
/// Conta do jogador e painel do admin. Quem joga como convidado (anônimo) pode criar
/// conta com e-mail e senha: o usuário continua o mesmo, então o histórico vai junto.
/// </summary>
public sealed class ContaService(Supabase.Client sb, GameService game)
{
    static Dictionary<string, object> Vazio => new();

    public bool Convidado => sb.Auth.CurrentUser?.IsAnonymous != false;

    public async Task<Perfil> PerfilAsync()
    {
        await game.GarantirLoginAsync();
        var r = await sb.Rpc<List<Perfil>>("meu_perfil", Vazio);
        return r?.FirstOrDefault() ?? new Perfil();
    }

    public async Task SalvarPerfilAsync(string nome, string? avatar)
    {
        await game.GarantirLoginAsync();
        await sb.Rpc("salvar_perfil", new Dictionary<string, object> { ["p_nome"] = nome, ["p_avatar"] = avatar ?? "" });
    }

    public async Task<Estatisticas> EstatisticasAsync()
    {
        var r = await sb.Rpc<List<Estatisticas>>("minhas_estatisticas", Vazio);
        return r?.FirstOrDefault() ?? new Estatisticas();
    }

    public async Task<List<PartidaJogada>> HistoricoAsync() =>
        await sb.Rpc<List<PartidaJogada>>("meu_historico", new Dictionary<string, object> { ["p_limite"] = 30 }) ?? new();

    /// <summary>
    /// Transforma o convidado em conta. Devolve false quando o Supabase pede para
    /// confirmar o e-mail antes (aí a senha é definida depois de confirmar).
    /// </summary>
    public async Task<bool> CriarContaAsync(string email, string senha)
    {
        await game.GarantirLoginAsync();
        var u = await sb.Auth.Update(new UserAttributes { Email = email.Trim() });
        if (!string.Equals(u?.Email, email.Trim(), StringComparison.OrdinalIgnoreCase)) return false;
        await sb.Auth.Update(new UserAttributes { Password = senha });
        await sb.Auth.RefreshSession();
        return true;
    }

    public async Task EntrarAsync(string email, string senha)
    {
        await game.GarantirLoginAsync();
        await sb.Auth.SignIn(email.Trim(), senha);
    }

    public async Task SairAsync()
    {
        await sb.Auth.SignOut();
        await sb.Auth.SignInAnonymously();
    }

    // ---------- admin ----------

    public async Task<AdminResumo> AdminResumoAsync() =>
        (await sb.Rpc<List<AdminResumo>>("admin_resumo", Vazio))?.FirstOrDefault() ?? new();

    public async Task<List<AdminSala>> AdminSalasAsync(bool todas) =>
        await sb.Rpc<List<AdminSala>>("admin_salas", new Dictionary<string, object> { ["p_todas"] = todas }) ?? new();

    public async Task<List<AdminJogador>> AdminJogadoresAsync(Guid sala) =>
        await sb.Rpc<List<AdminJogador>>("admin_jogadores", new Dictionary<string, object> { ["p_sala"] = sala }) ?? new();

    public async Task<AdminPergunta?> AdminPerguntaAsync(Guid sala) =>
        (await sb.Rpc<List<AdminPergunta>>("admin_pergunta", new Dictionary<string, object> { ["p_sala"] = sala }))?.FirstOrDefault();

    public async Task<List<AdminEvento>> AdminEventosAsync(Guid sala) =>
        await sb.Rpc<List<AdminEvento>>("admin_eventos", new Dictionary<string, object> { ["p_sala"] = sala }) ?? new();

    /// <summary>Mensagem amigável para erros de login e cadastro.</summary>
    public static string Mensagem(Exception ex)
    {
        var m = ex is GotrueException g ? g.Message : GameService.Mensagem(ex);
        var t = m.ToLowerInvariant();
        if (t.Contains("invalid login credentials")) return "E-mail ou senha errados.";
        if (t.Contains("already") && (t.Contains("registered") || t.Contains("exists"))) return "Esse e-mail já tem conta. Use \"Entrar\".";
        if (t.Contains("password") && (t.Contains("at least") || t.Contains("weak") || t.Contains("short"))) return "Senha fraca: use pelo menos 6 caracteres.";
        if (t.Contains("email") && t.Contains("invalid")) return "Esse e-mail não parece válido.";
        if (t.Contains("not confirmed")) return "Confirme seu e-mail pelo link que enviamos antes de entrar.";
        if (t.Contains("rate limit") || t.Contains("too many")) return "Muitas tentativas. Espere um pouco e tente de novo.";
        if (t.Contains("só para admins")) return "Só para admins.";
        return m;
    }
}
