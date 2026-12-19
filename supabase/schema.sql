-- =====================================================================
-- QuizShow: estrutura do banco no Supabase
-- Rode este arquivo inteiro no SQL Editor do Supabase. Pode rodar de novo
-- sempre que ele mudar: as funções são recriadas e as perguntas são mantidas.
-- Antes: Authentication → Sign In / Providers → ative "Anonymous sign-ins".
--
-- Regra de ouro: a chave "anon" fica pública dentro do PWA. Por isso
--   * o cliente nunca lê a tabela de perguntas (não vê o gabarito);
--   * toda escrita e todo cálculo de pontos acontece nas funções abaixo,
--     usando o relógio do servidor.
--
-- Como o jogo funciona
--   * Na criação da sala o host escolhe quantas rodadas (5 perguntas cada):
--     Mais pontos: 7, 10 ou 15; Último de pé: 3, 5 ou 7; Mata-mata: jogadores - 1.
--   * Cada rodada tem um modo, sorteado na criação da sala (sem repetir em seguida):
--     classica, roubo, vidas, simnao, relampago, tudo_ou_nada, batata, aposta, duelo ou dobro.
--   * Depois da revelação, todos apertando "Próxima" avança na hora (senão, 10 s).
--   * Na abertura de cada rodada um jogador é sorteado (em rodízio) para escolher
--     o tema entre 4 opções; as perguntas da rodada são sorteadas desse tema.
--   * Depois de cada resposta revelada, o jogo avança sozinho em 10 s.
--   * A ordem das opções é embaralhada a cada pergunta.
--   * No roubo e na sobrevivência cada jogador escolhe o alvo (de quem roubar /
--     de quem tirar a vida). Sem escolha, o alvo é o adversário com mais pontos.
--   * Modo de vitória (salas.vitoria), escolhido na criação:
--       pontos:   "Mais pontos": joga todas as rodadas e vence quem tiver mais pontos.
--       ultimo:   "Último de pé": 5 vidas para o jogo todo; errar (ou não responder)
--                 tira uma vida; sem vidas, está fora. Rodadas de Resgate devolvem
--                 vidas e trazem de volta quem estava fora. O último vivo vence.
--       matamata: no fim de cada rodada sai quem tem menos pontos; com dois,
--                 a última rodada é a Grande final (duelo) e quem vencer leva.
--   * Itens de sabotagem (salas.itens, opcional): na Rodada dos itens (de 2 em 2 rodadas) o primeiro
--     a acertar cada pergunta ganha um item, e quem está em último também (no máximo 2).
--     Antes de cada pergunta há 3 s para usar (usar_item); depois o narrador começa a ler.
--     congelar, tinta, embaralhar, silencio e ladrao vão num alvo; cinquenta e turbo são para si.
--   * Os pontos de cada pergunta só são calculados quando ela termina
--     (resolver_pergunta), para que roubos e vidas aconteçam em ordem e
--     ninguém descubra a resposta olhando o placar.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Remove versões anteriores das funções (o Postgres não deixa trocar o
-- tipo de retorno ou os parâmetros com "create or replace")
-- ---------------------------------------------------------------------
do $$
declare f record;
begin
  for f in
    select p.oid::regprocedure as assinatura
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname in ('criar_sala', 'entrar_sala', 'proxima_pergunta', 'pergunta_atual',
                        'responder', 'placar', 'listar_categorias',
                        'gerar_codigo', 'eh_jogador', 'validar_nome',
                        'aplicar_pontos', 'resolver_pergunta', 'tempo_da_pergunta',
                        'abrir_rodada', 'iniciar_pergunta', 'tempo_leitura',
                        'escolher_tema', 'votar_tema', 'definir_tema', 'validar_avatar',
                        'escolher_alvo', 'vidas_da_rodada', 'confirmar_proxima', 'proximo_da_batata', 'apostar',
                        'jogo_acabou', 'usar_item', 'sortear_item', 'rodada_de_itens', 'modos_do_jogo', 'sortear_modos',
                        'eh_admin', 'meu_perfil', 'salvar_perfil', 'minhas_estatisticas', 'meu_historico',
                        'admin_resumo', 'admin_salas', 'admin_jogadores', 'admin_pergunta', 'admin_eventos')
  loop
    execute 'drop function ' || f.assinatura;
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- Tabelas
-- ---------------------------------------------------------------------
create table if not exists perguntas (
  id               bigint generated always as identity primary key,
  categoria        text   not null,
  tipo             text   not null default 'multipla',   -- multipla | simnao
  texto            text   not null,
  opcoes           text[] not null check (array_length(opcoes, 1) between 2 and 4),
  resposta_correta int    not null check (resposta_correta >= 0 and resposta_correta < array_length(opcoes, 1)),
  tempo_segundos   int    not null default 15 check (tempo_segundos between 5 and 60)
);

create table if not exists salas (
  id              uuid primary key default gen_random_uuid(),
  codigo          text not null unique,
  host_id         uuid not null,
  categoria       text not null default '',     -- (não usado mais; mantido por compatibilidade)
  estado          text not null default 'lobby',
  perguntas_ids   bigint[] not null,
  indice          int not null default -1,      -- pergunta atual (-1 = nenhuma ainda)
  pergunta_inicio timestamptz,
  pergunta_fim    timestamptz,                  -- quando o tempo da pergunta atual acaba
  criada_em       timestamptz not null default now()
);

create table if not exists jogadores (
  sala_id         uuid not null references salas on delete cascade,
  user_id         uuid not null,
  nome            text not null,
  ultima_resposta int  not null default -1,     -- índice da última pergunta respondida
  entrou_em       timestamptz not null default now(),
  primary key (sala_id, user_id)
);

create table if not exists respostas (
  sala_id  uuid not null references salas on delete cascade,
  user_id  uuid not null,
  indice   int  not null,
  opcao    int  not null,
  criada_em timestamptz not null default now(),
  primary key (sala_id, user_id, indice)        -- impede responder duas vezes
);

-- Aposta / Duelo: palpites de quem está de fora (até as opções aparecerem)
create table if not exists apostas (
  sala_id  uuid not null references salas on delete cascade,
  indice   int  not null,
  user_id  uuid not null,
  palpite  text not null,   -- Aposta: 'acerta' | 'erra'; Duelo: user_id de quem vai vencer
  valor    int  not null,
  primary key (sala_id, indice, user_id)
);

-- Tudo o que mexeu nos pontos (e os acontecimentos de cada pergunta: roubos, vidas...)
create table if not exists eventos (
  id       bigint generated always as identity primary key,
  sala_id  uuid not null references salas on delete cascade,
  indice   int  not null,
  user_id  uuid not null,
  delta    int  not null,
  texto    text,                                -- mensagem mostrada a todos (ou null)
  criada_em timestamptz not null default now()
);
create index if not exists eventos_sala_indice on eventos (sala_id, indice);

-- Itens usados em cada pergunta (um por jogador)
create table if not exists itens_usados (
  sala_id   uuid not null references salas on delete cascade,
  indice    int  not null,
  user_id   uuid not null,
  item      text not null,
  alvo      uuid,
  criada_em timestamptz not null default now(),
  primary key (sala_id, indice, user_id)
);

-- Atualiza tabelas criadas por versões anteriores deste script
alter table perguntas add column if not exists tipo            text not null default 'multipla';
alter table perguntas add column if not exists tempo_segundos  int  not null default 15;
alter table salas     add column if not exists categoria       text not null default '';
alter table salas     add column if not exists pergunta_fim    timestamptz;
alter table salas     add column if not exists meta_pontos     int  not null default 1000;
alter table salas     add column if not exists por_rodada      int  not null default 5;
alter table salas     add column if not exists rodada          int  not null default -1;
alter table salas     add column if not exists modos           text[] not null default '{}';
alter table salas     add column if not exists categorias      text[] not null default '{}';
alter table salas     add column if not exists resolvida       int  not null default -1;
alter table jogadores add column if not exists ultima_resposta int  not null default -1;
alter table jogadores add column if not exists entrou_em       timestamptz not null default now();
alter table jogadores add column if not exists pontos          int  not null default 0;
alter table jogadores add column if not exists vidas           int  not null default 3;
alter table respostas add column if not exists criada_em       timestamptz not null default now();
alter table respostas add column if not exists pontos          int  not null default 0;
alter table salas     add column if not exists temas_opcoes    text[] not null default '{}';
alter table salas     add column if not exists ordem           int[]  not null default '{}';  -- ordem embaralhada das opções
alter table salas     add column if not exists revelada_em     timestamptz;                   -- quando a resposta foi revelada (avanço automático)
alter table salas     add column if not exists escolhe_tema    uuid;                          -- quem escolhe o tema da rodada
alter table salas     add column if not exists escolheram      uuid[] not null default '{}';  -- quem já escolheu (rodízio)
alter table jogadores add column if not exists voto_tema       text;
alter table jogadores add column if not exists avatar          text;   -- imagem escolhida (wwwroot/img/avatares/<avatar>.webp)
alter table respostas add column if not exists alvo            uuid;
-- Roubo / Sobrevivência: quem acertou primeiro escolhe a vítima até alvo_ate
alter table salas     add column if not exists escolhe_alvo    uuid;
alter table salas     add column if not exists alvo_ate        timestamptz;
-- Batata quente: quem está com a bomba (só ele responde)
alter table salas     add column if not exists batata          uuid;
-- Quem já apertou "Próxima" depois da revelação (todos apertaram: avança na hora)
alter table salas     add column if not exists prontos         uuid[] not null default '{}';
-- Aposta (1) / Duelo (2): quem foi escalado para responder a pergunta atual
alter table salas     add column if not exists escalados       uuid[] not null default '{}';
-- Modo de vitória: pontos | ultimo (Último de pé) | matamata
alter table salas     add column if not exists vitoria         text not null default 'pontos';
-- Último de pé / Mata-mata: fora do jogo (continua assistindo) e em que pergunta saiu
alter table jogadores add column if not exists fora            boolean not null default false;
alter table jogadores add column if not exists fora_em         int;
-- Itens de sabotagem
alter table salas     add column if not exists itens           boolean not null default false;
alter table salas     add column if not exists modos_permitidos text[];              -- modos de rodada ligados pelo host (null = todos)
alter table salas     add column if not exists itens_permitidos text[];              -- itens ligados pelo host (null = todos)
alter table salas     add column if not exists itens_ate       timestamptz;          -- até quando dá para usar itens nesta pergunta
alter table jogadores add column if not exists itens           text[]  not null default '{}';
alter table jogadores add column if not exists turbo           boolean not null default false;
alter table respostas alter column pontos set default 0;
alter table respostas add column if not exists tempo_ms int;          -- quanto levou para responder     -- coluna antiga, não usada mais
alter table salas     alter column categoria drop not null;  -- coluna antiga, não usada mais
alter table salas     alter column categoria set default '';

alter table perguntas drop constraint if exists perguntas_tipo_check;
alter table perguntas add constraint perguntas_tipo_check check (tipo in ('multipla', 'simnao'));
alter table salas drop constraint if exists salas_estado_check;
alter table salas add constraint salas_estado_check check (estado in ('lobby', 'rodada', 'pergunta', 'fim'));
alter table salas drop constraint if exists salas_vitoria_check;
alter table salas add constraint salas_vitoria_check check (vitoria in ('pontos', 'ultimo', 'matamata'));

-- ---------------------------------------------------------------------
-- Segurança (RLS e permissões)
-- ---------------------------------------------------------------------
alter table perguntas enable row level security;  -- sem policy: ninguém lê direto
alter table respostas enable row level security;  -- sem policy: ninguém lê direto
alter table eventos   enable row level security;  -- sem policy: ninguém lê direto
alter table apostas   enable row level security;  -- sem policy: ninguém lê direto
alter table itens_usados enable row level security;  -- sem policy: ninguém lê direto
alter table salas     enable row level security;
alter table jogadores enable row level security;

