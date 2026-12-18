-- =====================================================================
-- QuizShow: mais 100 perguntas (rode depois do schema.sql; pode rodar de novo sem duplicar)
--
-- Temas novos (12 de múltipla escolha + 5 de Sim ou Não cada):
--   Espaço, Arte e Literatura, Games, Matemática, Invenções e Descobertas
-- Reforço dos temas que já existiam:
--   +1 Sim ou Não para Esportes, Música, Cinema e TV, Tecnologia, Culinária, Brasil,
--   Corpo Humano e Mitologia e Folclore (agora com 5, o mínimo para aparecer na
--   rodada "Sim ou Não") e +7 de múltipla escolha em Geografia, Conhecimentos
--   Gerais e Ciência.
--
-- resposta_correta é o índice da opção certa, começando em 0.
-- =====================================================================

insert into perguntas (categoria, tipo, texto, opcoes, resposta_correta)
select v.categoria, v.tipo, v.texto, v.opcoes, v.resposta_correta
from (values
-- Espaço
('Espaço', 'multipla', 'Qual planeta é famoso pelos seus grandes anéis?', array['Júpiter', 'Saturno', 'Marte', 'Vênus'], 1),
('Espaço', 'multipla', 'Qual é a estrela mais próxima da Terra?', array['Sirius', 'Sol', 'Próxima Centauri', 'Estrela Polar'], 1),
('Espaço', 'multipla', 'Quantos planetas tem o Sistema Solar?', array['7', '8', '9', '10'], 1),
('Espaço', 'multipla', 'Quem foi o primeiro ser humano a ir ao espaço?', array['Neil Armstrong', 'Iuri Gagarin', 'Buzz Aldrin', 'Valentina Tereshkova'], 1),
('Espaço', 'multipla', 'Como se chama a galáxia onde fica o Sistema Solar?', array['Andrômeda', 'Via Láctea', 'Sombreiro', 'Triângulo'], 1),
('Espaço', 'multipla', 'Qual é o planeta mais quente do Sistema Solar?', array['Mercúrio', 'Vênus', 'Marte', 'Júpiter'], 1),
('Espaço', 'multipla', 'Quanto tempo, aproximadamente, a Terra leva para dar uma volta em torno do Sol?', array['1 dia', '1 mês', '1 ano', '10 anos'], 2),
('Espaço', 'multipla', 'Qual astronauta brasileiro foi ao espaço em 2006?', array['Marcos Pontes', 'César Lattes', 'Santos Dumont', 'Oswaldo Cruz'], 0),
('Espaço', 'multipla', 'Como se chama o satélite natural da Terra?', array['Lua', 'Titã', 'Europa', 'Fobos'], 0),
('Espaço', 'multipla', 'O ano-luz é uma unidade de medida de quê?', array['Tempo', 'Distância', 'Velocidade', 'Brilho'], 1),
('Espaço', 'multipla', 'Em qual planeta fica o Monte Olimpo, um dos maiores vulcões do Sistema Solar?', array['Terra', 'Vênus', 'Marte', 'Mercúrio'], 2),
('Espaço', 'multipla', 'Qual agência espacial levou astronautas à Lua no programa Apollo?', array['NASA', 'ESA', 'Roscosmos', 'JAXA'], 0),
('Espaço', 'simnao', 'Plutão é considerado um planeta-anão?', array['Sim', 'Não'], 0),
('Espaço', 'simnao', 'O Sol gira em torno da Terra?', array['Sim', 'Não'], 1),
('Espaço', 'simnao', 'Existe gravidade na Lua?', array['Sim', 'Não'], 0),
('Espaço', 'simnao', 'Marte tem duas luas?', array['Sim', 'Não'], 0),
('Espaço', 'simnao', 'Um dia em Vênus é mais curto que um dia na Terra?', array['Sim', 'Não'], 1),

-- Arte e Literatura
('Arte e Literatura', 'multipla', 'Quem escreveu "Dom Casmurro"?', array['José de Alencar', 'Machado de Assis', 'Jorge Amado', 'Graciliano Ramos'], 1),
('Arte e Literatura', 'multipla', 'Quem pintou "A Noite Estrelada"?', array['Pablo Picasso', 'Vincent van Gogh', 'Claude Monet', 'Salvador Dalí'], 1),
('Arte e Literatura', 'multipla', 'Quem escreveu "Romeu e Julieta"?', array['Charles Dickens', 'William Shakespeare', 'Miguel de Cervantes', 'Victor Hugo'], 1),
('Arte e Literatura', 'multipla', 'Qual pintora brasileira fez o quadro "Abaporu"?', array['Anita Malfatti', 'Tarsila do Amaral', 'Lygia Clark', 'Djanira'], 1),
('Arte e Literatura', 'multipla', 'Quem escreveu "O Pequeno Príncipe"?', array['Antoine de Saint-Exupéry', 'Júlio Verne', 'Hans Christian Andersen', 'Lewis Carroll'], 0),
('Arte e Literatura', 'multipla', 'Qual escritor criou o personagem Dom Quixote?', array['Miguel de Cervantes', 'Dante Alighieri', 'Luís de Camões', 'Goethe'], 0),
('Arte e Literatura', 'multipla', 'Qual artista esculpiu o "Davi" e pintou o teto da Capela Sistina?', array['Leonardo da Vinci', 'Michelangelo', 'Rafael', 'Donatello'], 1),
('Arte e Literatura', 'multipla', 'Qual poeta português escreveu "Os Lusíadas"?', array['Fernando Pessoa', 'Luís de Camões', 'Eça de Queirós', 'José Saramago'], 1),
('Arte e Literatura', 'multipla', 'Em qual museu fica exposta a Mona Lisa?', array['Museu do Prado', 'Louvre', 'Museu Britânico', 'MASP'], 1),
('Arte e Literatura', 'multipla', 'Quem escreveu a série de livros "Harry Potter"?', array['J. K. Rowling', 'J. R. R. Tolkien', 'C. S. Lewis', 'Stephen King'], 0),
('Arte e Literatura', 'multipla', 'Qual escritor baiano escreveu "Capitães da Areia"?', array['Jorge Amado', 'Erico Verissimo', 'Rachel de Queiroz', 'Monteiro Lobato'], 0),
('Arte e Literatura', 'multipla', 'Quais são as três cores primárias tradicionais da pintura?', array['Vermelho, amarelo e azul', 'Verde, laranja e roxo', 'Preto, branco e cinza', 'Rosa, verde e azul'], 0),
('Arte e Literatura', 'simnao', 'Pablo Picasso foi um dos criadores do cubismo?', array['Sim', 'Não'], 0),
('Arte e Literatura', 'simnao', '"Grande Sertão: Veredas" foi escrito por Guimarães Rosa?', array['Sim', 'Não'], 0),
('Arte e Literatura', 'simnao', 'Leonardo da Vinci pintou "O Grito"?', array['Sim', 'Não'], 1),
('Arte e Literatura', 'simnao', 'Carlos Drummond de Andrade ficou famoso como pintor?', array['Sim', 'Não'], 1),
('Arte e Literatura', 'simnao', 'A escultura "O Pensador" é de Auguste Rodin?', array['Sim', 'Não'], 0),

-- Games
('Games', 'multipla', 'Qual é o nome do encanador de boné vermelho, mascote da Nintendo?', array['Luigi', 'Mario', 'Wario', 'Toad'], 1),
('Games', 'multipla', 'Em qual jogo os jogadores constroem com blocos e fogem dos Creepers?', array['Roblox', 'Minecraft', 'Terraria', 'Fortnite'], 1),
('Games', 'multipla', 'Qual empresa criou o console PlayStation?', array['Nintendo', 'Sony', 'Microsoft', 'Sega'], 1),
('Games', 'multipla', 'Qual empresa criou o console Xbox?', array['Sony', 'Microsoft', 'Nintendo', 'Atari'], 1),
('Games', 'multipla', 'Qual é o nome do ouriço azul supervelocista da Sega?', array['Sonic', 'Knuckles', 'Tails', 'Shadow'], 0),
('Games', 'multipla', 'No Tetris, o que o jogador precisa encaixar?', array['Cartas', 'Peças formadas por quadrados', 'Bolas coloridas', 'Palavras'], 1),
('Games', 'multipla', 'Qual é o nome do herói da série "The Legend of Zelda"?', array['Zelda', 'Link', 'Ganon', 'Epona'], 1),
('Games', 'multipla', 'Qual console portátil e de mesa a Nintendo lançou em 2017?', array['Wii U', 'Switch', 'Game Boy', 'DS'], 1),
('Games', 'multipla', 'Em qual jogo os jogadores saltam de um ônibus voador no começo da partida?', array['PUBG', 'Fortnite', 'Free Fire', 'Apex Legends'], 1),
('Games', 'multipla', 'Qual é o Pokémon elétrico e amarelo mais famoso?', array['Pikachu', 'Charmander', 'Bulbasaur', 'Squirtle'], 0),
('Games', 'multipla', 'Qual destes é uma série de jogos de corrida?', array['Gran Turismo', 'Street Fighter', 'Halo', 'The Sims'], 0),
('Games', 'multipla', 'Em "Pac-Man", quem persegue o personagem pelo labirinto?', array['Zumbis', 'Fantasmas', 'Robôs', 'Dragões'], 1),
('Games', 'simnao', 'O Atari é mais antigo que o PlayStation?', array['Sim', 'Não'], 0),
('Games', 'simnao', 'O Minecraft foi criado pela Nintendo?', array['Sim', 'Não'], 1),
('Games', 'simnao', 'O Free Fire é um jogo feito para celular?', array['Sim', 'Não'], 0),
('Games', 'simnao', 'Luigi é irmão de Mario?', array['Sim', 'Não'], 0),
('Games', 'simnao', 'O Game Boy era um console de mesa ligado na TV?', array['Sim', 'Não'], 1),

-- Matemática
('Matemática', 'multipla', 'Quanto é 15% de 200?', array['15', '20', '30', '35'], 2),
('Matemática', 'multipla', 'Qual é a raiz quadrada de 144?', array['11', '12', '13', '14'], 1),
('Matemática', 'multipla', 'Quantos graus tem a soma dos ângulos internos de um triângulo?', array['90', '180', '270', '360'], 1),
('Matemática', 'multipla', 'Qual é o próximo número primo depois do 7?', array['8', '9', '11', '13'], 2),
('Matemática', 'multipla', 'Quanto é 2 elevado a 10?', array['512', '1000', '1024', '2048'], 2),
('Matemática', 'multipla', 'Quantos lados tem um octógono?', array['6', '7', '8', '10'], 2),
('Matemática', 'multipla', 'Qual é o valor aproximado de pi (π)?', array['2,71', '3,14', '1,61', '4,13'], 1),
('Matemática', 'multipla', 'Quanto é 9 × 9?', array['72', '81', '90', '99'], 1),
('Matemática', 'multipla', 'Em números romanos, qual número é representado por "X"?', array['5', '10', '50', '100'], 1),
('Matemática', 'multipla', 'Quantos centímetros tem um metro?', array['10', '100', '1.000', '10.000'], 1),
('Matemática', 'multipla', 'Um carro a 60 km/h percorre quantos quilômetros em 2 horas e meia?', array['120', '140', '150', '180'], 2),
('Matemática', 'multipla', 'Quanto é a metade de um quarto?', array['Um meio', 'Um terço', 'Um oitavo', 'Um sexto'], 2),
('Matemática', 'simnao', 'O zero é um número par?', array['Sim', 'Não'], 0),
('Matemática', 'simnao', 'O número 1 é primo?', array['Sim', 'Não'], 1),
('Matemática', 'simnao', 'Todo quadrado tem quatro ângulos retos?', array['Sim', 'Não'], 0),
('Matemática', 'simnao', '0,5 é o mesmo que 1/2?', array['Sim', 'Não'], 0),
('Matemática', 'simnao', '100 é divisível por 3?', array['Sim', 'Não'], 1),

-- Invenções e Descobertas
('Invenções e Descobertas', 'multipla', 'Qual brasileiro inventou o 14-Bis?', array['Santos Dumont', 'Bartolomeu de Gusmão', 'Marcos Pontes', 'Oswaldo Cruz'], 0),
('Invenções e Descobertas', 'multipla', 'Qual inventor americano ficou famoso por popularizar a lâmpada elétrica incandescente?', array['Thomas Edison', 'Nikola Tesla', 'Graham Bell', 'Henry Ford'], 0),
('Invenções e Descobertas', 'multipla', 'Quem patenteou o telefone em 1876?', array['Alexander Graham Bell', 'Thomas Edison', 'Guglielmo Marconi', 'Samuel Morse'], 0),
('Invenções e Descobertas', 'multipla', 'Quem descobriu a penicilina, o primeiro antibiótico?', array['Louis Pasteur', 'Alexander Fleming', 'Marie Curie', 'Albert Sabin'], 1),
('Invenções e Descobertas', 'multipla', 'Johannes Gutenberg ficou famoso por desenvolver qual invenção?', array['A prensa de tipos móveis', 'O telescópio', 'A bússola', 'O relógio de bolso'], 0),
('Invenções e Descobertas', 'multipla', 'Qual cientista formulou a teoria da relatividade?', array['Isaac Newton', 'Albert Einstein', 'Galileu Galilei', 'Stephen Hawking'], 1),
('Invenções e Descobertas', 'multipla', 'Qual cientista ganhou dois prêmios Nobel por pesquisas com radioatividade?', array['Marie Curie', 'Rosalind Franklin', 'Ada Lovelace', 'Lise Meitner'], 0),
('Invenções e Descobertas', 'multipla', 'Na história famosa, a queda de qual fruta fez Isaac Newton pensar na gravidade?', array['Laranja', 'Maçã', 'Pera', 'Banana'], 1),
('Invenções e Descobertas', 'multipla', 'Qual povo antigo é creditado pela invenção do papel?', array['Chineses', 'Egípcios', 'Gregos', 'Romanos'], 0),
('Invenções e Descobertas', 'multipla', 'Os irmãos Lumière são considerados pioneiros de qual invenção?', array['Cinema', 'Telefone', 'Avião', 'Rádio'], 0),
('Invenções e Descobertas', 'multipla', 'Qual cientista criou a vacina contra a raiva e o processo de pasteurização?', array['Louis Pasteur', 'Edward Jenner', 'Robert Koch', 'Carlos Chagas'], 0),
('Invenções e Descobertas', 'multipla', 'Qual instrumento Galileu Galilei usou para observar as luas de Júpiter?', array['Microscópio', 'Telescópio', 'Bússola', 'Barômetro'], 1),
('Invenções e Descobertas', 'simnao', 'A roda foi inventada no século XX?', array['Sim', 'Não'], 1),
('Invenções e Descobertas', 'simnao', 'A internet surgiu antes da televisão?', array['Sim', 'Não'], 1),
('Invenções e Descobertas', 'simnao', 'Santos Dumont nasceu no Brasil?', array['Sim', 'Não'], 0),
('Invenções e Descobertas', 'simnao', 'O raio X foi descoberto por Wilhelm Röntgen?', array['Sim', 'Não'], 0),
('Invenções e Descobertas', 'simnao', 'Edward Jenner desenvolveu a vacina contra a varíola?', array['Sim', 'Não'], 0),

-- Reforço: +1 Sim ou Não nos temas que tinham só 4
('Esportes', 'simnao', 'O basquete foi inventado nos Estados Unidos?', array['Sim', 'Não'], 0),
('Música', 'simnao', 'A guitarra elétrica é um instrumento de teclas?', array['Sim', 'Não'], 1),
('Cinema e TV', 'simnao', 'O filme "Shrek" foi feito pela Pixar?', array['Sim', 'Não'], 1),
('Tecnologia', 'simnao', 'O Wi-Fi precisa de cabo para ligar o celular ao roteador?', array['Sim', 'Não'], 1),
('Culinária', 'simnao', 'O pão francês é feito com farinha de trigo?', array['Sim', 'Não'], 0),
('Brasil', 'simnao', 'Parte do Pantanal fica no Mato Grosso do Sul?', array['Sim', 'Não'], 0),
('Corpo Humano', 'simnao', 'As unhas são feitas de queratina?', array['Sim', 'Não'], 0),
('Mitologia e Folclore', 'simnao', 'Na mitologia nórdica, Thor é filho de Zeus?', array['Sim', 'Não'], 1),

-- Reforço: múltipla escolha nos temas que tinham 10
('Geografia', 'multipla', 'Qual é o rio mais extenso da Europa?', array['Danúbio', 'Volga', 'Reno', 'Sena'], 1),
('Geografia', 'multipla', 'Qual é a capital da Argentina?', array['Montevidéu', 'Buenos Aires', 'Santiago', 'Lima'], 1),
('Conhecimentos Gerais', 'multipla', 'Qual é o plural de "pão"?', array['Pãos', 'Pães', 'Pões', 'Pãoes'], 1),
('Conhecimentos Gerais', 'multipla', 'Quantas horas tem uma semana?', array['148', '168', '178', '186'], 1),
('Ciência', 'multipla', 'Em qual estado físico a água está quando vira gelo?', array['Sólido', 'Líquido', 'Gasoso', 'Plasma'], 0),
('Ciência', 'multipla', 'Qual metal é líquido à temperatura ambiente?', array['Mercúrio', 'Chumbo', 'Alumínio', 'Ferro'], 0),
('Ciência', 'multipla', 'Qual vitamina o corpo produz com a ajuda da luz do sol?', array['Vitamina A', 'Vitamina C', 'Vitamina D', 'Vitamina K'], 2)
) as v (categoria, tipo, texto, opcoes, resposta_correta)
where not exists (select 1 from perguntas p where p.texto = v.texto);
