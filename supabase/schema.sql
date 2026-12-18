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
--   * Na criação da sala o host escolhe a meta (1000, 2000 ou 3000 pontos),
--     que define o número de rodadas (3, 5 ou 7), com 5 perguntas cada.
--   * Cada rodada tem um modo: a 1ª é sempre "classica", a última é sempre
--     "dobro" e as do meio são modos especiais sorteados.
--   * Na abertura de cada rodada um jogador é sorteado (em rodízio) para escolher
--     o tema entre 3 opções; as perguntas da rodada são sorteadas desse tema.
--   * A ordem das opções é embaralhada a cada pergunta.
--   * No roubo e na sobrevivência cada jogador escolhe o alvo (de quem roubar /
--     de quem tirar a vida). Sem escolha, o alvo é o adversário com mais pontos.
--   * Quem chegar à meta primeiro vence (o jogo acaba no fim da pergunta).
--     Se as rodadas acabarem antes, vence quem tiver mais pontos.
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
                        'escolher_tema', 'votar_tema', 'definir_tema', 'validar_avatar')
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
alter table salas     add column if not exists escolhe_tema    uuid;                          -- quem escolhe o tema da rodada
alter table salas     add column if not exists escolheram      uuid[] not null default '{}';  -- quem já escolheu (rodízio)
alter table jogadores add column if not exists voto_tema       text;
alter table jogadores add column if not exists avatar          text;   -- imagem escolhida (wwwroot/img/avatares/<avatar>.webp)
alter table respostas add column if not exists alvo            uuid;
alter table respostas alter column pontos set default 0;     -- coluna antiga, não usada mais
alter table salas     alter column categoria drop not null;  -- coluna antiga, não usada mais
alter table salas     alter column categoria set default '';

alter table perguntas drop constraint if exists perguntas_tipo_check;
alter table perguntas add constraint perguntas_tipo_check check (tipo in ('multipla', 'simnao'));
alter table salas drop constraint if exists salas_estado_check;
alter table salas add constraint salas_estado_check check (estado in ('lobby', 'rodada', 'pergunta', 'fim'));

-- ---------------------------------------------------------------------
-- Segurança (RLS e permissões)
-- ---------------------------------------------------------------------
alter table perguntas enable row level security;  -- sem policy: ninguém lê direto
alter table respostas enable row level security;  -- sem policy: ninguém lê direto
alter table eventos   enable row level security;  -- sem policy: ninguém lê direto
alter table salas     enable row level security;
alter table jogadores enable row level security;

drop policy if exists "ler salas" on salas;
create policy "ler salas" on salas for select to authenticated using (true);

drop policy if exists "ler jogadores" on jogadores;
create policy "ler jogadores" on jogadores for select to authenticated using (true);
-- Nenhuma policy de insert/update/delete: toda escrita passa pelas funções.

-- Projetos novos do Supabase não liberam as tabelas para a API sozinhos.
-- Os jogadores só leem salas e jogadores (o Realtime também precisa disso).
revoke all on salas, jogadores, perguntas, respostas, eventos from anon, authenticated;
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
begin
  -- Checagem rápida sem trava (esta função é chamada com frequência)
  if not exists (select 1 from salas x
                 where x.id = p_sala and x.estado = 'pergunta'
                   and x.resolvida < x.indice and now() >= x.pergunta_fim) then
    return;
  end if;

  select * into s from salas where id = p_sala for update;
  if s.estado <> 'pergunta' or s.resolvida >= s.indice or now() < s.pergunta_fim then
    return;  -- outro jogador resolveu enquanto esperávamos a trava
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

        when 'roubo' then
          -- rouba 100 do alvo escolhido (se ele ainda tiver pontos);
          -- sem escolha, do adversário com mais pontos
          v_alvo := null;
          select j.user_id, j.nome into v_alvo, v_alvo_nome
          from jogadores j
          where j.sala_id = p_sala and j.user_id <> r.user_id and j.pontos > 0
          order by (j.user_id = r.alvo) desc, j.pontos desc, random() limit 1;
          if v_alvo is not null then
            v_qtd := -aplicar_pontos(p_sala, s.indice, v_alvo, -100, null);
            perform aplicar_pontos(p_sala, s.indice, r.user_id, v_qtd + v_bonus,
              format('🦝 %s roubou %s pontos de %s', r.nome, v_qtd, v_alvo_nome));
          else
            perform aplicar_pontos(p_sala, s.indice, r.user_id, 100 + v_bonus, null);
          end if;

        when 'vidas' then
          perform aplicar_pontos(p_sala, s.indice, r.user_id, 100 + v_bonus, null);
          -- tira uma vida do alvo escolhido (se ele ainda estiver vivo);
          -- sem escolha, do adversário vivo com mais pontos
          v_alvo := null;
          select j.user_id, j.nome, j.vidas into v_alvo, v_alvo_nome, v_alvo_vidas
          from jogadores j
          where j.sala_id = p_sala and j.user_id <> r.user_id and j.vidas > 0
          order by (j.user_id = r.alvo) desc, j.pontos desc, random() limit 1;
          if v_alvo is not null then
            update jogadores j set vidas = j.vidas - 1
             where j.sala_id = p_sala and j.user_id = v_alvo;
            if v_alvo_vidas - 1 <= 0 then
              perform aplicar_pontos(p_sala, s.indice, v_alvo, -100,
                format('💀 %s tirou a última vida de %s, que foi eliminado e perdeu 100!', r.nome, v_alvo_nome));
            else
              perform aplicar_pontos(p_sala, s.indice, v_alvo, 0,
                format('💔 %s tirou uma vida de %s', r.nome, v_alvo_nome));
            end if;
          end if;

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
      where j.sala_id = p_sala
        and not exists (select 1 from respostas a
                        where a.sala_id = p_sala and a.indice = s.indice and a.user_id = j.user_id)
    loop
      perform aplicar_pontos(p_sala, s.indice, r.user_id, -100,
        format('💣 %s não respondeu e perdeu 100', r.nome));
    end loop;
  end if;

  -- Sobrevivência: no fim da rodada, quem ainda tem vida ganha 100
  if v_modo = 'vidas'
     and (s.indice + 1) % s.por_rodada = 0 then
    for r in select j.user_id, j.nome from jogadores j where j.sala_id = p_sala and j.vidas > 0 loop
      perform aplicar_pontos(p_sala, s.indice, r.user_id, 100,
        format('🛡️ %s sobreviveu à rodada: +100', r.nome));
    end loop;
  end if;

  update salas set resolvida = s.indice where id = p_sala;