drop policy if exists "ler salas" on salas;
create policy "ler salas" on salas for select to authenticated using (true);

drop policy if exists "ler jogadores" on jogadores;
create policy "ler jogadores" on jogadores for select to authenticated using (true);
-- Nenhuma policy de insert/update/delete: toda escrita passa pelas funções.

-- Projetos novos do Supabase não liberam as tabelas para a API sozinhos.
-- Os jogadores só leem salas e jogadores (o Realtime também precisa disso).
revoke all on salas, jogadores, perguntas, respostas, eventos, apostas, itens_usados from anon, authenticated;
grant select on salas, jogadores to authenticated;

-- ---------------------------------------------------------------------
-- Realtime: avisa os clientes quando a sala ou os jogadores mudam
-- ---------------------------------------------------------------------
do $$
begin
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'supabase_realtime' and tablename = 'salas') then
    alter publication supabase_realtime add table salas;
  end if;
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'supabase_realtime' and tablename = 'jogadores') then
    alter publication supabase_realtime add table jogadores;
  end if;
end $$;

-- =====================================================================
-- Funções internas (não podem ser chamadas pelo app)
-- =====================================================================
create or replace function gerar_codigo()
returns text language sql volatile as $$
  -- 5 caracteres sem os que se confundem (0/O, 1/I)
  select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + floor(random() * 32)::int, 1), '')
  from generate_series(1, 5);
$$;

create or replace function eh_jogador(p_sala uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from jogadores j where j.sala_id = p_sala and j.user_id = auth.uid());
$$;

create or replace function validar_nome(p_nome text)
returns text language plpgsql immutable as $$
begin
  p_nome := trim(coalesce(p_nome, ''));
  if length(p_nome) < 1 or length(p_nome) > 20 then
    raise exception 'O apelido deve ter de 1 a 20 caracteres';
  end if;
  return p_nome;
end $$;

-- Avatar: só o nome do arquivo da imagem (letras minúsculas, números e hífen); outro valor vira "sem imagem".
create or replace function validar_avatar(p_avatar text)
returns text language sql immutable as $$
  select case when p_avatar ~ '^[a-z0-9-]{1,30}$' then p_avatar end
$$;

-- Tempo de resposta conforme o modo da rodada
create or replace function tempo_da_pergunta(p_modo text, p_tempo int)
returns int language sql immutable as $$
  select case p_modo when 'relampago' then 8 when 'simnao' then 10 else p_tempo end;
$$;

-- Tempo que o narrador tem para ler a pergunta antes das opções aparecerem
create or replace function tempo_leitura(p_texto text)
returns int language sql immutable as $$
  select least(7, greatest(3, ceil(length(coalesce(p_texto, '')) / 15.0)))::int;
$$;

-- Soma (ou tira) pontos sem deixar ninguém negativo e registra o evento.
-- Retorna quanto realmente mudou.
create or replace function aplicar_pontos(p_sala uuid, p_indice int, p_user uuid, p_delta int, p_texto text)
returns int language plpgsql security definer set search_path = public as $$
declare v_real int;
begin
  select greatest(p_delta, -j.pontos) into v_real
  from jogadores j where j.sala_id = p_sala and j.user_id = p_user for update;
  if v_real is null then return 0; end if;

  update jogadores j set pontos = j.pontos + v_real
   where j.sala_id = p_sala and j.user_id = p_user;
  insert into eventos (sala_id, indice, user_id, delta, texto)
  values (p_sala, p_indice, p_user, v_real, p_texto);
  return v_real;
end $$;

-- Calcula os pontos da pergunta atual quando o tempo acaba (uma única vez).
create or replace function resolver_pergunta(p_sala uuid)
returns void language plpgsql security definer set search_path = public as $$
declare
  s salas;
  p perguntas;
  r record;
  v_modo text;
  v_alvo uuid;
  v_alvo_nome text;
  v_alvo_vidas int;
  v_tempo int;
  v_bonus int;
  v_primeiro boolean := false;
  v_qtd int;
  v_achou boolean;
