# QuizShow

Quiz multiplayer online, feito como PWA em Blazor WebAssembly (C#) com Supabase.

## Como configurar

1. Crie um projeto no [Supabase](https://supabase.com) (o plano grátis serve).
2. Em **Authentication → Sign In / Providers**, ative **Anonymous sign-ins**. Para as contas
   com e-mail, deixe o provedor **Email** ligado e desligue **Confirm email** (o envio de
   e-mails do plano grátis é limitado a poucos por hora).
3. No **SQL Editor**, rode `supabase/schema.sql` e depois `supabase/perguntas.sql`
   (os dois podem ser rodados de novo sem duplicar).
4. Em **Project Settings → API**, copie a **Project URL** e a chave **anon public** para
   `wwwroot/appsettings.json`. Nunca coloque a chave `service_role` no app.
5. Rode o app:

   ```powershell
   dotnet watch
   ```

### Conta e painel do admin

- Todo mundo joga como convidado. Em **Minha conta** (ícone de pessoa no topo) dá para criar
  conta com e-mail e senha; o histórico de convidado vai junto. Lá ficam o perfil, as
  estatísticas e o histórico das partidas.
- Para virar admin, crie sua conta no app e rode no SQL Editor (troque o e-mail):

  ```sql
  insert into admins (user_id)
  select id from auth.users where email = 'seu@email.com'
  on conflict do nothing;
  ```

  Depois, em **Minha conta** aparece **Painel do admin** (`/admin`): salas ao vivo, quem está
  jogando, a pergunta atual com a resposta certa, o que cada um respondeu, itens e eventos.
  O painel só assiste, não mexe nas partidas.

## Regras do jogo

- O host escolhe **como se ganha** e a duração (cada rodada tem 5 perguntas):
  - **Mais pontos** (7, 10 ou 15 rodadas): sem limite de pontos, vence quem tiver mais no fim.
  - **Último de pé** (3, 5 ou 7 rodadas): 5 vidas para o jogo todo; errar tira uma vida; rodadas de Resgate devolvem vidas. O último vivo vence.
  - **Mata-mata**: no fim de cada rodada sai quem tem menos pontos; com dois, a Grande final em duelo decide.
- **Ligar e desligar**: ao criar a sala, o host escolhe quais modos de rodada e quais itens entram na partida (a escolha fica guardada no aparelho).
- **Itens de sabotagem** (opcional, liga na criação da sala, vale com qualquer modo): de 2 em 2 rodadas vem a Rodada dos itens, em que o primeiro a acertar cada pergunta ganha um item, e quem está em último também (até 2 na mochila). Nos 3 s antes de cada pergunta dá para usar: Congelar, Tinta (o alvo limpa esfregando), Embaralhar, Silêncio (o narrador não lê para o alvo), Ladrão, 50/50 e Turbo (próximo acerto vale o dobro). Todos veem os itens de todos no placar; segurar o item (ou passar o mouse) explica o que ele faz, e quem foi atingido fica com a marca do item na foto até a resposta sair.
- Cada rodada tem um **modo**, sorteado a cada partida (sem repetir). Na tela inicial, tocar
  no nome de um modo abre as regras dele.
- O **tema** de cada rodada é escolhido por um jogador sorteado (em rodízio: ninguém repete até
  todos terem escolhido), entre 4 opções. Uma roleta com as fotos dos jogadores mostra quem
  foi sorteado; se ele não escolher em 20 s, o tema é sorteado.
- A **ordem das opções** é embaralhada a cada pergunta.

| Modo | Regra |
|---|---|
| 🎯 Clássica | 100 por acerto + até 50 de bônus por rapidez |
| 💰 Pontos em dobro | tudo vale o dobro |
| 🦝 Roubo | quem acerta primeiro encerra a pergunta e tem 10 s para escolher de quem roubar 100 pontos (sem escolha: de quem tem mais pontos) |
| ❤️ Sobrevivência | quem acerta primeiro encerra a pergunta e tem 10 s para escolher quem perde uma vida; sem vidas, está fora da rodada; o último sobrevivente ganha 300 e a rodada acaba na hora. Vidas por jogador: 3 com 2 jogadores, 2 com 3, 1 com 4 ou mais (para dar tempo de sobrar um só) |
| 👍 Sim ou Não | perguntas de sim/não, 10 segundos |
| ⚡ Relâmpago | só quem acertar primeiro pontua (200); a primeira resposta certa encerra a pergunta na hora |
| 💣 Tudo ou nada | acerto vale 150 + bônus; errar ou não responder tira 100 |
| 🎲 Aposta | a cada pergunta um jogador da vez responde sozinho (150 + bônus); os outros têm 10 s para apostar 100 a 250 se ele vai acertar ou errar: acertou o palpite, ganha o valor; errou, perde |
| ⚔️ Duelo | dois jogadores sorteados se enfrentam; o mais rápido a acertar leva 200; os outros têm 10 s para apostar no vencedor (se ninguém acertar, as apostas voltam) |
| 🧨 Batata quente | uma bomba fica com um jogador e só ele responde; acertou, ganha 100 + bônus e passa a bomba para o próximo da roda; errou, ela continua com ele. Na última pergunta da rodada a bomba explode com quem estiver segurando (-200) |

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
- **Host:** só quem criou a sala começa o show. Depois disso o jogo anda sozinho: a resposta
  fica na tela por 10 s e passa para a próxima pergunta (qualquer jogador conectado pede; o
  servidor confere o prazo e avança uma vez só). Se todos apertarem **Próxima** (ou Enter),
  passa na hora.
- **Tempo de resposta:** o placar mostra quanto cada um levou para responder; depois da revelação
  fica verde (acertou), vermelho (errou) ou dourado (acertou mais rápido).
- **Narrador na revelação:** não lê a resposta; faz um comentário sobre quem acertou
  (ninguém, todo mundo, só um, quem foi mais rápido, quem acertou no último segundo…).

## Som, narrador e efeitos

- **Narrador:** a cada pergunta o servidor reserva de 3 a 7 segundos de leitura (conforme o tamanho do texto). Nesse tempo o narrador lê a pergunta em voz alta (voz pt-BR do navegador) e só depois as opções aparecem e o cronômetro começa. Respostas enviadas antes disso são recusadas pelo servidor, então ninguém ganha vantagem.
- **Sons:** gerados na hora com a Web Audio API (sem arquivos de áudio): cliques, entrada de jogador, abertura de rodada, tique-taque nos últimos 5 s, acerto, erro, roubo, perda de vida, bomba e vitória.
- **Avatares:** clique na bolinha ao lado do apelido para escolher uma imagem (ou só a inicial).
  Na 1ª visita um avatar é sorteado. As imagens ficam em `wwwroot/img/avatares/`; para adicionar outra,
  coloque o `.webp` lá e inclua o nome em `Avatares.Todos` (`Models/Modelos.cs`).
- **Fundo:** estádio (`wwwroot/img/estadio.webp`, e uma versão menor para celular) com zoom lento,
  refletores pulsando, flashes na torcida e confete caindo. Quem pede "menos movimento" no sistema vê o fundo parado.
- **Teclado:** responda com as setas, com W A S D ou com 1 a 4.
- **Volume do narrador:** no painel 🎙️, separado dos efeitos sonoros (botão 🔊).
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