end $$;

-- Mostra a tela de abertura da rodada: sorteia quem escolhe o tema e
-- separa até 3 temas (todo mundo volta a ter 3 vidas).
create or replace function abrir_rodada(p_sala uuid, p_rodada int)
returns void language plpgsql security definer set search_path = public as $$
declare s salas; v_tipo text; v_opcoes text[]; v_escolhe uuid; v_escolheram uuid[];
begin
  select * into s from salas where id = p_sala;

  -- sorteia quem escolhe o tema, em rodízio (ninguém repete até todos escolherem)
  v_escolheram := s.escolheram;
  select j.user_id into v_escolhe from jogadores j
   where j.sala_id = p_sala and j.user_id <> all (v_escolheram)
   order by random() limit 1;
  if v_escolhe is null then
    v_escolheram := '{}';
    select j.user_id into v_escolhe from jogadores j
     where j.sala_id = p_sala order by random() limit 1;
  end if;
  v_tipo := case when s.modos[p_rodada + 1] = 'simnao' then 'simnao' else 'multipla' end;

  -- temas com perguntas suficientes ainda não usadas; os que já saíram ficam por último
  v_opcoes := array(
    select x.categoria from (
      select p.categoria from perguntas p
      where p.tipo = v_tipo and p.id <> all (s.perguntas_ids)
      group by p.categoria having count(*) >= s.por_rodada
    ) x
    order by (x.categoria = any (s.categorias)), random()
    limit 3);
  if coalesce(array_length(v_opcoes, 1), 0) = 0 then
    v_opcoes := array['Variados'];
  end if;

  update salas
     set estado = 'rodada', rodada = p_rodada, temas_opcoes = v_opcoes,
         escolhe_tema = v_escolhe, escolheram = v_escolheram || v_escolhe,
         pergunta_inicio = now(), pergunta_fim = now()
   where id = p_sala;
  update jogadores set vidas = 3 where sala_id = p_sala;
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
declare s salas; v_tempo int; v_leitura int;
begin
  select * into s from salas where id = p_sala;
  select tempo_da_pergunta(coalesce(s.modos[s.rodada + 1], 'classica'), p.tempo_segundos),
         tempo_leitura(p.texto)
    into v_tempo, v_leitura
  from perguntas p where p.id = s.perguntas_ids[p_indice + 1];
  v_tempo := coalesce(v_tempo, 15);
  v_leitura := coalesce(v_leitura, 3);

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
         pergunta_fim = now() + make_interval(secs => v_leitura + v_tempo)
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

-- Cria a sala: a meta define as rodadas; cada rodada ganha um modo.
create or replace function criar_sala(p_meta int, p_nome text, p_avatar text default null)
returns text
language plpgsql security definer set search_path = public as $$
declare
  v_por      int := 5;   -- perguntas por rodada
  v_rodadas  int;
  v_especiais text[];
  v_modos    text[] := array['classica'];
  v_codigo   text;
  v_id       uuid;
  i          int;