begin
  -- Checagem rápida sem trava (esta função é chamada com frequência)
  if not exists (select 1 from salas x
                 where x.id = p_sala and x.estado = 'pergunta'
                   and x.resolvida < x.indice and now() >= x.pergunta_fim
                   and (x.escolhe_alvo is null or now() >= x.alvo_ate)) then
    return;
  end if;

  select * into s from salas where id = p_sala for update;
  if s.estado <> 'pergunta' or s.resolvida >= s.indice or now() < s.pergunta_fim
     or (s.escolhe_alvo is not null and now() < s.alvo_ate) then
    return;  -- outro jogador resolveu enquanto esperávamos a trava (ou o alvo ainda está sendo escolhido)
  end if;

  v_modo  := coalesce(s.modos[s.rodada + 1], 'classica');
  select * into p from perguntas where id = s.perguntas_ids[s.indice + 1];
  v_tempo := tempo_da_pergunta(v_modo, p.tempo_segundos);

  -- Respostas em ordem de chegada
  for r in
    select a.user_id, a.opcao, a.alvo, a.criada_em, j.nome
    from respostas a
    join jogadores j on j.sala_id = a.sala_id and j.user_id = a.user_id
    where a.sala_id = p_sala and a.indice = s.indice
    order by a.criada_em, a.user_id
  loop
    v_bonus := greatest(0, round(50 * (1 - least(extract(epoch from r.criada_em - s.pergunta_inicio), v_tempo) / v_tempo)))::int;

    if r.opcao = p.resposta_correta then
      case v_modo
        when 'dobro' then
          perform aplicar_pontos(p_sala, s.indice, r.user_id, 2 * (100 + v_bonus), null);

        when 'relampago' then
          -- só quem acertou primeiro pontua
          if not v_primeiro then
            v_primeiro := true;
            perform aplicar_pontos(p_sala, s.indice, r.user_id, 200,
              format('⚡ %s acertou primeiro e levou 200!', r.nome));
          end if;

        when 'tudo_ou_nada' then
          perform aplicar_pontos(p_sala, s.indice, r.user_id, 150 + v_bonus, null);

        when 'roubo', 'vidas' then
          null;  -- só quem acertou primeiro age (calculado depois do laço)

        when 'batata', 'aposta', 'duelo' then
          null;  -- calculado depois do laço

        else -- classica, simnao
          perform aplicar_pontos(p_sala, s.indice, r.user_id, 100 + v_bonus, null);
      end case;

    elsif v_modo = 'tudo_ou_nada' then
      perform aplicar_pontos(p_sala, s.indice, r.user_id, -100,
        format('💣 %s errou e perdeu 100', r.nome));
    end if;
  end loop;

  -- Tudo ou nada: quem não respondeu também perde
  if v_modo = 'tudo_ou_nada' then
    for r in
      select j.user_id, j.nome from jogadores j
      where j.sala_id = p_sala and not j.fora
        and not exists (select 1 from respostas a
                        where a.sala_id = p_sala and a.indice = s.indice and a.user_id = j.user_id)
    loop
      perform aplicar_pontos(p_sala, s.indice, r.user_id, -100,
        format('💣 %s não respondeu e perdeu 100', r.nome));
    end loop;
  end if;

  -- Roubo / Sobrevivência: o primeiro a acertar escolhe a vítima
  -- (se não escolheu a tempo, vai o adversário com mais pontos).
  if v_modo in ('roubo', 'vidas') then
    select a.user_id, a.alvo, j.nome into r
    from respostas a
    join jogadores j on j.sala_id = a.sala_id and j.user_id = a.user_id
    where a.sala_id = p_sala and a.indice = s.indice and a.opcao = p.resposta_correta
    order by a.criada_em, a.user_id limit 1;

    if found then
      v_alvo := null;
      select j.user_id, j.nome, j.vidas into v_alvo, v_alvo_nome, v_alvo_vidas
      from jogadores j
      where j.sala_id = p_sala and j.user_id <> r.user_id and not j.fora
        and (case when v_modo = 'roubo' then j.pontos > 0 else j.vidas > 0 end)
      order by (j.user_id = r.alvo) desc, j.pontos desc, random() limit 1;

      if v_alvo is null then
        -- ninguém para atacar (jogando sozinho ou ninguém com pontos): ganha 100 normal
        perform aplicar_pontos(p_sala, s.indice, r.user_id, 100,
          format('✅ %s acertou primeiro e levou 100', r.nome));
      elsif v_modo = 'roubo' then
        v_qtd := -aplicar_pontos(p_sala, s.indice, v_alvo, -100, null);
        perform aplicar_pontos(p_sala, s.indice, r.user_id, v_qtd,
          format('🦝 %s acertou primeiro e roubou %s pontos de %s', r.nome, v_qtd, v_alvo_nome));
      else
        update jogadores j set vidas = j.vidas - 1
         where j.sala_id = p_sala and j.user_id = v_alvo;
        perform aplicar_pontos(p_sala, s.indice, v_alvo, 0,
          case when v_alvo_vidas - 1 <= 0
               then format('💀 %s acertou primeiro e eliminou %s!', r.nome, v_alvo_nome)
               else format('💔 %s acertou primeiro e tirou uma vida de %s', r.nome, v_alvo_nome) end);

        -- sobrou só um vivo: ele vence a rodada de sobrevivência
        if s.vitoria = 'pontos' and (select count(*) from jogadores j where j.sala_id = p_sala) >= 2
           and (select count(*) from jogadores j where j.sala_id = p_sala and j.vidas > 0) = 1 then
          select j.user_id, j.nome into v_alvo, v_alvo_nome
          from jogadores j where j.sala_id = p_sala and j.vidas > 0;
          perform aplicar_pontos(p_sala, s.indice, v_alvo, 300,
            format('🏆 %s é o último sobrevivente e ganhou 300!', v_alvo_nome));
        end if;
      end if;
    end if;
  end if;

  -- Batata quente: acertou, ganha os pontos e passa a bomba para o próximo.
  -- Errou ou não respondeu: a bomba continua com ele. Na última pergunta
  -- da rodada a bomba explode com quem estiver segurando (-200).
  if v_modo = 'batata' and s.batata is not null then
    select j.nome into v_alvo_nome from jogadores j where j.sala_id = p_sala and j.user_id = s.batata;
    select a.opcao, a.criada_em into r
    from respostas a where a.sala_id = p_sala and a.indice = s.indice and a.user_id = s.batata;
    v_achou := found;

    if v_achou and r.opcao = p.resposta_correta then
      v_bonus := greatest(0, round(50 * (1 - least(extract(epoch from r.criada_em - s.pergunta_inicio), v_tempo) / v_tempo)))::int;
      v_alvo := proximo_da_batata(p_sala, s.batata);
      perform aplicar_pontos(p_sala, s.indice, s.batata, 100 + v_bonus,
        case when v_alvo = s.batata then format('🧨 %s acertou e segurou a bomba', v_alvo_nome)
             else format('🧨 %s acertou e passou a bomba para %s', v_alvo_nome,
                         (select j.nome from jogadores j where j.sala_id = p_sala and j.user_id = v_alvo)) end);
      s.batata := v_alvo;
      update salas set batata = v_alvo where id = p_sala;
    else
      perform aplicar_pontos(p_sala, s.indice, s.batata, 0,
        format('🧨 %s %s e continua com a bomba', v_alvo_nome,
               case when v_achou then 'errou' else 'não respondeu' end));
    end if;

    if (s.indice + 1) % s.por_rodada = 0 then
      select j.nome into v_alvo_nome from jogadores j where j.sala_id = p_sala and j.user_id = s.batata;
      v_qtd := -aplicar_pontos(p_sala, s.indice, s.batata, -200, null);
      perform aplicar_pontos(p_sala, s.indice, s.batata, 0,
        format('💥 A bomba explodiu com %s: -%s pontos!', v_alvo_nome, v_qtd));
    end if;
  end if;

  -- Aposta: o escalado ganha 150 + bônus se acertar; quem apostou certo ganha o valor, quem errou perde.
  -- Duelo: o mais rápido dos dois a acertar vence (+200); quem apostou nele ganha, no outro perde.
  if v_modo in ('aposta', 'duelo') then
    v_alvo := null;
    select a.user_id, a.criada_em, j.nome into r
    from respostas a join jogadores j on j.sala_id = a.sala_id and j.user_id = a.user_id
    where a.sala_id = p_sala and a.indice = s.indice and a.opcao = p.resposta_correta
      and a.user_id = any (s.escalados)
    order by a.criada_em, a.user_id limit 1;
    v_achou := found;
    if v_achou then
      v_alvo := r.user_id;
      v_alvo_nome := r.nome;
      v_bonus := greatest(0, round(50 * (1 - least(extract(epoch from r.criada_em - s.pergunta_inicio), v_tempo) / v_tempo)))::int;
    end if;

    if v_modo = 'aposta' then
      select j.nome into v_alvo_nome from jogadores j where j.sala_id = p_sala and j.user_id = s.escalados[1];
      if v_achou then
        perform aplicar_pontos(p_sala, s.indice, v_alvo, 150 + v_bonus, format('🎯 %s acertou e levou %s!', v_alvo_nome, 150 + v_bonus));
      else
        perform aplicar_pontos(p_sala, s.indice, s.escalados[1], 0, format('🎯 %s errou!', v_alvo_nome));
      end if;
    elsif v_achou then
      perform aplicar_pontos(p_sala, s.indice, v_alvo, 200,
        format('⚔️ %s venceu o duelo contra %s e levou 200!', v_alvo_nome,
               (select j.nome from jogadores j where j.sala_id = p_sala and j.user_id = any (s.escalados) and j.user_id <> v_alvo limit 1)));
    else
      perform aplicar_pontos(p_sala, s.indice, s.escalados[1], 0, '⚔️ Ninguém acertou: o duelo empatou e as apostas voltam');
    end if;

    for r in
      select b.user_id, b.palpite, b.valor, j.nome from apostas b
      join jogadores j on j.sala_id = b.sala_id and j.user_id = b.user_id
      where b.sala_id = p_sala and b.indice = s.indice order by j.entrou_em
    loop
      continue when v_modo = 'duelo' and v_alvo is null;
      if (v_modo = 'aposta' and r.palpite = case when v_achou then 'acerta' else 'erra' end)
         or (v_modo = 'duelo' and r.palpite = v_alvo::text) then
        perform aplicar_pontos(p_sala, s.indice, r.user_id, r.valor, format('🎲 %s apostou certo e ganhou %s', r.nome, r.valor));
      else
        v_qtd := -aplicar_pontos(p_sala, s.indice, r.user_id, -r.valor, null);
        perform aplicar_pontos(p_sala, s.indice, r.user_id, 0, case when v_qtd > 0 then format('🎲 %s apostou errado e perdeu %s', r.nome, v_qtd)
                       else format('🎲 %s apostou errado (sem pontos para perder)', r.nome) end);
      end if;
    end loop;
  end if;

  -- Itens: o turbo dobra os pontos do próximo acerto que valer pontos;
  -- quem acertou pode ganhar um item (quem está em último tem mais chance).
  if s.itens then
    for r in
      select j.user_id, j.nome,
             coalesce((select sum(e.delta) from eventos e
                       where e.sala_id = p_sala and e.indice = s.indice and e.user_id = j.user_id and e.delta > 0), 0)::int as ganho
      from jogadores j
      join respostas a on a.sala_id = j.sala_id and a.user_id = j.user_id and a.indice = s.indice
      where j.sala_id = p_sala and j.turbo and a.opcao = p.resposta_correta
    loop
      if r.ganho > 0 then
        perform aplicar_pontos(p_sala, s.indice, r.user_id, r.ganho, format('🚀 Turbo! %s ganhou mais %s', r.nome, r.ganho));
        update jogadores j set turbo = false where j.sala_id = p_sala and j.user_id = r.user_id;
      end if;
    end loop;

    -- Rodada dos itens: o primeiro a acertar ganha um item; quem está em último
    -- e acertou também ganha (mochila com no máximo 2).
    if rodada_de_itens(s) then
      for r in
        select j.user_id, j.nome,
               -- em último: menos pontos e alguém na frente (empate geral não conta)
               (j.pontos <= (select min(x.pontos) from jogadores x where x.sala_id = p_sala and not x.fora)
                and j.pontos < (select max(x.pontos) from jogadores x where x.sala_id = p_sala and not x.fora)) as lanterna,
               row_number() over (order by a.criada_em) = 1 as primeiro
        from respostas a join jogadores j on j.sala_id = a.sala_id and j.user_id = a.user_id
        where a.sala_id = p_sala and a.indice = s.indice and a.opcao = p.resposta_correta and not j.fora
      loop
        if (r.primeiro or r.lanterna) and coalesce((select array_length(j.itens, 1) from jogadores j
                                                      where j.sala_id = p_sala and j.user_id = r.user_id), 0) < 2 then
          update jogadores j set itens = j.itens || sortear_item(r.lanterna, s.itens_permitidos)
           where j.sala_id = p_sala and j.user_id = r.user_id;
          perform aplicar_pontos(p_sala, s.indice, r.user_id, 0,
            format(case when r.primeiro then '🎁 %s acertou primeiro e ganhou um item!' else '🎁 %s está em último e ganhou um item!' end, r.nome));
        end if;
      end loop;
    end if;
  end if;

  -- Último de pé: errar tira uma vida (não responder também, menos quando a pergunta
  -- acaba no primeiro acerto). No Resgate ninguém perde: quem acerta recupera uma vida
  -- e quem estava fora volta com uma.
  if s.vitoria = 'ultimo' then
    if v_modo = 'resgate' then
      for r in
        select a.user_id, j.nome, j.fora, j.vidas
        from respostas a join jogadores j on j.sala_id = a.sala_id and j.user_id = a.user_id
        where a.sala_id = p_sala and a.indice = s.indice and a.opcao = p.resposta_correta
        order by a.criada_em, a.user_id
      loop
        if r.fora then
          update jogadores j set fora = false, fora_em = null, vidas = 1 where j.sala_id = p_sala and j.user_id = r.user_id;
          perform aplicar_pontos(p_sala, s.indice, r.user_id, 0, format('🔄 %s acertou e voltou para o jogo!', r.nome));
        elsif r.vidas < 5 then
          update jogadores j set vidas = j.vidas + 1 where j.sala_id = p_sala and j.user_id = r.user_id;
          perform aplicar_pontos(p_sala, s.indice, r.user_id, 0, format('💚 %s recuperou uma vida', r.nome));
        end if;
      end loop;
    else
      for r in
        select j.user_id, j.nome, j.vidas
        from jogadores j
        left join respostas a on a.sala_id = j.sala_id and a.user_id = j.user_id and a.indice = s.indice
        where j.sala_id = p_sala and not j.fora and j.vidas > 0
          and a.opcao is distinct from p.resposta_correta
          and (a.opcao is not null or v_modo not in ('roubo', 'vidas', 'relampago'))
        order by j.entrou_em
      loop
        update jogadores j set vidas = greatest(0, j.vidas - 1) where j.sala_id = p_sala and j.user_id = r.user_id;
        perform aplicar_pontos(p_sala, s.indice, r.user_id, 0,
          case when r.vidas <= 1 then format('💀 %s perdeu a última vida e está fora!', r.nome)
               else format('💔 %s perdeu uma vida', r.nome) end);
      end loop;
    end if;
    update jogadores j set fora = true, fora_em = s.indice
     where j.sala_id = p_sala and j.vidas <= 0 and not j.fora;
  end if;

  update salas set resolvida = s.indice, revelada_em = now() where id = p_sala;
end $$;

