# QuizShow

Quiz multiplayer online, feito como PWA em Blazor WebAssembly (C#) com Supabase.

## Como configurar

1. Crie um projeto no [Supabase](https://supabase.com) (o plano grátis serve).
2. Em **Authentication → Sign In / Providers**, ative **Anonymous sign-ins**.
3. No **SQL Editor**, rode `supabase/schema.sql`, depois `supabase/seed.sql`, `supabase/seed_extra.sql` e `supabase/seed_temas.sql`
   (os dois seeds só uma vez; o schema pode ser rodado de novo sempre que mudar).
4. Em **Project Settings → API**, copie a **Project URL** e a chave **anon public** para
   `wwwroot/appsettings.json`. Nunca coloque a chave `service_role` no app.
5. Rode o app:

   ```powershell
   dotnet watch
   ```

## Regras do jogo

- O host escolhe a **meta**: 1000 pts (3 rodadas), 2000 (5) ou 3000 (7). Cada rodada tem 5 perguntas.
- Quem chegar primeiro à meta vence. Se as rodadas acabarem antes, vence quem tiver mais pontos.
- Cada rodada tem um **modo**. A primeira é sempre Clássica, a última é sempre Pontos em dobro,
  e as do meio são sorteadas.
- O **tema** de cada rodada é escolhido por um jogador sorteado (em rodízio: ninguém repete até
  todos terem escolhido), entre 3 opções. Se ele não escolher em 15 s, o tema é sorteado.
- A **ordem das opções** é embaralhada a cada pergunta.

| Modo | Regra |
|---|---|
| 🎯 Clássica | 100 por acerto + até 50 de bônus por rapidez |
| 💰 Pontos em dobro | tudo vale o dobro |
| 🦝 Roubo | cada um escolhe um alvo; quem acerta rouba 100 dele (sem escolha: do adversário com mais pontos) |
| ❤️ Sobrevivência | 3 vidas; cada um escolhe um alvo e, se acertar, tira uma vida dele (sem escolha: do adversário vivo com mais pontos); quem perde todas é eliminado da rodada e perde 100; quem sobrevive ganha +100 |
| 👍 Sim ou Não | perguntas de sim/não, 10 segundos |
| ⚡ Relâmpago | só quem acertar primeiro pontua (200); a primeira resposta certa encerra a pergunta na hora |
| 💣 Tudo ou nada | acerto vale 150 + bônus; errar ou não responder tira 100 |

Ninguém fica com pontos negativos. As regras ficam em `resolver_pergunta`, no `schema.sql`.

## Como funciona

- **Login anônimo:** cada aparelho vira um usuário. A sessão fica no `localStorage`.
- **Regras no banco:** criar e entrar em sala, avançar, responder e calcular pontos são
  funções SQL (`security definer`). O cliente nunca lê a tabela `perguntas`, e a resposta
  certa só é revelada quando o tempo acaba ou quando todos já responderam.
- **Tempo real:** o Supabase Realtime avisa quando a sala ou os jogadores mudam. Se o
  WebSocket falhar, a tela recarrega a sala a cada 4 s.
- **Pontuação:** calculada só quando cada pergunta termina, na ordem em que as respostas
  chegaram (assim os roubos e as vidas seguem quem respondeu primeiro). Até lá, o placar não
  denuncia quem acertou.
- **Host:** só quem criou a sala avança. Se o host sumir, qualquer jogador pode avançar
  15 s depois do fim da pergunta.

## Som, narrador e efeitos

- **Narrador:** a cada pergunta o servidor reserva de 3 a 7 segundos de leitura (conforme o tamanho do texto). Nesse tempo o narrador lê a pergunta em voz alta (voz pt-BR do navegador) e só depois as opções aparecem e o cronômetro começa. Respostas enviadas antes disso são recusadas pelo servidor, então ninguém ganha vantagem.
- **Sons:** gerados na hora com a Web Audio API (sem arquivos de áudio): cliques, entrada de jogador, abertura de rodada, tique-taque nos últimos 5 s, acerto, erro, roubo, perda de vida, bomba e vitória.
- **Avatares:** clique na bolinha ao lado do apelido para escolher uma imagem (ou só a inicial).
  Na 1ª visita um avatar é sorteado. As imagens ficam em `wwwroot/img/avatares/`; para adicionar outra,
  coloque o `.webp` lá e inclua o nome em `Avatares.Todos` (`Models/Modelos.cs`).
- **Apresentador:** um pinguim 2D original (SVG em `Components/Narrador.razor`, poses em `app.css`).
  O bico acompanha o volume real da voz IA (ou simula a fala com a voz do navegador) e ele reage ao jogo:
  apresenta a pergunta, pensa, fica nervoso nos últimos 5 s, comemora, se assusta e aplaude no fim.
  Dá para escondê-lo no painel 🎙️.
- **Voz IA (Faber):** voz neural Piper que roda no navegador de cada jogador, sem servidor nem conta.
  Na 1ª vez baixa ~90 MB (o modelo de 63 MB vem do Hugging Face; o motor fica em `wwwroot/lib/piper`)
  e depois funciona offline. Vem ligada no computador e desligada no celular; dá para trocar no painel 🎙️.
  Enquanto carrega, ou se o aparelho não suportar, o jogo usa a voz do navegador. Licenças em
  `wwwroot/lib/piper/LEIA-ME.txt`.
- **Botões 🎙️ e 🔊** no topo ligam/desligam narrador e sons (a escolha fica salva no aparelho).
- Navegadores só liberam áudio depois de um toque na página; se estiver bloqueado aparece o botão "Ativar som".
- Confete, vibração no celular e placar animado. Quem usa "reduzir movimento" no sistema recebe as animações desligadas.

## Adicionar perguntas

Use o **Table Editor** do Supabase (tabela `perguntas`) ou importe um CSV. O `tipo` é `multipla`
(de 2 a 4 opções) ou `simnao` (opções `Sim` e `Não`). Cada tema precisa de pelo menos 5 perguntas de
um tipo para ser sorteado numa rodada.
`resposta_correta` é o índice da opção certa, começando em 0. As perguntas podem ter de 2 a 4
opções e de 5 a 60 segundos.

## Publicar

### GitHub Pages (automático)

O arquivo `.github/workflows/pages.yml` publica o site a cada push na branch `main`.

1. Crie um repositório no GitHub e envie o projeto para a branch `main`.
2. No repositório: **Settings → Pages → Source: GitHub Actions**.
3. Acompanhe na aba **Actions**. O endereço fica `https://SEU-USUARIO.github.io/NOME-DO-REPO/`.

O site descobre sozinho a subpasta do repositório; não precisa mudar o `<base href>`.

### Outra hospedagem

```powershell
dotnet publish -c Release
```

Suba a pasta `bin/Release/net11.0/publish/wwwroot` para qualquer hospedagem estática com HTTPS
(Netlify, Cloudflare Pages, Azure Static Web Apps). O arquivo `_redirects` já cuida das rotas no
Netlify e no Cloudflare Pages.