begin
  if auth.uid() is null then raise exception 'Faça login primeiro'; end if;
  p_nome := validar_nome(p_nome);

  v_rodadas := case p_meta when 1000 then 3 when 2000 then 5 when 3000 then 7 end;
  if v_rodadas is null then raise exception 'Meta inválida: escolha 1000, 2000 ou 3000 pontos'; end if;

  -- 1ª rodada clássica, última em dobro, as do meio com modos especiais sorteados
  v_especiais := array(select m from unnest(array['roubo', 'vidas', 'simnao', 'relampago', 'tudo_ou_nada']) m
                       order by random());
  for i in 2 .. v_rodadas - 1 loop
    v_modos := v_modos || v_especiais[((i - 2) % 5) + 1];
  end loop;
  v_modos := v_modos || 'dobro'::text;

  -- Os temas são votados no início de cada rodada; aqui só confere se há perguntas.
  if (select count(*) from perguntas p where p.tipo = 'simnao')
       < v_por * (select count(*) from unnest(v_modos) m where m = 'simnao')
     or (select count(*) from perguntas p where p.tipo = 'multipla')
       < v_por * (select count(*) from unnest(v_modos) m where m <> 'simnao') then
    raise exception 'Não há perguntas suficientes para essa meta. Cadastre mais ou escolha uma meta menor.';
  end if;

  loop
    v_codigo := gerar_codigo();
    exit when not exists (select 1 from salas s where s.codigo = v_codigo);
  end loop;

  insert into salas (codigo, host_id, categoria, perguntas_ids, meta_pontos, por_rodada, modos, categorias)
  values (v_codigo, auth.uid(), '', '{}', p_meta, v_por, v_modos, '{}')
  returning id into v_id;

  insert into jogadores (sala_id, user_id, nome, avatar) values (v_id, auth.uid(), p_nome, validar_avatar(p_avatar));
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
  return s.codigo;
end $$;

-- Avança o jogo: lobby → abertura da rodada → perguntas → próxima rodada → ... → fim.
-- Só o host pode; se ele sumir, qualquer jogador destrava 15 s depois.
create or replace function proxima_pergunta(p_sala uuid)
returns void
language plpgsql security definer set search_path = public as $$
declare s salas;
begin
  select * into s from salas where id = p_sala for update;
  if not found then raise exception 'Sala não encontrada'; end if;
  if not eh_jogador(p_sala) then raise exception 'Você não está nesta sala'; end if;
  if s.estado = 'fim' then return; end if;

  if s.estado = 'pergunta' and now() < s.pergunta_fim then
    raise exception 'Aguarde o tempo da pergunta acabar';
  end if;

  if s.host_id <> auth.uid()
     and (s.estado = 'lobby' or now() < s.pergunta_fim + interval '15 seconds') then
    raise exception 'Só o host pode avançar agora';
  end if;

  if s.estado = 'lobby' then
    perform abrir_rodada(p_sala, 0);
  elsif s.estado = 'rodada' then
    -- quem foi sorteado tem 15 s para escolher; depois disso o tema é sorteado
    if now() < s.pergunta_fim + interval '15 seconds' then
      raise exception 'Espere o tema ser escolhido';
    end if;
    perform escolher_tema(p_sala, null);
    perform iniciar_pergunta(p_sala, s.indice + 1);
  else -- pergunta
    perform resolver_pergunta(p_sala);
    if s.indice + 1 >= array_length(s.modos, 1) * s.por_rodada
       or exists (select 1 from jogadores j where j.sala_id = p_sala and j.pontos >= s.meta_pontos) then
      update salas set estado = 'fim' where id = p_sala;
    elsif (s.indice + 1) % s.por_rodada = 0 then
      perform abrir_rodada(p_sala, s.rodada + 1);
    else
      perform iniciar_pergunta(p_sala, s.indice + 1);
    end if;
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
               eventos text[], fim_de_jogo boolean)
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
         (s.resolvida >= s.indice
          and (s.indice + 1 >= array_length(s.modos, 1) * s.por_rodada
               or exists (select 1 from jogadores j where j.sala_id = s.id and j.pontos >= s.meta_pontos)))
  from salas s
  join perguntas p on p.id = s.perguntas_ids[s.indice + 1]
  left join respostas a on a.sala_id = s.id and a.indice = s.indice and a.user_id = auth.uid()
  where s.id = p_sala and s.estado = 'pergunta' and eh_jogador(s.id);
end $$;

