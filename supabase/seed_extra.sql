-- =====================================================================
-- QuizShow: mais perguntas (rode UMA vez, depois do schema.sql e do seed.sql)
-- Adiciona os temas História e Animais e as perguntas de Sim ou Não,
-- necessárias para as metas de 2000 e 3000 pontos.
-- resposta_correta é o índice da opção certa, começando em 0.
-- =====================================================================

insert into perguntas (categoria, tipo, texto, opcoes, resposta_correta) values
-- História
('História', 'multipla', 'Quem foi o primeiro presidente do Brasil?', array['Getúlio Vargas', 'Deodoro da Fonseca', 'Dom Pedro II', 'Juscelino Kubitschek'], 1),
('História', 'multipla', 'Em que ano o ser humano pisou na Lua pela primeira vez?', array['1959', '1965', '1969', '1975'], 2),
('História', 'multipla', 'Qual civilização construiu as pirâmides de Gizé?', array['Romanos', 'Egípcios', 'Gregos', 'Maias'], 1),
('História', 'multipla', 'Em que ano a Lei Áurea aboliu a escravidão no Brasil?', array['1822', '1850', '1888', '1891'], 2),
('História', 'multipla', 'Qual cidade foi capital do Brasil antes de Brasília?', array['Salvador', 'São Paulo', 'Rio de Janeiro', 'Belo Horizonte'], 2),
('História', 'multipla', 'Em que ano começou a Segunda Guerra Mundial?', array['1914', '1929', '1939', '1945'], 2),
('História', 'multipla', 'Quem chegou à América em 1492?', array['Pedro Álvares Cabral', 'Cristóvão Colombo', 'Vasco da Gama', 'Fernão de Magalhães'], 1),
('História', 'multipla', 'Qual construção foi erguida para proteger a China de invasões?', array['Muralha de Adriano', 'Grande Muralha', 'Muro de Berlim', 'Coliseu'], 1),
('História', 'multipla', 'Em que ano caiu o Muro de Berlim?', array['1979', '1985', '1989', '1991'], 2),
('História', 'multipla', 'Em que ano Brasília foi inaugurada?', array['1945', '1960', '1964', '1970'], 1),

-- Animais
('Animais', 'multipla', 'Qual é o animal terrestre mais rápido?', array['Leão', 'Guepardo', 'Cavalo', 'Antílope'], 1),
('Animais', 'multipla', 'Quantas patas tem uma aranha?', array['6', '8', '10', '12'], 1),
('Animais', 'multipla', 'Qual destes animais é um mamífero?', array['Tubarão', 'Golfinho', 'Pinguim', 'Polvo'], 1),
('Animais', 'multipla', 'Do que o panda-gigante se alimenta principalmente?', array['Peixe', 'Bambu', 'Frutas', 'Insetos'], 1),
('Animais', 'multipla', 'Qual é a maior ave do mundo?', array['Águia', 'Albatroz', 'Avestruz', 'Condor'], 2),
('Animais', 'multipla', 'Como se chama o filhote do cavalo?', array['Bezerro', 'Potro', 'Cabrito', 'Leitão'], 1),
('Animais', 'multipla', 'Quantos corações tem um polvo?', array['1', '2', '3', '4'], 2),
('Animais', 'multipla', 'Qual animal é chamado de "rei da selva"?', array['Tigre', 'Leão', 'Elefante', 'Gorila'], 1),
('Animais', 'multipla', 'Qual destes animais é um anfíbio?', array['Sapo', 'Lagarto', 'Cobra', 'Tartaruga'], 0),
('Animais', 'multipla', 'Como a baleia respira?', array['Por brânquias', 'Por pulmões', 'Pela pele', 'Pelas escamas'], 1),

-- Sim ou Não (opção 0 = Sim, 1 = Não)
('Conhecimentos Gerais', 'simnao', 'O Sol é uma estrela?', array['Sim', 'Não'], 0),
('Conhecimentos Gerais', 'simnao', 'Um ano tem 13 meses?', array['Sim', 'Não'], 1),
('Conhecimentos Gerais', 'simnao', 'Um triângulo tem três lados?', array['Sim', 'Não'], 0),
('Conhecimentos Gerais', 'simnao', 'O número 7 é par?', array['Sim', 'Não'], 1),
('Conhecimentos Gerais', 'simnao', 'A semana tem 7 dias?', array['Sim', 'Não'], 0),
('Conhecimentos Gerais', 'simnao', 'O Brasil fica na Europa?', array['Sim', 'Não'], 1),

('Ciência', 'simnao', 'Ao nível do mar, a água congela a 0 °C?', array['Sim', 'Não'], 0),
('Ciência', 'simnao', 'A Lua tem luz própria?', array['Sim', 'Não'], 1),
('Ciência', 'simnao', 'O ser humano tem dois pulmões?', array['Sim', 'Não'], 0),
('Ciência', 'simnao', 'O som se propaga no vácuo?', array['Sim', 'Não'], 1),
('Ciência', 'simnao', 'Marte é conhecido como o planeta vermelho?', array['Sim', 'Não'], 0),
('Ciência', 'simnao', 'As plantas produzem oxigênio?', array['Sim', 'Não'], 0),

('Geografia', 'simnao', 'O Rio Amazonas fica na América do Sul?', array['Sim', 'Não'], 0),
('Geografia', 'simnao', 'Portugal faz fronteira com a Espanha?', array['Sim', 'Não'], 0),
('Geografia', 'simnao', 'A capital do Japão é Pequim?', array['Sim', 'Não'], 1),
('Geografia', 'simnao', 'O Brasil é o maior país da América do Sul?', array['Sim', 'Não'], 0),
('Geografia', 'simnao', 'A Groenlândia é um continente?', array['Sim', 'Não'], 1),
('Geografia', 'simnao', 'A Austrália fica no Hemisfério Norte?', array['Sim', 'Não'], 1),

('História', 'simnao', 'Dom Pedro I proclamou a independência do Brasil?', array['Sim', 'Não'], 0),
('História', 'simnao', 'Os romanos construíram as pirâmides do Egito?', array['Sim', 'Não'], 1),
('História', 'simnao', 'A Primeira Guerra Mundial começou em 1914?', array['Sim', 'Não'], 0),
('História', 'simnao', 'Cabral chegou ao Brasil em 1600?', array['Sim', 'Não'], 1),
('História', 'simnao', 'Napoleão Bonaparte foi imperador da França?', array['Sim', 'Não'], 0),
('História', 'simnao', 'O Titanic afundou na sua primeira viagem?', array['Sim', 'Não'], 0),

('Animais', 'simnao', 'A baleia é um peixe?', array['Sim', 'Não'], 1),
('Animais', 'simnao', 'O morcego é um mamífero?', array['Sim', 'Não'], 0),
('Animais', 'simnao', 'A galinha é uma ave?', array['Sim', 'Não'], 0),
('Animais', 'simnao', 'As cobras têm patas?', array['Sim', 'Não'], 1),
('Animais', 'simnao', 'O camelo guarda água na corcova?', array['Sim', 'Não'], 1),
('Animais', 'simnao', 'O pinguim consegue voar?', array['Sim', 'Não'], 1);
