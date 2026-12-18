-- =====================================================================
-- QuizShow: perguntas de exemplo (rode depois do schema.sql)
-- resposta_correta é o índice da opção certa, começando em 0.
-- Para adicionar mais, use o Table Editor do Supabase ou importe um CSV.
-- =====================================================================

insert into perguntas (categoria, texto, opcoes, resposta_correta) values
-- Conhecimentos Gerais
('Conhecimentos Gerais', 'Quantos minutos tem uma hora e meia?', array['60', '80', '90', '120'], 2),
('Conhecimentos Gerais', 'Quantos lados tem um hexágono?', array['5', '6', '7', '8'], 1),
('Conhecimentos Gerais', 'Em que ano o Brasil declarou sua independência?', array['1500', '1808', '1822', '1889'], 2),
('Conhecimentos Gerais', 'Qual cor surge ao misturar azul com amarelo?', array['Roxo', 'Verde', 'Laranja', 'Marrom'], 1),
('Conhecimentos Gerais', 'Quantos dias tem um ano bissexto?', array['364', '365', '366', '367'], 2),
('Conhecimentos Gerais', 'Quanto é 7 × 8?', array['54', '56', '58', '64'], 1),
('Conhecimentos Gerais', 'Quem pintou a Mona Lisa?', array['Michelangelo', 'Van Gogh', 'Leonardo da Vinci', 'Picasso'], 2),
('Conhecimentos Gerais', 'Qual é o idioma oficial do México?', array['Português', 'Espanhol', 'Inglês', 'Francês'], 1),
('Conhecimentos Gerais', 'Quantos jogadores de cada time ficam em campo numa partida de futebol?', array['9', '10', '11', '12'], 2),
('Conhecimentos Gerais', 'Qual é o maior animal do mundo?', array['Elefante-africano', 'Baleia-azul', 'Girafa', 'Tubarão-baleia'], 1),

-- Ciência
('Ciência', 'Qual é o símbolo químico do ouro?', array['Ag', 'Au', 'Fe', 'Pb'], 1),
('Ciência', 'Qual planeta fica mais perto do Sol?', array['Vênus', 'Terra', 'Mercúrio', 'Marte'], 2),
('Ciência', 'Quantos ossos tem o corpo humano adulto?', array['186', '206', '226', '256'], 1),
('Ciência', 'Que gás as plantas absorvem do ar na fotossíntese?', array['Oxigênio', 'Nitrogênio', 'Gás carbônico', 'Hélio'], 2),
('Ciência', 'Qual é, aproximadamente, a velocidade da luz no vácuo?', array['3 mil km/s', '30 mil km/s', '300 mil km/s', '3 milhões de km/s'], 2),
('Ciência', 'Ao nível do mar, a água ferve a quantos graus Celsius?', array['90 °C', '100 °C', '110 °C', '120 °C'], 1),
('Ciência', 'Qual é o maior planeta do Sistema Solar?', array['Saturno', 'Júpiter', 'Netuno', 'Terra'], 1),
('Ciência', 'Qual órgão bombeia o sangue pelo corpo?', array['Pulmão', 'Fígado', 'Coração', 'Rim'], 2),
('Ciência', 'A molécula de água (H₂O) é formada por quais elementos?', array['Hidrogênio e oxigênio', 'Hélio e oxigênio', 'Hidrogênio e ozônio', 'Hélio e ósmio'], 0),
('Ciência', 'Quantas patas tem um inseto?', array['4', '6', '8', '10'], 1),

-- Geografia
('Geografia', 'Qual é a capital da Austrália?', array['Sydney', 'Melbourne', 'Canberra', 'Perth'], 2),
('Geografia', 'Qual é o maior oceano do planeta?', array['Atlântico', 'Índico', 'Pacífico', 'Ártico'], 2),
('Geografia', 'Em qual continente fica o Egito?', array['Ásia', 'África', 'Europa', 'Oceania'], 1),
('Geografia', 'Quantos estados tem o Brasil, sem contar o Distrito Federal?', array['24', '25', '26', '27'], 2),
('Geografia', 'Qual é a capital do Canadá?', array['Toronto', 'Ottawa', 'Vancouver', 'Montreal'], 1),
('Geografia', 'Qual é o maior país do mundo em área?', array['Canadá', 'China', 'Estados Unidos', 'Rússia'], 3),
('Geografia', 'Em qual cordilheira fica o Monte Everest?', array['Andes', 'Alpes', 'Himalaia', 'Montanhas Rochosas'], 2),
('Geografia', 'Qual país tem o formato de uma bota no mapa?', array['Grécia', 'Portugal', 'Itália', 'Chile'], 2),
('Geografia', 'Em qual continente fica o deserto do Saara?', array['Ásia', 'América do Sul', 'África', 'Oceania'], 2),
('Geografia', 'Qual é a capital de Minas Gerais?', array['Uberlândia', 'Belo Horizonte', 'Juiz de Fora', 'Ouro Preto'], 1);