-- Responde a pergunta atual (os pontos são calculados quando ela termina).
-- p_alvo: no roubo e na sobrevivência, de quem roubar / tirar a vida se acertar.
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
  if s.resolvida >= s.indice or now() > s.pergunta_fim + interval '1 second' then
    raise exception 'Tempo esgotado';
  end if;
  if now() < s.pergunta_inicio then
    raise exception 'Espere as opções aparecerem';
  end if;

  v_modo := coalesce(s.modos[s.rodada + 1], 'classica');
  if v_modo = 'vidas' and exists (select 1 from jogadores j
                                  where j.sala_id = p_sala and j.user_id = auth.uid() and j.vidas <= 0) then
    raise exception 'Você foi eliminado nesta rodada';
  end if;

  select * into p from perguntas where id = s.perguntas_ids[s.indice + 1];
  if p_opcao < 0 or p_opcao >= array_length(p.opcoes, 1) then raise exception 'Opção inválida'; end if;
  p_opcao := s.ordem[p_opcao + 1];   -- a tela mostra as opções embaralhadas

  if exists (select 1 from respostas r
             where r.sala_id = p_sala and r.user_id = auth.uid() and r.indice = s.indice) then
    raise exception 'Você já respondeu';
  end if;

  if p_alvo is not null and (p_alvo = auth.uid() or not exists (
       select 1 from jogadores j where j.sala_id = p_sala and j.user_id = p_alvo)) then
    raise exception 'Escolha um adversário desta sala';
  end if;

  insert into respostas (sala_id, user_id, indice, opcao, alvo)
  values (p_sala, auth.uid(), s.indice, p_opcao, case when v_modo in ('roubo', 'vidas') then p_alvo end);
  update jogadores set ultima_resposta = s.indice where sala_id = p_sala and user_id = auth.uid();

  -- Relâmpago: a primeira resposta certa encerra a pergunta na hora.
  if v_modo = 'relampago' and p_opcao = p.resposta_correta then
    update salas set pergunta_fim = least(pergunta_fim, now()) where id = p_sala;
    perform resolver_pergunta(p_sala);
    return;
  end if;

  -- Todos que podiam responder já responderam? Encerra e calcula agora.
  select count(*) into v_aptos from jogadores j
   where j.sala_id = p_sala and (v_modo <> 'vidas' or j.vidas > 0);
  select count(*) into v_respostas from respostas r
   where r.sala_id = p_sala and r.indice = s.indice;
  if v_respostas >= v_aptos then
    update salas set pergunta_fim = least(pergunta_fim, now()) where id = p_sala;
    perform resolver_pergunta(p_sala);
  end if;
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
returns table (user_id uuid, nome text, pontos int, respondeu boolean, vidas int, eliminado boolean, avatar text)
language plpgsql security definer set search_path = public as $$
#variable_conflict use_column
begin
  perform resolver_pergunta(p_sala);

  return query
  select j.user_id,
         j.nome,
         j.pontos,
         (s.estado = 'pergunta' and j.ultima_resposta = s.indice),
         j.vidas,
         (s.estado in ('rodada', 'pergunta') and coalesce(s.modos[s.rodada + 1], '') = 'vidas' and j.vidas <= 0),
         j.avatar
  from jogadores j
  join salas s on s.id = j.sala_id
  where j.sala_id = p_sala and eh_jogador(p_sala)
  order by j.pontos desc, j.entrou_em;
end $$;

-- ---------------------------------------------------------------------
-- Permissões das funções
-- ---------------------------------------------------------------------
revoke execute on function gerar_codigo(), eh_jogador(uuid), validar_nome(text),
  tempo_da_pergunta(text, int), aplicar_pontos(uuid, int, uuid, int, text),
  resolver_pergunta(uuid), abrir_rodada(uuid, int), iniciar_pergunta(uuid, int),
  tempo_leitura(text), escolher_tema(uuid, text), validar_avatar(text)
  from public, anon, authenticated;

revoke execute on function listar_categorias(), criar_sala(int, text, text), entrar_sala(text, text, text),
  proxima_pergunta(uuid), pergunta_atual(uuid), responder(uuid, int, uuid), placar(uuid),
  definir_tema(uuid, text)
  from public, anon;

grant execute on function listar_categorias(), criar_sala(int, text, text), entrar_sala(text, text, text),
  proxima_pergunta(uuid), pergunta_atual(uuid), responder(uuid, int, uuid), placar(uuid),
  definir_tema(uuid, text)
  to authenticated;

-- ---------------------------------------------------------------------
-- Opcional: apagar salas com mais de 1 dia (ative a extensão pg_cron em
-- Database → Extensions e descomente as linhas abaixo).
-- ---------------------------------------------------------------------
-- select cron.schedule('limpar-salas', '0 4 * * *',
--   $$ delete from salas where criada_em < now() - interval '1 day' $$);
