using Microsoft.AspNetCore.Components.Web;
using Microsoft.AspNetCore.Components.WebAssembly.Hosting;
using Microsoft.JSInterop;
using QuizShow;
using QuizShow.Services;

var builder = WebAssemblyHostBuilder.CreateDefault(args);
builder.RootComponents.Add<App>("#app");
builder.RootComponents.Add<HeadOutlet>("head::after");

// URL e chave "anon" ficam em wwwroot/appsettings.json (são públicas; a segurança vem da RLS).
var config = new SupabaseConfig(
    builder.Configuration["Supabase:Url"] ?? "",
    builder.Configuration["Supabase:AnonKey"] ?? "");
builder.Services.AddSingleton(config);

builder.Services.AddSingleton(sp => new Supabase.Client(
    config.Valido ? config.Url : "https://nao-configurado.supabase.co",
    config.Valido ? config.AnonKey : "nao-configurado",
    new Supabase.SupabaseOptions
    {
        // O Realtime é conectado só ao entrar numa sala (GameService). Assim, se o
        // WebSocket falhar, o jogo segue funcionando pela recarga periódica.
        AutoConnectRealtime = false,
        AutoRefreshToken = true,
        SessionHandler = new SessaoLocalStorage(sp.GetRequiredService<IJSRuntime>()),
    }));

builder.Services.AddSingleton<GameService>();
builder.Services.AddSingleton<ShowService>();
builder.Services.AddSingleton<ContaService>();

await builder.Build().RunAsync();