-- O jogo acaba depois desta pergunta? (a última pergunta ou, no Último de pé, só um vivo)
create or replace function jogo_acabou(p_sala uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select s.indice + 1 >= array_length(s.modos, 1) * s.por_rodada
      or (s.vitoria = 'ultimo'
          and (select count(*) from jogadores j where j.sala_id = s.id and not j.fora)
              <= case when (select count(*) from jogadores j where j.sala_id = s.id) >= 2 then 1 else 0 end)
  from salas s where s.id = p_sala;
$$;

-- Rodada dos itens: de 2 em 2 rodadas (2ª, 4ª, 6ª…), nunca na Grande final do Mata-mata.
create or replace function rodada_de_itens(s salas)
returns boolean language sql stable set search_path = public as $$
  select s.itens and s.rodada % 2 = 1
         and not (s.vitoria = 'matamata' and s.rodada + 1 >= coalesce(array_length(s.modos, 1), 0));
$$;

-- Sorteia um item entre os ligados na sala (p_permitidos; null = todos).
-- Quem está em último ganha os que mais ajudam a virar, se houver algum ligado.
create or replace function sortear_item(p_lanterna boolean, p_permitidos text[] default null)
returns text language sql volatile security definer set search_path = public as $$
  select i from unnest(array['congelar', 'tinta', 'embaralhar', 'silencio', 'ladrao', 'cinquenta', 'turbo']) i
  where p_permitidos is null or i = any (p_permitidos)
  order by (p_lanterna and i in ('embaralhar', 'silencio')), random() limit 1;
$$;

-- Usa um item nos 3 s antes da pergunta (um por jogador em cada pergunta).
create or replace function usar_item(p_sala uuid, p_item text, p_alvo uuid default null)
returns void
language plpgsql security definer set search_path = public as $$
declare s salas; v_itens text[]; v_pos int; v_roubado text; v_tipo text;
begin
  select * into s from salas where id = p_sala for update;
  if not found or not eh_jogador(p_sala) then raise exception 'Você não está nesta sala'; end if;
  if not s.itens then raise exception 'Esta sala não tem itens'; end if;
  if s.estado <> 'pergunta' or s.itens_ate is null or now() >= s.itens_ate then
    raise exception 'Já passou a hora dos itens';
  end if;
  if exists (select 1 from itens_usados u where u.sala_id = p_sala and u.indice = s.indice and u.user_id = auth.uid()) then
    raise exception 'Você já usou um item nesta pergunta';
  end if;

  select j.itens into v_itens from jogadores j where j.sala_id = p_sala and j.user_id = auth.uid() and not j.fora;
  v_pos := array_position(v_itens, p_item);
  if v_pos is null then raise exception 'Você não tem esse item'; end if;

  if p_item in ('congelar', 'tinta', 'embaralhar', 'silencio', 'ladrao') then
    if p_alvo is null or p_alvo = auth.uid() or not exists (
         select 1 from jogadores j where j.sala_id = p_sala and j.user_id = p_alvo and not j.fora) then
      raise exception 'Escolha um adversário';
    end if;
  else
    p_alvo := null;
  end if;
  if p_item = 'cinquenta' then
    select p.tipo into v_tipo from perguntas p where p.id = s.perguntas_ids[s.indice + 1];
    if v_tipo = 'simnao' then raise exception 'No Sim ou Não o 50/50 entregaria a resposta'; end if;
  end if;

  -- tira o item da mochila
  update jogadores j set itens = v_itens[1:v_pos - 1] || v_itens[v_pos + 1:]
   where j.sala_id = p_sala and j.user_id = auth.uid();

  if p_item = 'congelar' and not exists (select 1 from itens_usados u
                                         where u.sala_id = p_sala and u.indice = s.indice and u.item = 'congelar') then
    -- o congelado vê as opções 3 s depois; a pergunta dura 3 s a mais para ele ter o tempo todo
    update salas set pergunta_fim = pergunta_fim + interval '3 seconds' where id = p_sala;
  elsif p_item = 'turbo' then
    update jogadores j set turbo = true where j.sala_id = p_sala and j.user_id = auth.uid();
  elsif p_item = 'ladrao' then
    select i into v_roubado from unnest((select j.itens from jogadores j where j.sala_id = p_sala and j.user_id = p_alvo)) i
     order by random() limit 1;
    if v_roubado is not null then
      update jogadores j set itens = j.itens[1:array_position(j.itens, v_roubado) - 1] || j.itens[array_position(j.itens, v_roubado) + 1:]
       where j.sala_id = p_sala and j.user_id = p_alvo;
      update jogadores j set itens = j.itens || v_roubado
       where j.sala_id = p_sala and j.user_id = auth.uid();
    end if;
  end if;

  insert into itens_usados (sala_id, indice, user_id, item, alvo)
  values (p_sala, s.indice, auth.uid(), p_item, case when p_item = 'ladrao' and v_roubado is null then null else p_alvo end);
end $$;

-- Aposta / Duelo: quem está de fora aposta até as opções aparecerem (dá para trocar).
create or replace function apostar(p_sala uuid, p_palpite text, p_valor int)
returns void
language plpgsql security definer set search_path = public as $$
declare s salas; v_modo text;
begin
  select * into s from salas where id = p_sala;
  if not found or not eh_jogador(p_sala) then raise exception 'Você não está nesta sala'; end if;
  v_modo := coalesce(s.modos[s.rodada + 1], 'classica');
  if s.estado <> 'pergunta' or v_modo not in ('aposta', 'duelo') then raise exception 'Não há apostas agora'; end if;
  if now() >= s.pergunta_inicio then raise exception 'As apostas fecharam'; end if;
  if auth.uid() = any (s.escalados) then raise exception 'Quem responde não aposta'; end if;
  if p_valor not in (100, 150, 200, 250) then raise exception 'Aposte 100, 150, 200 ou 250'; end if;
  if (v_modo = 'aposta' and p_palpite not in ('acerta', 'erra'))
     or (v_modo = 'duelo' and p_palpite not in (select x::text from unnest(s.escalados) x)) then
    raise exception 'Palpite inválido';
  end if;

  insert into apostas (sala_id, indice, user_id, palpite, valor)
  values (p_sala, s.indice, auth.uid(), p_palpite, p_valor)
  on conflict (sala_id, indice, user_id) do update set palpite = excluded.palpite, valor = excluded.valor;
end $$;

-- Batata quente: o próximo jogador da roda (ordem de entrada na sala)
create or replace function proximo_da_batata(p_sala uuid, p_atual uuid)
returns uuid language sql stable security definer set search_path = public as $$
  with roda as (
    select j.user_id, row_number() over (order by j.entrou_em, j.user_id) as n,
           count(*) over () as total
    from jogadores j where j.sala_id = p_sala
  )
  select coalesce(
    (select b.user_id from roda a join roda b on b.n = a.n % a.total + 1 where a.user_id = p_atual),
    (select user_id from roda order by random() limit 1));
$$;

-- Vidas na Sobrevivência: dá para sobrar um só dentro das perguntas da rodada
-- (2 jogadores: 3 vidas; 3: 2 vidas; 4 ou mais: 1 vida).
create or replace function vidas_da_rodada(p_sala uuid)
returns int language sql stable security definer set search_path = public as $$
  select least(3, greatest(1, s.por_rodada / greatest(1, (select count(*)::int from jogadores j where j.sala_id = s.id) - 1)))
  from salas s where s.id = p_sala;
$$;

-- Mostra a tela de abertura da rodada: sorteia quem escolhe o tema e
-- separa até 3 temas (todo mundo volta a ter 3 vidas).
create or replace function abrir_rodada(p_sala uuid, p_rodada int)
returns void language plpgsql security definer set search_path = public as $$
declare s salas; v_tipo text; v_opcoes text[]; v_escolhe uuid; v_escolheram uuid[];
begin
  select * into s from salas where id = p_sala;

  -- sorteia quem escolhe o tema, em rodízio (ninguém repete até todos escolherem)
  v_escolheram := s.escolheram;
  -- (quem está fora do jogo não escolhe)
  if p_rodada = 0 then
    update jogadores set fora = false, fora_em = null, itens = '{}', turbo = false where sala_id = p_sala;
  end if;
  select j.user_id into v_escolhe from jogadores j
   where j.sala_id = p_sala and j.user_id <> all (v_escolheram) and not j.fora
   order by random() limit 1;
  if v_escolhe is null then
    v_escolheram := '{}';
    select j.user_id into v_escolhe from jogadores j
     where j.sala_id = p_sala order by j.fora, random() limit 1;
  end if;
  v_tipo := case when s.modos[p_rodada + 1] = 'simnao' then 'simnao' else 'multipla' end;

  -- 4 temas totalmente aleatórios entre os que ainda têm perguntas suficientes
  v_opcoes := array(
    select x.categoria from (
      select p.categoria from perguntas p
      where p.tipo = v_tipo and p.id <> all (s.perguntas_ids)
      group by p.categoria having count(*) >= s.por_rodada
    ) x
    order by random()
    limit 4);
  if coalesce(array_length(v_opcoes, 1), 0) = 0 then
    v_opcoes := array['Variados'];
  end if;

  update salas
     set estado = 'rodada', rodada = p_rodada, temas_opcoes = v_opcoes,
         escolhe_tema = v_escolhe, escolheram = v_escolheram || v_escolhe,
         pergunta_inicio = now(), pergunta_fim = now(), prontos = '{}', batata = null
   where id = p_sala;
  if s.vitoria = 'ultimo' then
    -- Último de pé: as 5 vidas valem para o jogo todo
    if p_rodada = 0 then update jogadores set vidas = 5 where sala_id = p_sala; end if;
  else
    update jogadores set vidas = coalesce(vidas_da_rodada(p_sala), 3) where sala_id = p_sala;
  end if;
end $$;

-- Fixa o tema da rodada (p_tema nulo: sorteia uma das opções) e sorteia as perguntas.
create or replace function escolher_tema(p_sala uuid, p_tema text)
returns void language plpgsql security definer set search_path = public as $$
declare s salas; v_tema text; v_tipo text; v_bloco bigint[];
begin
  select * into s from salas where id = p_sala;
  v_tipo := case when s.modos[s.rodada + 1] = 'simnao' then 'simnao' else 'multipla' end;

  v_tema := p_tema;
  if v_tema is null or not (v_tema = any (s.temas_opcoes)) then
    select o into v_tema from unnest(s.temas_opcoes) o order by random() limit 1;
  end if;

  v_bloco := array(select p.id from perguntas p
                   where p.tipo = v_tipo and p.id <> all (s.perguntas_ids)
                     and (v_tema is null or v_tema = 'Variados' or p.categoria = v_tema)
                   order by random() limit s.por_rodada);
  if coalesce(array_length(v_bloco, 1), 0) < s.por_rodada then
    -- o tema não tem perguntas suficientes: mistura temas
    v_tema := 'Variados';
    v_bloco := array(select p.id from perguntas p
                     where p.tipo = v_tipo and p.id <> all (s.perguntas_ids)
                     order by random() limit s.por_rodada);
  end if;
  if coalesce(array_length(v_bloco, 1), 0) < s.por_rodada then
    raise exception 'Acabaram as perguntas do tipo %. Cadastre mais perguntas.', v_tipo;
  end if;

  update salas
     set perguntas_ids = s.perguntas_ids || v_bloco,
         categorias = s.categorias[1:s.rodada] || coalesce(v_tema, 'Variados')
   where id = p_sala;
end $$;

-- Começa a pergunta de número p_indice
create or replace function iniciar_pergunta(p_sala uuid, p_indice int)
returns void language plpgsql security definer set search_path = public as $$
declare s salas; v_tempo int; v_leitura int; v_modo text; v_escalados uuid[]; v_janela int := 0;
begin
  select * into s from salas where id = p_sala;
  select tempo_da_pergunta(coalesce(s.modos[s.rodada + 1], 'classica'), p.tempo_segundos),
         tempo_leitura(p.texto)
    into v_tempo, v_leitura
  from perguntas p where p.id = s.perguntas_ids[p_indice + 1];
  v_tempo := coalesce(v_tempo, 15);
  v_leitura := coalesce(v_leitura, 3);
  -- 1ª pergunta da rodada: o narrador anuncia o tema antes de ler
  if p_indice % s.por_rodada = 0 then v_leitura := v_leitura + 2; end if;
  v_modo := coalesce(s.modos[s.rodada + 1], 'classica');

  -- Aposta: um jogador da vez (roda). Duelo: dois sorteados (evita repetir a dupla anterior).
  -- Quem está de fora tem 10 s para apostar antes das opções aparecerem.
  if v_modo = 'aposta' then
    v_escalados := array[proximo_da_batata(p_sala, case when p_indice % s.por_rodada = 0 then null else s.escalados[1] end)];
    v_leitura := greatest(v_leitura, 10);
  elsif v_modo = 'duelo' then
    v_escalados := array(select j.user_id from jogadores j where j.sala_id = p_sala and not j.fora
                         order by (j.user_id = any (s.escalados)), random() limit 2);
    v_leitura := greatest(v_leitura, 10);
  else
    v_escalados := '{}';
  end if;

  -- Itens: 3 s para usar antes de o narrador começar a ler (só se alguém tiver item)
  if s.itens and exists (select 1 from jogadores j where j.sala_id = p_sala and not j.fora
                                                     and coalesce(array_length(j.itens, 1), 0) > 0) then
    v_janela := 3;
  end if;
  v_leitura := v_leitura + v_janela;

  -- O narrador lê a pergunta durante a "leitura"; as opções e o cronômetro
  -- (e o bônus de rapidez) só começam em pergunta_inicio.
  update salas
     set indice = p_indice,
         estado = 'pergunta',
         -- opções em ordem aleatória: a posição i mostra a opção original ordem[i]
         ordem = array(select g from generate_series(0, coalesce(
                   (select array_length(p.opcoes, 1) from perguntas p where p.id = s.perguntas_ids[p_indice + 1]), 4) - 1) g
                 order by random()),
         pergunta_inicio = now() + make_interval(secs => v_leitura),
         pergunta_fim = now() + make_interval(secs => v_leitura + v_tempo),
         escolhe_alvo = null, alvo_ate = null, prontos = '{}', escalados = v_escalados,
         itens_ate = now() + make_interval(secs => v_janela),
         batata = case
           when coalesce(s.modos[s.rodada + 1], '') <> 'batata' then null
           when p_indice % s.por_rodada = 0 or s.batata is null
                or not exists (select 1 from jogadores j where j.sala_id = p_sala and j.user_id = s.batata)
             then (select j.user_id from jogadores j where j.sala_id = p_sala order by random() limit 1)
           else s.batata end
   where id = p_sala;
end $$;

-- =====================================================================
-- Funções chamadas pelo jogo (RPC)
-- =====================================================================

-- Temas disponíveis e quantas perguntas cada um tem
create or replace function listar_categorias()
returns table (categoria text, quantidade int)
language sql stable security definer set search_path = public as $$
  select p.categoria, count(*)::int from perguntas p group by p.categoria order by p.categoria;
$$;

-- Modos de rodada que servem para cada jeito de ganhar, só os ligados (p_modos; null = todos).
-- Resgate (Último de pé) e a Grande final (Mata-mata) entram à parte.
create or replace function modos_do_jogo(p_vitoria text, p_modos text[])
returns text[] language sql immutable as $$
  select array(select m from unnest(case p_vitoria
      when 'pontos' then array['classica', 'roubo', 'vidas', 'simnao', 'relampago', 'tudo_ou_nada', 'batata', 'aposta', 'duelo', 'dobro']
      when 'ultimo' then array['classica', 'roubo', 'vidas', 'simnao', 'relampago', 'tudo_ou_nada', 'dobro']
      else array['classica', 'roubo', 'simnao', 'relampago', 'tudo_ou_nada', 'dobro'] end) m
    where p_modos is null or m = any (p_modos));
$$;

-- Sorteia os modos das rodadas: todos aparecem antes de algum repetir e nunca o mesmo
-- duas vezes seguidas (a não ser que só haja um ligado).
create or replace function sortear_modos(p_pool text[], p_rodadas int)
returns text[] language plpgsql volatile as $$
declare v text[] := '{}';
begin
  while coalesce(array_length(v, 1), 0) < p_rodadas loop
    v := v || array(select m from unnest(p_pool) m
                    order by m = coalesce(v[array_length(v, 1)], ''), random());
  end loop;
  return v[1:p_rodadas];
end $$;

-- Cria a sala; cada rodada ganha um modo.
-- p_rodadas: Mais pontos 7, 10 ou 15; Último de pé 3, 5 ou 7; no Mata-mata é ignorado
-- (as rodadas saem no começo do jogo: uma a menos que o número de jogadores, a última é a Grande final).
-- p_modos / p_tipos_itens: modos de rodada e itens ligados (null = todos).
create or replace function criar_sala(p_rodadas int, p_nome text, p_avatar text default null, p_vitoria text default 'pontos',
                                      p_itens boolean default false, p_modos text[] default null,
                                      p_tipos_itens text[] default null)
returns text
language plpgsql security definer set search_path = public as $$
declare
  v_por      int := 5;   -- perguntas por rodada
  v_rodadas  int;
  v_modos    text[];
  v_pool     text[];
  v_codigo   text;
  v_id       uuid;
  i          int;
begin
  if auth.uid() is null then raise exception 'Faça login primeiro'; end if;
  p_nome := validar_nome(p_nome);

  p_vitoria := coalesce(p_vitoria, 'pontos');
  if p_vitoria not in ('pontos', 'ultimo', 'matamata') then raise exception 'Modo de vitória inválido'; end if;
  v_rodadas := case when p_vitoria = 'pontos' and p_rodadas in (7, 10, 15) then p_rodadas
                    when p_vitoria = 'ultimo' and p_rodadas in (3, 5, 7) then p_rodadas
                    when p_vitoria = 'matamata' then 1 end;
  if v_rodadas is null then raise exception 'Número de rodadas inválido'; end if;

  -- Modos ligados pelo host que servem para este jeito de ganhar
  v_pool := modos_do_jogo(p_vitoria, p_modos);
  if coalesce(array_length(v_pool, 1), 0) = 0 then raise exception 'Ligue pelo menos um modo de rodada'; end if;
  if p_itens and p_tipos_itens is not null
     and sortear_item(false, p_tipos_itens) is null then
    raise exception 'Ligue pelo menos um item de sabotagem';
  end if;

  if p_vitoria = 'matamata' then
    v_modos := array['classica'];   -- definido quando o jogo começa
  else
    v_modos := sortear_modos(v_pool, v_rodadas);
    if p_vitoria = 'ultimo' and (p_modos is null or 'resgate' = any (p_modos)) then
      -- no meio entram as rodadas de Resgate
      v_modos[case v_rodadas when 3 then 2 else 3 end] := 'resgate';
      if v_rodadas = 7 then v_modos[6] := 'resgate'; end if;
    end if;
  end if;

  -- Os temas são votados no início de cada rodada; aqui só confere se há perguntas.
  if (select count(*) from perguntas p where p.tipo = 'simnao')
       < v_por * (select count(*) from unnest(v_modos) m where m = 'simnao')
     or (select count(*) from perguntas p where p.tipo = 'multipla')
       < v_por * (select count(*) from unnest(v_modos) m where m <> 'simnao') then
    raise exception 'Não há perguntas suficientes para tantas rodadas. Cadastre mais ou escolha uma partida menor.';
  end if;

  loop
    v_codigo := gerar_codigo();
    exit when not exists (select 1 from salas s where s.codigo = v_codigo);
  end loop;

  insert into salas (codigo, host_id, categoria, perguntas_ids, meta_pontos, por_rodada, modos, categorias, vitoria, itens,
                     modos_permitidos, itens_permitidos)
  values (v_codigo, auth.uid(), '', '{}', 0, v_por, v_modos, '{}', p_vitoria, coalesce(p_itens, false),
          p_modos, p_tipos_itens)
  returning id into v_id;

  insert into jogadores (sala_id, user_id, nome, avatar) values (v_id, auth.uid(), p_nome, validar_avatar(p_avatar));
  insert into perfis (user_id, nome, avatar) values (auth.uid(), p_nome, validar_avatar(p_avatar))
  on conflict (user_id) do update set nome = excluded.nome, avatar = excluded.avatar, atualizado_em = now();
  return v_codigo;
end $$;

-- Entra numa sala pelo código. Quem já está nela pode voltar a qualquer momento.
create or replace function entrar_sala(p_codigo text, p_nome text, p_avatar text default null)
returns text
language plpgsql security definer set search_path = public as $$
declare s salas;
begin
  if auth.uid() is null then raise exception 'Faça login primeiro'; end if;

  select * into s from salas where codigo = upper(trim(p_codigo));
  if not found then raise exception 'Sala não encontrada'; end if;

  if eh_jogador(s.id) then
    -- voltando para a sala: ainda no lobby, dá para trocar o avatar
    if s.estado = 'lobby' and p_avatar is not null then
      update jogadores set avatar = validar_avatar(p_avatar) where sala_id = s.id and user_id = auth.uid();
    end if;
    return s.codigo;
  end if;

  if s.estado <> 'lobby' then raise exception 'Esse jogo já começou'; end if;
  if (select count(*) from jogadores j where j.sala_id = s.id) >= 12 then
    raise exception 'A sala está cheia (máximo de 12 jogadores)';
  end if;

  insert into jogadores (sala_id, user_id, nome, avatar)
  values (s.id, auth.uid(), validar_nome(p_nome), validar_avatar(p_avatar));
  insert into perfis (user_id, nome, avatar) values (auth.uid(), validar_nome(p_nome), validar_avatar(p_avatar))
  on conflict (user_id) do update set nome = excluded.nome, avatar = excluded.avatar, atualizado_em = now();
  return s.codigo;
end $$;

-- Avança o jogo: lobby → abertura da rodada → perguntas → próxima rodada → ... → fim.
-- No lobby só o host começa. Depois disso o jogo anda sozinho: todos os jogadores
-- chamam esta função quando o prazo acaba (tema: 20 s; resposta revelada: 10 s).
-- p_estado/p_indice dizem de qual momento a chamada veio; se o jogo já passou dele,
-- a chamada não faz nada (assim várias chamadas juntas avançam uma vez só).
create or replace function proxima_pergunta(p_sala uuid, p_estado text default null, p_indice int default null)
returns void
language plpgsql security definer set search_path = public as $$
declare s salas; v_n int; v_modos text[]; v_fora uuid;
begin
  select * into s from salas where id = p_sala for update;
  if not found then raise exception 'Sala não encontrada'; end if;
  if not eh_jogador(p_sala) then raise exception 'Você não está nesta sala'; end if;
  if s.estado = 'fim' then return; end if;
  if p_estado is not null and (s.estado <> p_estado or s.indice <> coalesce(p_indice, s.indice)) then
    return;  -- outro jogador já avançou
  end if;

  if s.estado = 'pergunta' and now() < s.pergunta_fim then
    raise exception 'Aguarde o tempo da pergunta acabar';
  end if;
  if s.estado = 'pergunta' and s.escolhe_alvo is not null and s.resolvida < s.indice and now() < s.alvo_ate then
    raise exception 'Espere a vítima ser escolhida';
  end if;

  if s.estado = 'lobby' and s.host_id <> auth.uid() then
    raise exception 'Só o host pode começar';
  end if;
  if s.estado = 'pergunta' then
    perform resolver_pergunta(p_sala);
    select * into s from salas where id = p_sala;
    if s.resolvida < s.indice then raise exception 'Aguarde a resposta ser revelada'; end if;
    -- 10 s para todo mundo ver a resposta (meio segundo de folga para o relógio de cada um),
    -- a não ser que todos já tenham apertado "Próxima"
    if now() < s.revelada_em + interval '9.5 seconds'
       and exists (select 1 from jogadores j where j.sala_id = p_sala and j.user_id <> all (s.prontos)) then
      raise exception 'Aguarde a próxima pergunta';
    end if;
  end if;

  if s.estado = 'lobby' then
    if s.vitoria = 'matamata' then
      -- uma rodada a menos que o número de jogadores: cada uma elimina um, a última é a final
      v_n := (select count(*) from jogadores j where j.sala_id = p_sala);
      v_modos := case when v_n <= 1 then (sortear_modos(modos_do_jogo('matamata', s.modos_permitidos), 1))
                      else sortear_modos(modos_do_jogo('matamata', s.modos_permitidos), v_n - 2) || 'duelo'::text end;
      update salas set modos = v_modos where id = p_sala;
    end if;
    perform abrir_rodada(p_sala, 0);
  elsif s.estado = 'rodada' then
    -- roleta (~4 s) + 16 s para quem foi sorteado escolher; depois o tema é sorteado
    if now() < s.pergunta_fim + interval '19.5 seconds' then
      raise exception 'Espere o tema ser escolhido';
    end if;
    perform escolher_tema(p_sala, null);
    perform iniciar_pergunta(p_sala, s.indice + 1);
  else -- pergunta (já resolvida acima)
    if jogo_acabou(p_sala) then
      -- Mata-mata: na final perde quem venceu menos duelos (empate: menos pontos no total)
      if s.vitoria = 'matamata' and coalesce(s.modos[s.rodada + 1], '') = 'duelo'
         and (select count(*) from jogadores j where j.sala_id = p_sala and not j.fora) >= 2 then
        select j.user_id into v_fora from jogadores j
         where j.sala_id = p_sala and not j.fora
         order by coalesce((select sum(e.delta) from eventos e
                            where e.sala_id = p_sala and e.user_id = j.user_id
                              and e.indice >= s.rodada * s.por_rodada), 0),
                  j.pontos, random()
         limit 1;
        update jogadores set fora = true, fora_em = s.indice where sala_id = p_sala and user_id = v_fora;
      end if;
      update salas set estado = 'fim' where id = p_sala;
    elsif s.vitoria = 'pontos' and coalesce(s.modos[s.rodada + 1], '') = 'vidas'
          and (s.indice + 1) % s.por_rodada <> 0
          and (select count(*) from jogadores j where j.sala_id = p_sala) >= 2
          and (select count(*) from jogadores j where j.sala_id = p_sala and j.vidas > 0) <= 1 then
      -- Sobrevivência decidida: pula as perguntas que sobraram da rodada
      update salas set indice = (s.rodada + 1) * s.por_rodada - 1,
                       resolvida = (s.rodada + 1) * s.por_rodada - 1
       where id = p_sala;
      if s.rodada + 1 >= array_length(s.modos, 1) then
        update salas set estado = 'fim' where id = p_sala;
      else
        perform abrir_rodada(p_sala, s.rodada + 1);
      end if;
    elsif (s.indice + 1) % s.por_rodada = 0 then
      -- Mata-mata: sai quem tem menos pontos (empate: quem fez menos na rodada)
      if s.vitoria = 'matamata'
         and (select count(*) from jogadores j where j.sala_id = p_sala and not j.fora) > 2 then
        select j.user_id into v_fora from jogadores j
         where j.sala_id = p_sala and not j.fora
         order by j.pontos,
                  coalesce((select sum(e.delta) from eventos e
                            where e.sala_id = p_sala and e.user_id = j.user_id
                              and e.indice >= s.rodada * s.por_rodada), 0),
                  random()
         limit 1;
        update jogadores set fora = true, fora_em = s.indice where sala_id = p_sala and user_id = v_fora;
      end if;
      perform abrir_rodada(p_sala, s.rodada + 1);
    else
      perform iniciar_pergunta(p_sala, s.indice + 1);
    end if;
  end if;
end $$;

-- "Próxima": marca que o jogador já viu a resposta. Quando todos marcam, avança na hora.
create or replace function confirmar_proxima(p_sala uuid, p_indice int)
returns void
language plpgsql security definer set search_path = public as $$
declare s salas;
begin
  select * into s from salas where id = p_sala for update;
  if not found or not eh_jogador(p_sala) then raise exception 'Você não está nesta sala'; end if;
  if s.estado <> 'pergunta' or s.indice <> p_indice or s.resolvida < s.indice then return; end if;

  if auth.uid() <> all (s.prontos) then
    s.prontos := s.prontos || auth.uid();
    update salas set prontos = s.prontos where id = p_sala;
  end if;

  if not exists (select 1 from jogadores j where j.sala_id = p_sala and j.user_id <> all (s.prontos)) then
    perform proxima_pergunta(p_sala, 'pergunta', p_indice);
  end if;
end $$;

-- Pergunta atual SEM o gabarito. Resposta correta, pontos e acontecimentos
-- só aparecem depois que a pergunta é resolvida (tempo acabou ou todos responderam).
create or replace function pergunta_atual(p_sala uuid)
returns table (indice int, total int, rodada int, total_rodadas int, modo text, categoria text,
               numero_na_rodada int, por_rodada int,
               texto text, opcoes text[], tempo_segundos int,
               inicio timestamptz, fim timestamptz, agora timestamptz,
               resposta_correta int, minha_opcao int, meus_pontos int,
               eventos text[], fim_de_jogo boolean,
               escolhe_alvo uuid, alvo_ate timestamptz, revelada_em timestamptz,
               itens_ate timestamptz, efeitos text[], ocultas int[], sabotagens text[])
language plpgsql security definer set search_path = public as $$
#variable_conflict use_column
begin
  perform resolver_pergunta(p_sala);

  return query
  select s.indice,
         array_length(s.modos, 1) * s.por_rodada,
         s.rodada,
         array_length(s.modos, 1),
         coalesce(s.modos[s.rodada + 1], 'classica'),
         coalesce(s.categorias[s.rodada + 1], ''),
         s.indice % s.por_rodada + 1,
         s.por_rodada,
         p.texto,
         array(select p.opcoes[o + 1] from unnest(s.ordem) with ordinality as x(o, n) order by n),
         tempo_da_pergunta(coalesce(s.modos[s.rodada + 1], 'classica'), p.tempo_segundos),
         s.pergunta_inicio,
         s.pergunta_fim,
         now(),
         case when s.resolvida >= s.indice then array_position(s.ordem, p.resposta_correta) - 1 end,
         array_position(s.ordem, a.opcao) - 1,
         case when s.resolvida >= s.indice then
           coalesce((select sum(e.delta) from eventos e
                     where e.sala_id = s.id and e.indice = s.indice and e.user_id = auth.uid()), 0)::int
         end,
         case when s.resolvida >= s.indice then
           array(select e.texto from eventos e
                 where e.sala_id = s.id and e.indice = s.indice and e.texto is not null order by e.id)
         else '{}'::text[] end,
         (s.resolvida >= s.indice and jogo_acabou(s.id)),
         s.escolhe_alvo,
         s.alvo_ate,
         case when s.resolvida >= s.indice then s.revelada_em end,
         s.itens_ate,
         -- itens usados em mim (só depois da hora dos itens)
         case when now() >= s.itens_ate then
           array(select u.item from itens_usados u where u.sala_id = s.id and u.indice = s.indice and u.alvo = auth.uid())
         else '{}'::text[] end,
         -- 50/50: as posições (na tela) de respostas erradas que somem para mim
         case when exists (select 1 from itens_usados u where u.sala_id = s.id and u.indice = s.indice
                                                         and u.user_id = auth.uid() and u.item = 'cinquenta') then
           array(select array_position(s.ordem, o) - 1 from generate_series(0, array_length(p.opcoes, 1) - 1) o
                 where o <> p.resposta_correta
                 order by md5(auth.uid()::text || s.id::text || s.indice::text || o::text)
                 limit array_length(p.opcoes, 1) - 2)
         else '{}'::int[] end,
         -- quem usou o quê em quem: "item|quem|alvo|id do alvo" (depois da hora dos itens)
         case when now() >= s.itens_ate then
           array(select u.item || '|' || j.nome || '|' || coalesce(k.nome, '') || '|' || coalesce(u.alvo::text, '')
                 from itens_usados u join jogadores j on j.sala_id = u.sala_id and j.user_id = u.user_id
                 left join jogadores k on k.sala_id = u.sala_id and k.user_id = u.alvo
                 where u.sala_id = s.id and u.indice = s.indice order by u.criada_em)
         else '{}'::text[] end
  from salas s
  join perguntas p on p.id = s.perguntas_ids[s.indice + 1]
  left join respostas a on a.sala_id = s.id and a.indice = s.indice and a.user_id = auth.uid()
  where s.id = p_sala and s.estado = 'pergunta' and eh_jogador(s.id);
end $$;

-- Responde a pergunta atual (os pontos são calculados quando ela termina).
-- p_alvo: não é mais usado (a vítima é escolhida depois, por quem acertar primeiro).
create or replace function responder(p_sala uuid, p_opcao int, p_alvo uuid default null)
returns void
language plpgsql security definer set search_path = public as $$
declare
  s salas;
  p perguntas;
  v_modo text;
  v_aptos int;
  v_respostas int;
begin
  select * into s from salas where id = p_sala for update;
  if not found or s.estado <> 'pergunta' then raise exception 'Nenhuma pergunta ativa'; end if;
  if not eh_jogador(p_sala) then raise exception 'Você não está nesta sala'; end if;
  if s.resolvida >= s.indice or now() > s.pergunta_fim + interval '1 second'
     or s.escolhe_alvo is not null then   -- roubo / sobrevivência: alguém já acertou primeiro
    raise exception 'Tempo esgotado';
  end if;
  if now() < s.pergunta_inicio then
    raise exception 'Espere as opções aparecerem';
  end if;

  v_modo := coalesce(s.modos[s.rodada + 1], 'classica');
  if now() < s.pergunta_inicio + interval '3 seconds' and exists (
       select 1 from itens_usados u where u.sala_id = p_sala and u.indice = s.indice
                                     and u.alvo = auth.uid() and u.item = 'congelar') then
    raise exception 'Você está congelado!';
  end if;
  if v_modo <> 'resgate' and exists (select 1 from jogadores j
                                     where j.sala_id = p_sala and j.user_id = auth.uid() and j.fora) then
    raise exception 'Você está fora do jogo';
  end if;
  if v_modo = 'vidas' and exists (select 1 from jogadores j
                                  where j.sala_id = p_sala and j.user_id = auth.uid() and j.vidas <= 0) then
    raise exception 'Você foi eliminado nesta rodada';
  end if;

  if v_modo = 'batata' and s.batata is distinct from auth.uid() then
    raise exception 'Só quem está com a bomba responde';
  end if;
  if v_modo in ('aposta', 'duelo') and auth.uid() <> all (s.escalados) then
    raise exception 'Nesta pergunta você só aposta';
  end if;

  select * into p from perguntas where id = s.perguntas_ids[s.indice + 1];
  if p_opcao < 0 or p_opcao >= array_length(p.opcoes, 1) then raise exception 'Opção inválida'; end if;
  p_opcao := s.ordem[p_opcao + 1];   -- a tela mostra as opções embaralhadas

  if exists (select 1 from respostas r
             where r.sala_id = p_sala and r.user_id = auth.uid() and r.indice = s.indice) then
    raise exception 'Você já respondeu';
  end if;

  -- tempo de resposta desde que as opções apareceram (para o congelado, 3 s depois)
  insert into respostas (sala_id, user_id, indice, opcao, tempo_ms)
  values (p_sala, auth.uid(), s.indice, p_opcao,
          greatest(0, round(extract(epoch from (now() - s.pergunta_inicio)) * 1000)
                      - case when exists (select 1 from itens_usados u where u.sala_id = p_sala and u.indice = s.indice
                                                                         and u.alvo = auth.uid() and u.item = 'congelar')
                             then 3000 else 0 end)::int);
  update jogadores set ultima_resposta = s.indice where sala_id = p_sala and user_id = auth.uid();

  -- Relâmpago: a primeira resposta certa encerra a pergunta na hora.
  if v_modo = 'relampago' and p_opcao = p.resposta_correta then
    update salas set pergunta_fim = least(pergunta_fim, now()) where id = p_sala;
    perform resolver_pergunta(p_sala);
    return;
  end if;

  -- Roubo / Sobrevivência: a primeira resposta certa encerra a pergunta e
  -- quem acertou tem 10 s para escolher a vítima (se houver alguém para atacar).
  if v_modo in ('roubo', 'vidas') and p_opcao = p.resposta_correta then
    if exists (select 1 from jogadores j
               where j.sala_id = p_sala and j.user_id <> auth.uid() and not j.fora
                 and (case when v_modo = 'roubo' then j.pontos > 0 else j.vidas > 0 end)) then
      update salas set pergunta_fim = least(pergunta_fim, now()),
                       escolhe_alvo = auth.uid(),
                       alvo_ate = now() + interval '10 seconds'
       where id = p_sala;
    else
      update salas set pergunta_fim = least(pergunta_fim, now()) where id = p_sala;
      perform resolver_pergunta(p_sala);
    end if;
    return;
  end if;

  -- Todos que podiam responder já responderam? Encerra e calcula agora.
  select count(*) into v_aptos from jogadores j
   where j.sala_id = p_sala and (v_modo <> 'vidas' or j.vidas > 0)
     and (not j.fora or v_modo = 'resgate')
     and (v_modo <> 'batata' or j.user_id = s.batata)
     and (v_modo not in ('aposta', 'duelo') or j.user_id = any (s.escalados));
  select count(*) into v_respostas from respostas r
   where r.sala_id = p_sala and r.indice = s.indice;
  if v_respostas >= v_aptos then
    update salas set pergunta_fim = least(pergunta_fim, now()) where id = p_sala;
    perform resolver_pergunta(p_sala);
  end if;
end $$;

-- Roubo / Sobrevivência: quem acertou primeiro escolhe a vítima; a pergunta é resolvida na hora.
create or replace function escolher_alvo(p_sala uuid, p_alvo uuid)
returns void
language plpgsql security definer set search_path = public as $$
declare s salas; v_modo text;
begin
  select * into s from salas where id = p_sala for update;
  if not found or s.estado <> 'pergunta' or s.resolvida >= s.indice then
    raise exception 'Esta pergunta já terminou';
  end if;
  if s.escolhe_alvo is distinct from auth.uid() then raise exception 'Não é a sua vez de escolher'; end if;
  if now() > s.alvo_ate + interval '1 second' then raise exception 'O tempo para escolher acabou'; end if;

  v_modo := coalesce(s.modos[s.rodada + 1], 'classica');
  if p_alvo is null or p_alvo = auth.uid() or not exists (
       select 1 from jogadores j
       where j.sala_id = p_sala and j.user_id = p_alvo and not j.fora
         and (case when v_modo = 'roubo' then j.pontos > 0 else j.vidas > 0 end)) then
    raise exception 'Escolha um adversário válido';
  end if;

  update respostas set alvo = p_alvo
   where sala_id = p_sala and indice = s.indice and user_id = auth.uid();
  update salas set alvo_ate = now() where id = p_sala;
  perform resolver_pergunta(p_sala);
end $$;

-- Quem foi sorteado escolhe o tema; a rodada começa na hora.
create or replace function definir_tema(p_sala uuid, p_tema text)
returns void
language plpgsql security definer set search_path = public as $$
declare s salas;
begin
  select * into s from salas where id = p_sala for update;
  if not found or s.estado <> 'rodada' then raise exception 'O tema já foi escolhido'; end if;
  if s.escolhe_tema is distinct from auth.uid() then raise exception 'Não é a sua vez de escolher o tema'; end if;
  if not (p_tema = any (s.temas_opcoes)) then raise exception 'Tema inválido'; end if;

  perform escolher_tema(p_sala, p_tema);
  perform iniciar_pergunta(p_sala, s.indice + 1);
end $$;

-- Placar (os pontos só mudam quando cada pergunta termina).
create or replace function placar(p_sala uuid)
returns table (user_id uuid, nome text, pontos int, respondeu boolean, vidas int, eliminado boolean, avatar text,
               tempo_ms int, acertou boolean, batata boolean, pronto boolean,
               escalado boolean, palpite text, valor_aposta int, fora boolean, fora_em int,
               itens text[], qtd_itens int, turbo boolean)
language plpgsql security definer set search_path = public as $$
#variable_conflict use_column
begin
  perform resolver_pergunta(p_sala);

  return query
  select j.user_id,
         j.nome,
         j.pontos,
         coalesce(s.estado = 'pergunta' and j.ultima_resposta = s.indice, false),
         j.vidas,
         -- não pode responder agora: fora do jogo (menos no Resgate) ou sem vidas na Sobrevivência
         coalesce(case when s.vitoria <> 'pontos' and j.fora then coalesce(s.modos[s.rodada + 1], '') <> 'resgate' or s.estado = 'fim'
                       else s.estado in ('rodada', 'pergunta') and coalesce(s.modos[s.rodada + 1], '') = 'vidas' and j.vidas <= 0 end, false),
         j.avatar,
         -- quanto tempo levou para responder a pergunta atual (desde que as opções apareceram)
         case when s.estado = 'pergunta' and r.opcao is not null then
           greatest(0, round(extract(epoch from (r.criada_em - s.pergunta_inicio)) * 1000))::int end,
         -- se acertou: só depois que a resposta é revelada
         case when s.estado = 'pergunta' and s.resolvida >= s.indice then
           coalesce(r.opcao = p.resposta_correta, false) end,
         -- coalesce: sem bomba / lista vazia daria nulo, e o app espera verdadeiro ou falso
         coalesce(s.estado = 'pergunta' and s.batata = j.user_id, false),
         coalesce(s.estado = 'pergunta' and j.user_id = any (s.prontos), false),
         coalesce(s.estado = 'pergunta' and j.user_id = any (s.escalados), false),
         case when j.user_id = auth.uid() or now() >= s.pergunta_inicio then b.palpite end,
         case when j.user_id = auth.uid() or now() >= s.pergunta_inicio then b.valor end,
         j.fora,
         j.fora_em,
         j.itens,   -- todos veem os itens de todos
         coalesce(array_length(j.itens, 1), 0),
         j.turbo
  from jogadores j
  join salas s on s.id = j.sala_id
  left join respostas r on r.sala_id = s.id and r.user_id = j.user_id and r.indice = s.indice
  left join perguntas p on p.id = s.perguntas_ids[s.indice + 1]
  left join apostas b on b.sala_id = s.id and b.indice = s.indice and b.user_id = j.user_id and s.estado = 'pergunta'
  where j.sala_id = p_sala and eh_jogador(p_sala)
  -- Último de pé / Mata-mata: quem está no jogo primeiro; quem saiu por último vem antes
  order by (s.vitoria <> 'pontos' and j.fora),
           case when s.vitoria = 'ultimo' then j.vidas end desc nulls last,
           case when s.vitoria <> 'pontos' then j.fora_em end desc nulls first,
           j.pontos desc, j.entrou_em;
end $$;

-- =====================================================================
-- Contas: perfil, estatísticas e histórico
-- =====================================================================
-- Quem joga como convidado e depois cria conta continua com o mesmo user_id,
-- então o histórico de convidado vai junto.
create table if not exists perfis (
  user_id       uuid primary key,
  nome          text not null default '',
  avatar        text,
  atualizado_em timestamptz not null default now()
);

-- Uma linha por jogador em cada partida terminada (fica mesmo se a sala for apagada).
create table if not exists partidas_jogadas (
  sala_id         uuid not null,
  user_id         uuid not null,
  codigo          text not null,
  terminou_em     timestamptz not null default now(),
  vitoria         text not null,
  rodadas         int  not null,
  colocacao       int  not null,
  total_jogadores int  not null,
  pontos          int  not null,
  acertos         int  not null,
  respondidas     int  not null,
  perguntas       int  not null,
  vencedor        text not null,
  jogadores       text[] not null,
  temas           jsonb not null default '{}',   -- {"Ciência": [acertos, respondidas], ...}
  primary key (sala_id, user_id)
);
alter table partidas_jogadas add column if not exists tempo_total_ms bigint;  -- soma dos tempos de resposta
alter table partidas_jogadas add column if not exists com_tempo      int;     -- quantas respostas têm tempo
alter table partidas_jogadas add column if not exists tempo_acertos_ms bigint; -- soma dos tempos só dos acertos
alter table partidas_jogadas add column if not exists acertos_com_tempo int;
create index if not exists partidas_jogadas_usuario on partidas_jogadas (user_id, terminou_em desc);

-- Admins: adicione pelo SQL Editor (veja o README).
create table if not exists admins (
  user_id   uuid primary key,
  criado_em timestamptz not null default now()
);

alter table perfis           enable row level security;  -- sem policy: só pelas funções
alter table partidas_jogadas enable row level security;
alter table admins           enable row level security;
revoke all on perfis, partidas_jogadas, admins from anon, authenticated;

-- Quando a partida termina, guarda o resultado de cada jogador.
create or replace function registrar_partida()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_nomes text[]; v_vencedor text; v_total int;
begin
  with ord as (
    select j.user_id, j.nome, j.pontos,
           row_number() over (order by (new.vitoria <> 'pontos' and j.fora),
                                       case when new.vitoria = 'ultimo' then j.vidas end desc nulls last,
                                       case when new.vitoria <> 'pontos' then j.fora_em end desc nulls first,
                                       j.pontos desc, j.entrou_em)::int as lugar
    from jogadores j where j.sala_id = new.id
  )
  select array_agg(o.nome order by o.lugar), (array_agg(o.nome order by o.lugar))[1], count(*)
    into v_nomes, v_vencedor, v_total
  from ord o;
  if coalesce(v_total, 0) = 0 then return new; end if;

  insert into partidas_jogadas (sala_id, user_id, codigo, vitoria, rodadas, colocacao, total_jogadores,
                                pontos, acertos, respondidas, perguntas, vencedor, jogadores, temas,
                                tempo_total_ms, com_tempo, tempo_acertos_ms, acertos_com_tempo)
  select new.id, o.user_id, new.codigo, new.vitoria, coalesce(array_length(new.modos, 1), 0), o.lugar, v_total,
         o.pontos,
         coalesce((select count(*) from respostas a join perguntas q on q.id = new.perguntas_ids[a.indice + 1]
                   where a.sala_id = new.id and a.user_id = o.user_id and a.opcao = q.resposta_correta), 0),
         coalesce((select count(*) from respostas a where a.sala_id = new.id and a.user_id = o.user_id), 0),
         greatest(new.indice + 1, 0),
         v_vencedor, v_nomes,
         coalesce((select jsonb_object_agg(t.categoria, jsonb_build_array(t.certas, t.feitas))
                   from (select q.categoria, count(*) filter (where a.opcao = q.resposta_correta) as certas, count(*) as feitas
                         from respostas a join perguntas q on q.id = new.perguntas_ids[a.indice + 1]
                         where a.sala_id = new.id and a.user_id = o.user_id
                         group by q.categoria) t), '{}'::jsonb),
         (select sum(a.tempo_ms) from respostas a where a.sala_id = new.id and a.user_id = o.user_id),
         (select count(a.tempo_ms) from respostas a where a.sala_id = new.id and a.user_id = o.user_id)::int,
         (select sum(a.tempo_ms) from respostas a join perguntas q on q.id = new.perguntas_ids[a.indice + 1]
           where a.sala_id = new.id and a.user_id = o.user_id and a.opcao = q.resposta_correta),
         (select count(a.tempo_ms) from respostas a join perguntas q on q.id = new.perguntas_ids[a.indice + 1]
           where a.sala_id = new.id and a.user_id = o.user_id and a.opcao = q.resposta_correta)::int
  from (
    select j.user_id, j.pontos,
           row_number() over (order by (new.vitoria <> 'pontos' and j.fora),
                                       case when new.vitoria = 'ultimo' then j.vidas end desc nulls last,
                                       case when new.vitoria <> 'pontos' then j.fora_em end desc nulls first,
                                       j.pontos desc, j.entrou_em)::int as lugar
    from jogadores j where j.sala_id = new.id
  ) o
  on conflict do nothing;
  return new;
end $$;

drop trigger if exists salas_registrar_partida on salas;
create trigger salas_registrar_partida
  after update of estado on salas
  for each row when (new.estado = 'fim' and old.estado is distinct from 'fim')
  execute function registrar_partida();

-- Quem está na tabela admins vê o painel do admin.
create or replace function eh_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and exists (select 1 from admins a where a.user_id = auth.uid());
$$;

-- Apelido e avatar salvos (a sala também atualiza o perfil ao criar ou entrar).
create or replace function meu_perfil()
returns table (nome text, avatar text, conta boolean, email text, admin boolean)
language sql stable security definer set search_path = public as $$
  select coalesce(p.nome, ''), p.avatar,
         coalesce((select not coalesce(u.is_anonymous, false) and u.email is not null
                   from auth.users u where u.id = auth.uid()), false),
         (select u.email from auth.users u where u.id = auth.uid())::text,
         eh_admin()
  from (select 1) x left join perfis p on p.user_id = auth.uid();
$$;

create or replace function salvar_perfil(p_nome text, p_avatar text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Faça login'; end if;
  insert into perfis (user_id, nome, avatar) values (auth.uid(), validar_nome(p_nome), validar_avatar(p_avatar))
  on conflict (user_id) do update set nome = excluded.nome, avatar = excluded.avatar, atualizado_em = now();
end $$;

create or replace function minhas_estatisticas()
returns table (partidas int, vitorias int, podios int, pontos_total int, maior_pontuacao int,
               acertos int, respondidas int, melhor_tema text, melhor_tema_pct int, pior_tema text, pior_tema_pct int,
               tempo_medio_ms int, tempo_medio_acerto_ms int)
language sql stable security definer set search_path = public as $$
  with minhas as (select * from partidas_jogadas where user_id = auth.uid()),
  temas as (
    select t.key as tema, sum((t.value ->> 0)::int) as certas, sum((t.value ->> 1)::int) as feitas
    from minhas m, jsonb_each(m.temas) t group by t.key having sum((t.value ->> 1)::int) >= 3
  ),
  melhor as (select tema, round(100.0 * certas / feitas)::int pct from temas order by certas::numeric / feitas desc, feitas desc limit 1),
  pior   as (select tema, round(100.0 * certas / feitas)::int pct from temas order by certas::numeric / feitas, feitas desc limit 1)
  select count(*)::int,
         count(*) filter (where colocacao = 1)::int,
         count(*) filter (where colocacao <= 3)::int,
         coalesce(sum(pontos), 0)::int,
         coalesce(max(pontos), 0)::int,
         coalesce(sum(acertos), 0)::int,
         coalesce(sum(respondidas), 0)::int,
         (select tema from melhor), (select pct from melhor),
         (select tema from pior), (select pct from pior),
         (sum(tempo_total_ms) / nullif(sum(com_tempo), 0))::int,
         (sum(tempo_acertos_ms) / nullif(sum(acertos_com_tempo), 0))::int
  from minhas;
$$;

create or replace function meu_historico(p_limite int default 30)
returns table (sala_id uuid, codigo text, terminou_em timestamptz, vitoria text, rodadas int, colocacao int,
               total_jogadores int, pontos int, acertos int, respondidas int, vencedor text, jogadores text[])
language sql stable security definer set search_path = public as $$
  select m.sala_id, m.codigo, m.terminou_em, m.vitoria, m.rodadas, m.colocacao, m.total_jogadores,
         m.pontos, m.acertos, m.respondidas, m.vencedor, m.jogadores
  from partidas_jogadas m
  where m.user_id = auth.uid()
  order by m.terminou_em desc
  limit least(greatest(coalesce(p_limite, 30), 1), 100);
$$;

-- =====================================================================
-- Painel do admin (só leitura: assiste as partidas, não mexe em nada)
-- =====================================================================
-- Última coisa que aconteceu na sala (para saber se ainda está rolando).
create or replace function ultima_atividade(s salas)
returns timestamptz language sql stable set search_path = public as $$
  select greatest(s.criada_em, s.pergunta_inicio, s.pergunta_fim,
                  (select max(j.entrou_em) from jogadores j where j.sala_id = s.id),
                  (select max(a.criada_em) from respostas a where a.sala_id = s.id));
$$;

create or replace function admin_resumo()
returns table (salas_ao_vivo int, jogando_agora int, partidas_hoje int, jogadores_hoje int, contas int, partidas_total int)
language plpgsql stable security definer set search_path = public as $$
begin
  if not eh_admin() then raise exception 'Só para admins'; end if;
  return query
  select (select count(*) from salas s where s.estado <> 'fim' and ultima_atividade(s) > now() - interval '20 minutes')::int,
         (select count(*) from jogadores j join salas s on s.id = j.sala_id
           where s.estado <> 'fim' and ultima_atividade(s) > now() - interval '20 minutes')::int,
         (select count(distinct m.sala_id) from partidas_jogadas m where m.terminou_em >= date_trunc('day', now()))::int,
         (select count(distinct m.user_id) from partidas_jogadas m where m.terminou_em >= date_trunc('day', now()))::int,
         (select count(*) from auth.users u where not coalesce(u.is_anonymous, false) and u.email is not null)::int,
         (select count(distinct m.sala_id) from partidas_jogadas m)::int;
end $$;

-- p_todas = false: só as que estão rolando (atividade nos últimos 20 min e não terminadas).
create or replace function admin_salas(p_todas boolean default false)
returns table (id uuid, codigo text, estado text, vitoria text, itens boolean, rodada int, total_rodadas int,
               modo text, categoria text, indice int, total_perguntas int, jogadores int, nomes text[],
               host text, lider text, lider_pontos int, criada_em timestamptz, ultima_atividade timestamptz, ao_vivo boolean)
language plpgsql stable security definer set search_path = public as $$
begin
  if not eh_admin() then raise exception 'Só para admins'; end if;
  return query
  select s.id, s.codigo, s.estado, s.vitoria, s.itens, s.rodada, coalesce(array_length(s.modos, 1), 0),
         coalesce(s.modos[s.rodada + 1], ''), coalesce(s.categorias[s.rodada + 1], ''),
         s.indice, coalesce(array_length(s.modos, 1), 0) * s.por_rodada,
         (select count(*) from jogadores j where j.sala_id = s.id)::int,
         array(select j.nome from jogadores j where j.sala_id = s.id order by j.entrou_em),
         (select j.nome from jogadores j where j.sala_id = s.id and j.user_id = s.host_id),
         l.nome, l.pontos,
         s.criada_em, ultima_atividade(s),
         s.estado <> 'fim' and ultima_atividade(s) > now() - interval '20 minutes'
  from salas s
  left join lateral (select j.nome, j.pontos from jogadores j where j.sala_id = s.id
                     order by j.pontos desc, j.entrou_em limit 1) l on true
  where p_todas or (s.estado <> 'fim' and ultima_atividade(s) > now() - interval '20 minutes')
  order by (s.estado <> 'fim' and ultima_atividade(s) > now() - interval '20 minutes') desc, ultima_atividade(s) desc
  limit 100;
end $$;

-- Jogadores da sala, com a resposta da pergunta atual (o admin vê antes de revelar).
create or replace function admin_jogadores(p_sala uuid)
returns table (user_id uuid, nome text, avatar text, pontos int, vidas int, fora boolean, itens text[], turbo boolean,
               conta boolean, host boolean, respondeu boolean, opcao int, acertou boolean, tempo_ms int, entrou_em timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  if not eh_admin() then raise exception 'Só para admins'; end if;
  return query
  select j.user_id, j.nome, j.avatar, j.pontos, j.vidas, j.fora, j.itens, j.turbo,
         coalesce((select not coalesce(u.is_anonymous, false) and u.email is not null from auth.users u where u.id = j.user_id), false),
         j.user_id = s.host_id,
         s.estado = 'pergunta' and a.opcao is not null,
         case when s.estado = 'pergunta' and a.opcao is not null then array_position(s.ordem, a.opcao) - 1 end,
         case when s.estado = 'pergunta' and a.opcao is not null then a.opcao = q.resposta_correta end,
         case when s.estado = 'pergunta' and a.opcao is not null then
           greatest(0, round(extract(epoch from (a.criada_em - s.pergunta_inicio)) * 1000))::int end,
         j.entrou_em
  from jogadores j
  join salas s on s.id = j.sala_id
  left join respostas a on a.sala_id = s.id and a.user_id = j.user_id and a.indice = s.indice
  left join perguntas q on q.id = s.perguntas_ids[s.indice + 1]
  where j.sala_id = p_sala
  order by (s.vitoria <> 'pontos' and j.fora),
           case when s.vitoria = 'ultimo' then j.vidas end desc nulls last,
           case when s.vitoria <> 'pontos' then j.fora_em end desc nulls first,
           j.pontos desc, j.entrou_em;
end $$;

-- Pergunta atual com a resposta certa (na ordem em que os jogadores veem).
create or replace function admin_pergunta(p_sala uuid)
returns table (indice int, rodada int, total_rodadas int, modo text, categoria text, numero_na_rodada int, por_rodada int,
               texto text, opcoes text[], correta int, inicio timestamptz, fim timestamptz, agora timestamptz,
               revelada boolean, sabotagens text[])
language plpgsql stable security definer set search_path = public as $$
begin
  if not eh_admin() then raise exception 'Só para admins'; end if;
  return query
  select s.indice, s.rodada, coalesce(array_length(s.modos, 1), 0),
         coalesce(s.modos[s.rodada + 1], ''), coalesce(s.categorias[s.rodada + 1], ''),
         s.indice % s.por_rodada + 1, s.por_rodada,
         q.texto,
         array(select q.opcoes[o + 1] from unnest(s.ordem) with ordinality as x(o, n) order by n),
         array_position(s.ordem, q.resposta_correta) - 1,
         s.pergunta_inicio, s.pergunta_fim, now(),
         s.resolvida >= s.indice,
         array(select u.item || '|' || j.nome || '|' || coalesce(k.nome, '')
               from itens_usados u join jogadores j on j.sala_id = u.sala_id and j.user_id = u.user_id
               left join jogadores k on k.sala_id = u.sala_id and k.user_id = u.alvo
               where u.sala_id = s.id and u.indice = s.indice order by u.criada_em)
  from salas s
  join perguntas q on q.id = s.perguntas_ids[s.indice + 1]
  where s.id = p_sala and s.estado = 'pergunta';
end $$;

create or replace function admin_eventos(p_sala uuid)
returns table (indice int, texto text, criada_em timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  if not eh_admin() then raise exception 'Só para admins'; end if;
  return query
  select e.indice, e.texto, e.criada_em from eventos e
  where e.sala_id = p_sala and e.texto is not null
  order by e.id desc limit 25;
end $$;

-- ---------------------------------------------------------------------
-- Permissões das funções
-- ---------------------------------------------------------------------
revoke execute on function gerar_codigo(), eh_jogador(uuid), validar_nome(text),
  tempo_da_pergunta(text, int), aplicar_pontos(uuid, int, uuid, int, text),
  resolver_pergunta(uuid), abrir_rodada(uuid, int), iniciar_pergunta(uuid, int),
  tempo_leitura(text), escolher_tema(uuid, text), validar_avatar(text), vidas_da_rodada(uuid),
  proximo_da_batata(uuid, uuid), jogo_acabou(uuid), sortear_item(boolean, text[]), rodada_de_itens(salas),
  modos_do_jogo(text, text[]), sortear_modos(text[], int),
  registrar_partida(), ultima_atividade(salas)
  from public, anon, authenticated;

revoke execute on function listar_categorias(), criar_sala(int, text, text, text, boolean, text[], text[]), entrar_sala(text, text, text),
  proxima_pergunta(uuid, text, int), pergunta_atual(uuid), responder(uuid, int, uuid), placar(uuid),
  definir_tema(uuid, text), escolher_alvo(uuid, uuid), confirmar_proxima(uuid, int), apostar(uuid, text, int),
  usar_item(uuid, text, uuid), meu_perfil(), salvar_perfil(text, text), minhas_estatisticas(), meu_historico(int),
  eh_admin(), admin_resumo(), admin_salas(boolean), admin_jogadores(uuid), admin_pergunta(uuid), admin_eventos(uuid)
  from public, anon;

grant execute on function listar_categorias(), criar_sala(int, text, text, text, boolean, text[], text[]), entrar_sala(text, text, text),
  proxima_pergunta(uuid, text, int), pergunta_atual(uuid), responder(uuid, int, uuid), placar(uuid),
  definir_tema(uuid, text), escolher_alvo(uuid, uuid), confirmar_proxima(uuid, int), apostar(uuid, text, int),
  usar_item(uuid, text, uuid), meu_perfil(), salvar_perfil(text, text), minhas_estatisticas(), meu_historico(int),
  eh_admin(), admin_resumo(), admin_salas(boolean), admin_jogadores(uuid), admin_pergunta(uuid), admin_eventos(uuid)
  to authenticated;

-- ---------------------------------------------------------------------
-- Opcional: apagar salas com mais de 1 dia (ative a extensão pg_cron em
-- Database → Extensions e descomente as linhas abaixo).
-- ---------------------------------------------------------------------
-- select cron.schedule('limpar-salas', '0 4 * * *',
--   $$ delete from salas where criada_em < now() - interval '1 day' $$);
