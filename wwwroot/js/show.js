// QuizShow: sons sintetizados (Web Audio), narrador (Web Speech) e efeitos visuais.
// Nada de arquivos de áudio: tudo é gerado na hora, então funciona offline e pesa quase nada.
window.show = (() => {
    const prefs = { som: true, narrador: true };
    const reduzirMovimento = () => matchMedia('(prefers-reduced-motion: reduce)').matches;

    // ------------------------------------------------------------------ áudio
    let ctx = null, master = null;

    function audio() {
        if (!ctx) {
            const AC = window.AudioContext || window.webkitAudioContext;
            if (!AC) return null;
            ctx = new AC();
            master = ctx.createGain();
            master.gain.value = 0.55;
            const comp = ctx.createDynamicsCompressor();
            master.connect(comp);
            comp.connect(ctx.destination);
        }
        return ctx;
    }

    function tom(freq, inicio, dur, { tipo = 'sine', vol = 0.3, ate = null } = {}) {
        const c = audio();
        if (!c || !prefs.som || c.state !== 'running') return;
        const t = c.currentTime + inicio;
        const o = c.createOscillator(), g = c.createGain();
        o.type = tipo;
        o.frequency.setValueAtTime(freq, t);
        if (ate) o.frequency.exponentialRampToValueAtTime(ate, t + dur);
        g.gain.setValueAtTime(0.0001, t);
        g.gain.exponentialRampToValueAtTime(vol, t + 0.012);
        g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
        o.connect(g); g.connect(master);
        o.start(t); o.stop(t + dur + 0.05);
    }

    function ruido(inicio, dur, { vol = 0.2, filtro = 1200, ate = null, q = 1 } = {}) {
        const c = audio();
        if (!c || !prefs.som || c.state !== 'running') return;
        const t = c.currentTime + inicio;
        const buf = c.createBuffer(1, Math.ceil(c.sampleRate * dur), c.sampleRate);
        const d = buf.getChannelData(0);
        for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
        const src = c.createBufferSource(); src.buffer = buf;
        const f = c.createBiquadFilter(); f.type = 'bandpass'; f.Q.value = q;
        f.frequency.setValueAtTime(filtro, t);
        if (ate) f.frequency.exponentialRampToValueAtTime(ate, t + dur);
        const g = c.createGain();
        g.gain.setValueAtTime(vol, t);
        g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
        src.connect(f); f.connect(g); g.connect(master);
        src.start(t);
    }

    const acorde = (notas, inicio, dur, opts) => notas.forEach(f => tom(f, inicio, dur, opts));

    const sons = {
        clique: () => tom(720, 0, 0.05, { tipo: 'triangle', vol: 0.09 }),
        entrou: () => { tom(523, 0, 0.12, { tipo: 'triangle', vol: 0.2 }); tom(784, 0.08, 0.2, { tipo: 'triangle', vol: 0.2 }); },
        whoosh: () => ruido(0, 0.5, { vol: 0.28, filtro: 300, ate: 3500, q: 0.8 }),
        opcoes: () => [0, 1, 2, 3].forEach(i => tom(523 * Math.pow(1.26, i), i * 0.08, 0.14, { tipo: 'square', vol: 0.07 })),
        trava: () => { tom(320, 0, 0.07, { tipo: 'square', vol: 0.1 }); tom(640, 0.05, 0.14, { tipo: 'triangle', vol: 0.18 }); },
        tique: () => tom(1050, 0, 0.05, { tipo: 'square', vol: 0.06 }),
        tiqueUrgente: () => { tom(1400, 0, 0.07, { tipo: 'square', vol: 0.1 }); tom(700, 0, 0.07, { tipo: 'sine', vol: 0.1 }); },
        certo: () => {
            [523, 659, 784, 1047].forEach((f, i) => tom(f, i * 0.08, 0.3, { tipo: 'triangle', vol: 0.22 }));
            acorde([1047, 1319, 1568], 0.34, 0.6, { tipo: 'sine', vol: 0.1 });
            ruido(0.32, 0.5, { vol: 0.06, filtro: 8000 });
        },
        errado: () => { tom(233, 0, 0.42, { tipo: 'sawtooth', vol: 0.13, ate: 110 }); tom(220, 0.02, 0.42, { tipo: 'square', vol: 0.08, ate: 104 }); },
        tempoEsgotado: () => { tom(660, 0, 0.18, { tipo: 'square', vol: 0.1 }); tom(440, 0.2, 0.5, { tipo: 'sawtooth', vol: 0.12, ate: 160 }); },
        roubo: () => { ruido(0, 0.35, { vol: 0.25, filtro: 3000, ate: 400 }); tom(1200, 0.05, 0.25, { tipo: 'triangle', vol: 0.15, ate: 300 }); },
        vida: () => { tom(190, 0, 0.45, { tipo: 'sine', vol: 0.4, ate: 55 }); ruido(0, 0.25, { vol: 0.15, filtro: 250 }); },
        ima: () => { tom(110, 0, 1.6, { tipo: 'sawtooth', vol: 0.06, ate: 240 }); tom(220, 0, 1.6, { tipo: 'sine', vol: 0.09, ate: 480 }); },
        moeda: () => { tom(1568, 0, 0.07, { tipo: 'square', vol: 0.05 }); tom(2093, 0.05, 0.16, { tipo: 'triangle', vol: 0.08 }); },
        // rufar de tambor de ~1 s (suspense antes de revelar) e o estalo da revelação
        rufar: () => { for (let i = 0; i < 22; i++) ruido(i * 0.043, 0.035, { vol: 0.04 + i * 0.005, filtro: 700 + i * 40 }); tom(98, 0, 0.95, { tipo: 'triangle', vol: 0.05, ate: 150 }); },
        revelar: () => { ruido(0, 0.3, { vol: 0.1, filtro: 4000 }); tom(523, 0, 0.12, { tipo: 'square', vol: 0.06 }); tom(784, 0.07, 0.3, { tipo: 'triangle', vol: 0.08 }); },
        suspense: () => { tom(55, 0, 1.1, { tipo: 'sawtooth', vol: 0.12, ate: 48 }); ruido(0, 0.9, { vol: 0.06, filtro: 220 }); },
        golpe: () => { ruido(0, 0.22, { vol: 0.35, filtro: 5000, ate: 600 }); tom(160, 0.04, 0.35, { tipo: 'square', vol: 0.18, ate: 40 }); },
        quique: () => { tom(180, 0, 0.12, { tipo: 'sine', vol: 0.25, ate: 90 }); ruido(0, 0.05, { vol: 0.1, filtro: 900 }); },
        clang: () => { tom(1320, 0, 1.2, { tipo: 'triangle', vol: 0.22 }); tom(1980, 0, 0.9, { tipo: 'sine', vol: 0.12 }); tom(2640, 0, 0.6, { tipo: 'sine', vol: 0.06 }); ruido(0, 0.06, { vol: 0.3, filtro: 6000 }); },
        squeak: () => { tom(900, 0, 0.12, { tipo: 'square', vol: 0.12, ate: 1500 }); tom(1500, 0.12, 0.12, { tipo: 'square', vol: 0.1, ate: 800 }); },
        bipe: () => tom(1760, 0, 0.08, { tipo: 'square', vol: 0.1 }),
        rolar: () => ruido(0, 0.8, { vol: 0.12, filtro: 300 }),
        pavio: () => ruido(0, 1.2, { vol: 0.09, filtro: 4200 }),
        arremesso: () => { ruido(0, 0.35, { vol: 0.16, filtro: 1400, ate: 4200 }); tom(300, 0, 0.4, { tipo: 'sine', vol: 0.08, ate: 900 }); },
        explosao: () => { ruido(0, 1.3, { vol: 0.5, filtro: 900, ate: 120 }); tom(70, 0, 0.9, { tipo: 'sawtooth', vol: 0.25, ate: 30 }); tom(140, 0, 0.3, { tipo: 'square', vol: 0.15, ate: 40 }); },
        fantasma: () => { tom(880, 0, 1.3, { tipo: 'sine', vol: 0.08, ate: 420 }); tom(1320, 0.12, 1.2, { tipo: 'sine', vol: 0.05, ate: 640 }); },
        bomba: () => { ruido(0, 0.9, { vol: 0.45, filtro: 180, ate: 50, q: 0.6 }); tom(90, 0, 0.7, { vol: 0.45, ate: 35 }); },
        rodada: () => {
            [392, 523, 659, 784].forEach((f, i) => tom(f, i * 0.11, 0.25, { tipo: 'square', vol: 0.09 }));
            acorde([523, 659, 784, 1047], 0.46, 0.9, { tipo: 'triangle', vol: 0.12 });
            ruido(0.44, 0.8, { vol: 0.1, filtro: 7000 });
        },
        vitoria: () => {
            const notas = [523, 523, 523, 659, 784, 659, 784, 1047];
            const tempos = [0, 0.14, 0.28, 0.42, 0.6, 0.8, 0.94, 1.1];
            notas.forEach((f, i) => tom(f, tempos[i], 0.28, { tipo: 'square', vol: 0.09 }));
            acorde([523, 659, 784, 1047], 1.1, 1.4, { tipo: 'triangle', vol: 0.12 });
            ruido(1.1, 1.2, { vol: 0.1, filtro: 7000 });
        },
    };

    // Um som para cada item de sabotagem (todos na sala ouvem quando ele é usado)
    const sonsItens = {
        // cristais de gelo se formando e um estalo
        congelar: () => { [2093, 2637, 3136, 3951].forEach((f, i) => tom(f, i * 0.06, 0.35, { tipo: 'sine', vol: 0.09 })); ruido(0.05, 0.5, { vol: 0.1, filtro: 7000, ate: 2500 }); tom(1400, 0.32, 0.09, { tipo: 'square', vol: 0.07, ate: 500 }); },
        // "splash" molhado e pingos
        tinta: () => { ruido(0, 0.28, { vol: 0.4, filtro: 900, ate: 220, q: 0.7 }); tom(260, 0, 0.2, { tipo: 'sine', vol: 0.25, ate: 70 }); [0.28, 0.4, 0.5].forEach((t, i) => tom(500 + i * 130, t, 0.08, { tipo: 'sine', vol: 0.13, ate: 1000 + i * 150 })); },
        // cartas sendo embaralhadas
        embaralhar: () => { for (let i = 0; i < 9; i++) ruido(i * 0.05, 0.04, { vol: 0.28, filtro: 2200 + (i % 3) * 700 }); tom(440, 0.46, 0.1, { tipo: 'triangle', vol: 0.15 }); tom(660, 0.54, 0.14, { tipo: 'triangle', vol: 0.15 }); },
        // "shhh" e a voz sumindo
        silencio: () => { ruido(0, 0.6, { vol: 0.3, filtro: 5200, q: 0.9 }); tom(420, 0.12, 0.45, { tipo: 'triangle', vol: 0.12, ate: 90 }); },
        // passos na ponta do pé e a mão leve
        ladrao: () => { [0, 0.13, 0.26].forEach((t, i) => tom(196 + i * 24, t, 0.08, { tipo: 'triangle', vol: 0.2 })); ruido(0.38, 0.25, { vol: 0.25, filtro: 600, ate: 4200 }); tom(1300, 0.42, 0.2, { tipo: 'triangle', vol: 0.12, ate: 380 }); },
        // duas respostas cortadas
        cinquenta: () => [0, 0.2].forEach(t => { ruido(t, 0.1, { vol: 0.28, filtro: 6000, ate: 1800 }); tom(880, t + 0.03, 0.14, { tipo: 'square', vol: 0.08, ate: 290 }); }),
        // foguete acelerando
        turbo: () => { ruido(0, 0.65, { vol: 0.28, filtro: 250, ate: 3800, q: 0.7 }); tom(90, 0, 0.6, { tipo: 'sawtooth', vol: 0.14, ate: 720 }); tom(1047, 0.55, 0.2, { tipo: 'triangle', vol: 0.13 }); },
    };
    Object.entries(sonsItens).forEach(([id, som]) => { sons['item_' + id] = som; });

    function tocar(nome) {
        try { sons[nome]?.(); } catch { /* áudio indisponível */ }
    }
    function tocarItens(itens) {
        itens.forEach((id, i) => setTimeout(() => tocar('item_' + id), i * 650));
    }

    // --------------------------------------------------------------- narrador
    // A qualidade depende das vozes instaladas no aparelho/navegador. As mais humanas são
    // as "Natural"/"Online" (Microsoft Edge) e as neurais/aprimoradas de Android e iPhone.
    const CHAVE_VOZ = 'quizshow.voz', CHAVE_VELOCIDADE = 'quizshow.velocidade';
    let voz = null;
    let velocidade = parseFloat(localStorage.getItem(CHAVE_VELOCIDADE)) || 1;
    // Volume do narrador (0 a 1), separado dos efeitos sonoros
    const CHAVE_VOLUME = 'quizshow.volumeNarrador';
    let volumeNarrador = (() => {
        const v = parseFloat(localStorage.getItem(CHAVE_VOLUME));
        return Number.isFinite(v) ? Math.min(1, Math.max(0, v)) : 1;
    })();
    let ganhoAtual = null;   // ganho do áudio da voz IA tocando agora

    const temFala = 'speechSynthesis' in window;
    const idioma = v => (v.lang || '').replace('_', '-').toLowerCase();

    // Nota de "naturalidade" de uma voz pelo nome
    function nota(v) {
        let n = 0;
        if (/natural/i.test(v.name)) n += 100;
        if (/online|neural|wavenet|premium|enhanced|aprimorad|siri/i.test(v.name)) n += 60;
        if (/google/i.test(v.name)) n += 30;
        if (idioma(v) === 'pt-br') n += 20;
        if (!v.localService) n += 5;
        if (/espeak|desktop/i.test(v.name)) n -= 50;
        return n;
    }

    function vozesPt() {
        if (!temFala) return [];
        return speechSynthesis.getVoices()
            .filter(v => idioma(v).startsWith('pt'))
            .sort((a, b) => nota(b) - nota(a));
    }

    function escolherVoz() {
        const pt = vozesPt();
        const salva = localStorage.getItem(CHAVE_VOZ);
        voz = pt.find(v => v.name === salva) || pt[0] || null;
    }
    if (temFala) {
        escolherVoz();
        speechSynthesis.addEventListener?.('voiceschanged', escolherVoz);
    }

    function vozes() {
        const pt = vozesPt();
        return pt.map((v, i) => ({
            nome: v.name,
            rotulo: v.name.replace(/^Microsoft /, '').replace(/ - Portuguese \((Brazil|Portugal)\)/i, '')
                + (idioma(v) === 'pt-pt' ? ' (Portugal)' : '') + (i === 0 ? ' (recomendada)' : ''),
            atual: voz?.name === v.name,
        }));
    }

    function definirVoz(nome) {
        try { localStorage.setItem(CHAVE_VOZ, nome || ''); } catch { }
        escolherVoz();
    }

    function definirVelocidade(v) {
        velocidade = Math.min(1.4, Math.max(0.8, Number(v) || 1));
        try { localStorage.setItem(CHAVE_VELOCIDADE, String(velocidade)); } catch { }
    }

    // ------------------------------------------------ bico do apresentador
    // A variável CSS --boca (0 a 1) abre o bico do pinguim. Com a voz IA ela segue o
    // volume real do áudio; com a voz do navegador (que não expõe o áudio) é simulada.
    const raiz = document.documentElement;
    let bocaLoop = 0;
    const definirBoca = v => raiz.style.setProperty('--boca', v.toFixed(3));

    function iniciarBoca(analisador) {
        const id = ++bocaLoop;
        raiz.classList.add('narrando');
        const dados = analisador ? new Uint8Array(analisador.fftSize) : null;
        const t0 = performance.now();
        let suave = 0;
        (function quadro() {
            if (id !== bocaLoop) return;
            let alvo;
            if (analisador) {
                analisador.getByteTimeDomainData(dados);
                let soma = 0;
                for (const x of dados) { const d = (x - 128) / 128; soma += d * d; }
                alvo = Math.min(1, Math.sqrt(soma / dados.length) * 5);
            } else {
                const t = (performance.now() - t0) / 1000;
                alvo = Math.max(0, Math.min(1, .4 + .5 * Math.sin(t * 16) + .2 * Math.sin(t * 5.3)));
            }
            suave += (alvo - suave) * .45;
            definirBoca(suave);
            requestAnimationFrame(quadro);
        })();
    }

    function pararBoca() {
        bocaLoop++;
        raiz.classList.remove('narrando');
        definirBoca(0);
    }

    // Voz do próprio navegador (reserva quando a voz IA não está pronta)
    let falaNavegador = 0;
    function falarNavegador(texto) {
        if (!temFala) return;
        speechSynthesis.cancel();
        const minha = ++falaNavegador;
        // Frases curtas soam mais naturais (pausas nos pontos) e evitam o corte de falas
        // longas de algumas vozes online do Chrome.
        const frases = texto.match(/[^.!?…]+[.!?…]*/g) || [texto];
        for (const f of frases) {
            if (!f.trim()) continue;
            const u = new SpeechSynthesisUtterance(f.trim());
            u.lang = voz?.lang || 'pt-BR';
            if (voz) u.voice = voz;
            u.rate = velocidade;
            u.pitch = 1;
            u.volume = volumeNarrador;
            u.onstart = () => { if (minha === falaNavegador) iniciarBoca(null); };
            u.onend = u.onerror = () => { if (minha === falaNavegador && !speechSynthesis.speaking) pararBoca(); };
            speechSynthesis.speak(u);
        }
    }

    // ------------------------------------------------- voz IA (Piper, no navegador)
    // Voz neural que roda no aparelho de cada jogador, sem servidor nem conta.
    // Na 1ª vez baixa ~90 MB (modelo do Hugging Face + motor em lib/piper) e guarda no navegador.
    const CHAVE_IA = 'quizshow.vozIA';
    const VOZ_IA = 'pt_BR-faber-medium';
    const ia = { ligada: false, estado: 'desligada', erro: null, worker: null, pendentes: new Map(), seq: 0, arquivos: new Map() };
    const suportaIA = () => 'Worker' in window && typeof WebAssembly === 'object' && !!navigator.storage?.getDirectory;
    {
        const salvo = localStorage.getItem(CHAVE_IA);
        // Padrão: ligada no computador, desligada no celular (por causa do download)
        ia.ligada = salvo === null ? !matchMedia('(pointer: coarse)').matches : salvo === '1';
    }

    function prepararIA() {
        if (ia.worker || ia.estado === 'pronta') return;
        if (!suportaIA()) { ia.estado = 'indisponivel'; return; }
        const url = p => new URL('lib/piper/' + p, document.baseURI).href;
        try {
            ia.worker = new Worker(url('narrador-worker.js'), { type: 'module' });
        } catch (e) {
            ia.estado = 'erro'; ia.erro = String(e?.message || e); return;
        }
        ia.estado = 'baixando';
        ia.worker.onmessage = ({ data }) => {
            if (data.tipo === 'progresso') ia.arquivos.set(data.url, data);
            else if (data.tipo === 'pronta') ia.estado = 'pronta';
            else if (data.tipo === 'erro') falhaIA(data.mensagem);
            else if (data.tipo === 'audio' || data.tipo === 'falhou') {
                const resolver = ia.pendentes.get(data.id);
                ia.pendentes.delete(data.id);
                resolver?.(data.tipo === 'audio' ? data.wav : null);
            }
        };
        ia.worker.onerror = e => falhaIA(e.message || 'erro no worker');
        ia.worker.postMessage({
            tipo: 'preparar', voz: VOZ_IA,
            caminhos: { onnxWasm: url('ort/'), piperData: url('piper_phonemize.data'), piperWasm: url('piper_phonemize.wasm') },
        });
    }

    function falhaIA(mensagem) {
        console.warn('Voz IA indisponível:', mensagem);
        ia.estado = 'erro'; ia.erro = mensagem;
        ia.worker?.terminate(); ia.worker = null;
        ia.pendentes.forEach(r => r(null)); ia.pendentes.clear();
    }

    const sintetizar = texto => new Promise(resolve => {
        const id = ++ia.seq;
        ia.pendentes.set(id, resolve);
        ia.worker.postMessage({ tipo: 'falar', id, texto });
    });

    let falaAtual = 0, audioAtual = null, sintetizando = 0;

    function pararAudio() {
        if (audioAtual) { audioAtual.pause(); audioAtual = null; }
    }

    async function falarIA(texto) {
        const minha = ++falaAtual;
        pararAudio();
        sintetizando++;
        let wav;
        try { wav = await sintetizar(texto); } finally { sintetizando--; }
        if (minha !== falaAtual) return;              // já veio outra fala (ou calar)
        if (!wav) { falarNavegador(texto); return; }  // deu errado: usa a voz do navegador
        const a = new Audio(URL.createObjectURL(wav));
        a.playbackRate = velocidade;
        a.preservesPitch = true;
        // passa o áudio por um medidor (para o bico acompanhar a fala) e por um
        // controle de volume; o medidor fica antes do volume, então o bico mexe igual
        let medidor = null, ganho = null;
        const c = audio();
        if (c && c.state === 'running') {
            try {
                const fonte = c.createMediaElementSource(a);
                medidor = c.createAnalyser();
                medidor.fftSize = 1024;
                ganho = c.createGain();
                ganho.gain.value = volumeNarrador;
                fonte.connect(medidor);
                fonte.connect(ganho);
                ganho.connect(c.destination);
            } catch { medidor = null; ganho = null; }
        }
        if (!ganho) a.volume = volumeNarrador;
        ganhoAtual = ganho;
        a.onplay = () => iniciarBoca(medidor);
        a.onpause = () => { if (audioAtual === a || !audioAtual) pararBoca(); };
        a.onended = () => { pararBoca(); URL.revokeObjectURL(a.src); };
        audioAtual = a;
        a.play().catch(() => { });
    }

    function falar(texto) {
        if (ia.ligada && ia.estado === 'pronta') {
            falaNavegador++;
            if (temFala) speechSynthesis.cancel();
            falarIA(texto);
        } else {
            if (ia.ligada) prepararIA();
            falarNavegador(texto);
        }
    }

    function definirVolumeNarrador(v) {
        volumeNarrador = Math.min(1, Math.max(0, Number(v)));
        if (!Number.isFinite(volumeNarrador)) volumeNarrador = 1;
        try { localStorage.setItem(CHAVE_VOLUME, String(volumeNarrador)); } catch { }
        // muda também a fala que está tocando agora
        if (ganhoAtual) ganhoAtual.gain.value = volumeNarrador;
        else if (audioAtual) audioAtual.volume = volumeNarrador;
    }

    function vozIA() {
        let baixado = 0, total = 0;
        ia.arquivos.forEach(a => { baixado += a.loaded || 0; total += a.total || 0; });
        return {
            ligada: ia.ligada, estado: ia.estado, erro: ia.erro, suportada: suportaIA(),
            progresso: total > 0 ? Math.min(1, baixado / total) : 0,
        };
    }

    function definirVozIA(ligar) {
        ia.ligada = !!ligar;
        try { localStorage.setItem(CHAVE_IA, ia.ligada ? '1' : '0'); } catch { }
        if (ia.ligada) prepararIA();
        else { falaAtual++; pararAudio(); }
    }

    // Quem já usa a voz IA começa a carregá-la logo, sem atrapalhar a abertura do app
    if (ia.ligada) setTimeout(prepararIA, 4000);

    let narracoes = 0;
    function narrar(texto) {
        if (!prefs.narrador || !texto) return;
        narracoes++;
        try { falar(texto); } catch { /* sem narrador */ }
    }

    /** O narrador ainda está falando (ou preparando a fala da voz IA)? */
    function falando() {
        if (sintetizando > 0) return true;
        if (audioAtual && !audioAtual.paused && !audioAtual.ended) return true;
        try { return temFala && (speechSynthesis.speaking || speechSynthesis.pending); } catch { return false; }
    }

    /** Fala depois que a fala atual terminar, sem cortá-la. Desiste se outra fala começar nesse meio-tempo. */
    async function narrarDepois(texto) {
        if (!prefs.narrador || !texto) return;
        const marca = narracoes, inicio = Date.now();
        await new Promise(r => setTimeout(r, 250));
        while (falando() && Date.now() - inicio < 20000) await new Promise(r => setTimeout(r, 150));
        if (narracoes !== marca) return;
        narrar(texto);
    }

    function testarVoz() {
        try { falar('Olá! Eu sou o narrador do QuizShow. Preparados para a próxima pergunta?'); } catch { }
    }

    function calar() {
        falaAtual++;
        falaNavegador++;
        pararAudio();
        pararBoca();
        try { if (temFala) speechSynthesis.cancel(); } catch { }
    }

    // ------------------------------------------- liberar áudio (regra dos navegadores)
    function desbloquear() {
        const c = audio();
        if (c && c.state === 'suspended') c.resume();
        document.getElementById('ativar-som')?.remove();
    }
    window.addEventListener('pointerdown', e => {
        desbloquear();
        const b = e.target.closest?.('button, a.botao');
        if (b && !b.disabled && !b.classList.contains('opcao')) tocar('clique');
    }, { capture: true });
    window.addEventListener('keydown', desbloquear, { capture: true });

    // Mostra um botão "ativar som" quando a página abriu sem nenhum toque (ex.: recarregou na sala)
    function avisarSeBloqueado() {
        if (!prefs.som && !prefs.narrador) return;
        const c = audio();
        if (!c || c.state !== 'suspended' || document.getElementById('ativar-som')) return;
        const b = document.createElement('button');
        b.id = 'ativar-som';
        b.className = 'ativar-som';
        // ícone "som" do conjunto do jogo (wwwroot/img/icones/som.svg)
        b.innerHTML = '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">'
            + '<path d="M4 9.5h3.5L12 5v14l-4.5-4.5H4z"/><path d="M15.5 9a4 4 0 0 1 0 6M18.5 6a8 8 0 0 1 0 12"/></svg> Toque para ativar som e narrador';
        b.onclick = desbloquear;
        document.body.appendChild(b);
    }

    // ------------------------------------------------------------- efeitos
    function confete(qtd = 140) {
        if (reduzirMovimento()) return;
        const cv = document.createElement('canvas');
        cv.className = 'confete';
        document.body.appendChild(cv);
        const dpr = window.devicePixelRatio || 1;
        cv.width = innerWidth * dpr; cv.height = innerHeight * dpr;
        const g = cv.getContext('2d'); g.scale(dpr, dpr);
        const cores = ['#ffd23f', '#ff4f8b', '#3fa9ff', '#2ee59d', '#b26bff', '#ff8a3d'];
        const ps = Array.from({ length: qtd }, () => ({
            x: innerWidth / 2 + (Math.random() - 0.5) * innerWidth * 0.3,
            y: innerHeight * 0.4,
            vx: (Math.random() - 0.5) * 16,
            vy: -Math.random() * 15 - 5,
            r: Math.random() * 7 + 5,
            c: cores[(Math.random() * cores.length) | 0],
            a: Math.random() * 6, va: (Math.random() - 0.5) * 0.35,
        }));
        const t0 = performance.now();
        (function quadro(t) {
            g.clearRect(0, 0, innerWidth, innerHeight);
            const fade = Math.max(0, 1 - (t - t0 - 2000) / 800);
            for (const p of ps) {
                p.vy += 0.38; p.vx *= 0.99; p.x += p.vx; p.y += p.vy; p.a += p.va;
                g.save(); g.globalAlpha = fade; g.translate(p.x, p.y); g.rotate(p.a);
                g.fillStyle = p.c; g.fillRect(-p.r / 2, -p.r / 4, p.r, p.r / 2);
                g.restore();
            }
            if (t - t0 < 2800) requestAnimationFrame(quadro); else cv.remove();
        })(t0);
    }

    function vibrar(ms) {
        try { if (prefs.som) navigator.vibrate?.(ms); } catch { }
    }

    // Anima a troca de posições no placar (técnica FLIP)
    const posicoes = new Map();
    function flip(seletor) {
        if (reduzirMovimento()) return;
        document.querySelectorAll(seletor).forEach(lista => {
            const topo = lista.getBoundingClientRect().top;
            lista.querySelectorAll('[data-flip]').forEach(el => {
                const chave = seletor + '|' + el.dataset.flip;
                const y = el.getBoundingClientRect().top - topo;
                const antes = posicoes.get(chave);
                if (antes !== undefined && Math.abs(antes - y) > 2) {
                    el.animate([{ transform: `translateY(${antes - y}px)` }, { transform: 'none' }],
                        { duration: 600, easing: 'cubic-bezier(.2,.8,.2,1)' });
                }
                posicoes.set(chave, y);
            });
        });
    }

    // ------------------------------------------- teclado (setas e 1–4 nas opções)
    let ouvinteTeclas = null;
    function ouvirTeclas(ref) {
        pararTeclas();
        ouvinteTeclas = e => {
            if (e.repeat || e.ctrlKey || e.altKey || e.metaKey) return;
            if (/^(INPUT|TEXTAREA|SELECT)$/.test(document.activeElement?.tagName)) return;
            // WASD pela posição física da tecla (funciona em qualquer layout de teclado)
            const wasd = { KeyW: 'ArrowUp', KeyA: 'ArrowLeft', KeyD: 'ArrowRight', KeyS: 'ArrowDown' };
            const tecla = wasd[e.code] ?? e.key;
            const teclas = ['ArrowUp', 'ArrowLeft', 'ArrowRight', 'ArrowDown', '1', '2', '3', '4', 'Enter'];
            if (!teclas.includes(tecla)) return;
            // Enter num botão com foco já é o clique dele
            if (tecla === 'Enter' && /^(BUTTON|A)$/.test(document.activeElement?.tagName)) return;
            e.preventDefault();
            ref.invokeMethodAsync('Tecla', tecla).catch(() => { });
        };
        window.addEventListener('keydown', ouvinteTeclas);
    }
    // ------------------------------------------- balão que explica um item
    // Vale para qualquer elemento com data-dica: no mouse, basta passar por cima; no toque,
    // clicar e segurar. Depois de segurar, o clique é engolido: só mostra, não usa o item.
    let balao = null, donoBalao = null, esperaBalao = 0, vigiaBalao = 0, toqueInicio = null, engolirClique = false;
    const alvoDica = e => e.target.closest?.('[data-dica]');
    function fecharBalao() {
        clearTimeout(esperaBalao); clearInterval(vigiaBalao);
        balao?.remove();
        balao = donoBalao = null;
    }
    function abrirBalao(el) {
        fecharBalao();
        if (!el.isConnected) return;
        donoBalao = el;
        balao = document.createElement('div');
        balao.className = 'balao-item';
        balao.setAttribute('role', 'tooltip');
        const icone = document.createElement('span'); icone.className = 'icone';
        const svg = el.querySelector('svg.ic');
        if (svg) icone.appendChild(svg.cloneNode(true));
        const texto = document.createElement('div');
        const nome = document.createElement('strong'); nome.textContent = el.dataset.dicaNome || '';
        const regra = document.createElement('small'); regra.textContent = el.dataset.dica;
        texto.append(nome, regra);
        balao.append(icone, texto);
        document.body.appendChild(balao);
        // em cima do item; se não couber, embaixo. Nunca sai da tela
        const r = el.getBoundingClientRect(), w = balao.offsetWidth, h = balao.offsetHeight;
        const x = Math.min(innerWidth - w - 8, Math.max(8, r.left + r.width / 2 - w / 2));
        const y = r.top - h - 12 >= 8 ? r.top - h - 12 : Math.min(innerHeight - h - 8, r.bottom + 12);
        balao.style.left = x + 'px';
        balao.style.top = y + 'px';
        // o item pode sumir da tela (usado, roubado ou acabou a hora dos itens)
        vigiaBalao = setInterval(() => { if (!el.isConnected) fecharBalao(); }, 200);
    }
    document.addEventListener('pointerover', e => {
        if (e.pointerType !== 'mouse') return;
        const el = alvoDica(e);
        if (el === donoBalao) return;
        if (el) abrirBalao(el); else if (donoBalao) fecharBalao();
    });
    document.documentElement.addEventListener('pointerleave', fecharBalao);
    window.addEventListener('pointerdown', e => {
        engolirClique = false;
        if (e.pointerType === 'mouse') return;
        fecharBalao();
        const el = alvoDica(e);
        if (!el) return;
        toqueInicio = { x: e.clientX, y: e.clientY };
        esperaBalao = setTimeout(() => { engolirClique = true; abrirBalao(el); vibrar(15); }, 380);
    }, { capture: true });
    window.addEventListener('pointermove', e => {
        // arrastou (rolando o placar): não é "segurar"
        if (toqueInicio && !balao && Math.hypot(e.clientX - toqueInicio.x, e.clientY - toqueInicio.y) > 10) { clearTimeout(esperaBalao); toqueInicio = null; }
    }, { capture: true, passive: true });
    ['pointerup', 'pointercancel'].forEach(tipo => window.addEventListener(tipo, e => {
        if (e.pointerType === 'mouse') return;
        toqueInicio = null;
        fecharBalao();
    }, { capture: true }));
    window.addEventListener('click', e => {
        if (!engolirClique) return;
        engolirClique = false;
        e.preventDefault(); e.stopImmediatePropagation();
    }, { capture: true });
    // segurar não abre o menu do navegador em cima do item
    window.addEventListener('contextmenu', e => { if (alvoDica(e)) e.preventDefault(); }, { capture: true });

    function pararTeclas() {
        if (ouvinteTeclas) window.removeEventListener('keydown', ouvinteTeclas);
        ouvinteTeclas = null;
    }

    async function compartilhar(titulo, texto, url) {
        if (navigator.share) {
            try { await navigator.share({ title: titulo, text: texto, url }); return true; } catch { return true; }
        }
        return false;
    }

    function configurar(som, narrador) {
        prefs.som = !!som;
        prefs.narrador = !!narrador;
        if (!prefs.narrador) calar();
    }

    // ---------- cenas: Roubo (ímã puxando os pontos) e Sobrevivência (eliminação) ----------
    function jogadorCena(j, classe) {
        const w = document.createElement('div');
        w.className = 'cena-jogador ' + classe;
        const foto = document.createElement('div');
        foto.className = 'cena-foto';
        if (j.img) { const im = new Image(); im.src = j.img; im.alt = ''; foto.appendChild(im); }
        else { foto.textContent = j.inicial || '?'; foto.style.background = j.cor || '#6d33ff'; }
        const nome = document.createElement('small');
        nome.textContent = j.nome;
        w.append(foto, nome);
        return w;
    }
    function abrirCena(tipo, duracao) {
        document.querySelector('.cena')?.remove();
        const c = document.createElement('div');
        c.className = 'cena cena-' + tipo;
        c.setAttribute('aria-hidden', 'true');
        c.addEventListener('click', () => c.remove());   // toque fecha
        document.body.appendChild(c);
        setTimeout(() => { c.classList.add('saindo'); setTimeout(() => c.remove(), 450); }, duracao);
        return c;
    }
    function titulo(c, grande, texto) {
        const t = document.createElement('div');
        t.className = 'cena-titulo';
        const b = document.createElement('b'); b.textContent = grande;
        const s = document.createElement('span'); s.textContent = texto;
        t.append(b, s);
        c.appendChild(t);
    }
    const IMA = '<svg class="ima-desenho" viewBox="0 0 64 64"><path d="M14 8h12v22a6 6 0 0 0 12 0V8h12v22a18 18 0 0 1-36 0z" fill="#e3264b" stroke="#2a0b00" stroke-width="3" stroke-linejoin="round"/>'
        + '<path d="M14 8h12v9H14zM38 8h12v9H38z" fill="#e8eef7" stroke="#2a0b00" stroke-width="3" stroke-linejoin="round"/><path d="M19 30a13 13 0 0 0 6 11" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="3" stroke-linecap="round"/></svg>';

    /** Roubo: quem acertou segura um ímã e puxa as moedas (pontos) do alvo. */
    function cenaRoubo(d) {
        const calmo = reduzirMovimento();
        const c = abrirCena('roubo', calmo ? 2400 : 4300);
        const palco = document.createElement('div');
        palco.className = 'cena-palco';
        const ladrao = jogadorCena(d.ladrao, 'ladrao');
        const ima = document.createElement('div');
        ima.className = 'ima';
        ima.innerHTML = IMA + '<i></i><i></i><i></i>';
        ladrao.appendChild(ima);
        const ganho = document.createElement('b'); ganho.className = 'placa mais'; ganho.textContent = '+' + d.qtd;
        ladrao.appendChild(ganho);
        const vitima = jogadorCena(d.vitima, 'vitima');
        const perda = document.createElement('b'); perda.className = 'placa menos'; perda.textContent = '-' + d.qtd;
        vitima.appendChild(perda);
        palco.append(ladrao, vitima);
        c.appendChild(palco);
        titulo(c, 'ROUBO!', `${d.ladrao.nome} puxou ${d.qtd} pontos de ${d.vitima.nome}`);
        tocar('ima');
        if (calmo) return;

        // as moedas saem da vítima e voam até o ímã, uma atrás da outra
        // (espera as entradas terminarem para medir as posições certas)
        const entradas = c.getAnimations({ subtree: true })
            .filter(an => ['entrar-esq', 'entrar-dir', 'ima-entrar'].includes(an.animationName))
            .map(an => an.finished.catch(() => { }));
        Promise.all(entradas).then(() => new Promise(r => setTimeout(r, 150))).then(() => {
            if (!c.isConnected) return;
            const a = ima.getBoundingClientRect(), b = vitima.querySelector('.cena-foto').getBoundingClientRect();
            const x0 = b.left + b.width / 2, y0 = b.top + b.height / 2;
            const n = Math.min(12, Math.max(5, Math.round(d.qtd / 10)));
            for (let i = 0; i < n; i++) {
                const m = document.createElement('span');
                m.className = 'moeda';
                m.style.left = x0 + (Math.random() - .5) * 30 + 'px';
                m.style.top = y0 + (Math.random() - .5) * 30 + 'px';
                m.style.setProperty('--dx', (a.right - 10 - x0) + 'px');
                m.style.setProperty('--dy', (a.top + a.height / 2 - y0) + 'px');
                m.style.setProperty('--arco', ((Math.random() - .5) * 140) + 'px');
                m.style.animationDelay = (i * 130) + 'ms';
                c.appendChild(m);
                setTimeout(() => { if (c.isConnected) tocar('moeda'); }, i * 130 + 600);
            }
        });
    }

    // Objetos que voam na Sobrevivência (desenhos próprios, 64×64), cada um com o seu movimento
    // pixel art em wwwroot/img/objetos (um arquivo por objeto); pré-carrega para não piscar no arremesso
    const OBJETOS = Object.fromEntries(['picareta', 'porrete', 'bola', 'tronco', 'celular', 'frigideira', 'bomba', 'dispositivo', 'marreta', 'casco']
        .map(n => [n, `img/objetos/${n}.webp`]));
    Object.values(OBJETOS).forEach(src => { const i = new Image(); i.src = src; });
    const NOMES_OBJETOS = {'picareta': 'uma picareta de diamante', 'porrete': 'o porrete sombrio', 'bola': 'uma pokébola', 'tronco': 'um tronco com espinhos', 'celular': 'um Nokia tijolão', 'frigideira': 'a frigideira', 'bomba': 'uma C4', 'dispositivo': 'a spike', 'marreta': 'uma marreta', 'casco': 'um casco vermelho'};
    const objetoSvg = nome => `<img src="${OBJETOS[nome]}" class="objeto-svg obj-${nome}" alt="" draggable="false">`;

    const espera = ms => new Promise(r => setTimeout(r, ms));
    const anima = (el, quadros, ms, easing = 'linear') =>
        el.animate(quadros, { duration: ms, easing, fill: 'forwards' }).finished.catch(() => { });

    /** Movimento de cada objeto até o impacto (resolve na batida) e o que acontece depois. */
    const MOVIMENTOS = {
        // é erguida sobre a cabeça e desce numa picaretada (a ponta fica embaixo à direita)
        picareta: async (v, p) => {
            const x = p.x1 - p.foto * .3, y = p.y1 - p.foto * .45;
            await anima(v, [p.em(p.x0, p.y0, 0, .9), p.em(x - 30, y - p.alto, -80, 1.3)], 480, 'ease-out');
            await espera(110);
            await anima(v, [p.em(x - 30, y - p.alto, -80, 1.3), p.em(x, y, 8, 1.3)], 150, 'cubic-bezier(.6,0,1,.6)');
            p.c.classList.add('tremendo');
            p.efeito('faiscas', p.x1, p.y1 - p.foto * .3);
            p.efeito('estrelas-tontas', p.x1, p.y1 - p.foto * .55);
            return () => anima(v, [p.em(x, y, 8, 1.3), p.em(x - 40, y - 50, -30, 1.2, .4), p.em(x - 70, p.chao + innerHeight, -120, 1)], 1000, 'ease-in');
        },
        // sobe para fora da tela e desce esmagando o chão
        porrete: async (v, p) => {
            // o desenho tem a cabeça embaixo à esquerda: girando -45° o cabo fica para cima
            const y = p.y1 - p.foto * .3;
            await anima(v, [p.em(p.x0, p.y0, 0, .9), p.em(p.x1, -160, -120, 1.6)], 420, 'ease-out');
            await espera(120);
            await anima(v, [p.em(p.x1, -160, -120, 1.6), p.em(p.x1 + 14, y, -45, 1.7)], 200, 'cubic-bezier(.6,0,1,.6)');
            p.c.classList.add('tremendo');
            p.marcaChao('rachadura');
            return () => anima(v, [{ opacity: 1 }, { opacity: 0 }], 1400, 'ease-in');
        },
        // arremessada em arco girando; acerta em cheio e volta quicando
        bola: async (v, p) => {
            await anima(v, [p.em(p.x0, p.y0, 0, .8), p.em(p.mx, p.my - p.alto * .8, 360, 1.1, .5), p.em(p.x1, p.y1, 720, 1.15)], 520, 'cubic-bezier(.35,0,.65,1)');
            p.efeito('anel-luz', p.x1, p.y1);
            return async () => {
                tocar('quique');
                await anima(v, [p.em(p.x1, p.y1, 720, 1.15), p.em(p.x1 - 90, p.y1 - 100, 540, 1, .4), p.em(p.x1 - 150, p.chao - 20, 400, 1)], 700, 'ease-out');
                tocar('quique');
                anima(v, [p.em(p.x1 - 150, p.chao - 20, 400, 1), p.em(p.x1 - 200, p.chao - 70, 320, 1, .5), p.em(p.x1 - 240, p.chao - 20, 260, 1)], 500, 'ease-in-out');
            };
        },
        // desliza pelo chão levantando poeira, bate e solta o impacto
        tronco: async (v, p) => {
            const ch = p.chao - 22;
            tocar('rolar');
            const poeira = setInterval(() => { const r = v.getBoundingClientRect(); p.efeito('poeira', r.left + r.width * .2, ch + 26); }, 100);
            await anima(v, [p.em(p.x0, ch, 0, 1.1), p.em(p.mx, ch, 0, 1.1), p.em(p.x1 - 40, ch, -4, 1.2)], 620, 'cubic-bezier(.3,0,.9,.9)');
            clearInterval(poeira);
            p.c.classList.add('tremendo');
            p.efeito('faiscas', p.x1 - 20, ch);
            p.efeito('poeira', p.x1 - 20, ch + 20);
            return () => anima(v, [p.em(p.x1 - 40, ch, -4, 1.2), p.em(p.x1 - 110, ch - 50, -20, 1.1, .35), p.em(p.x1 - 150, ch, 0, 1.1)], 1100, 'ease-out');
        },
        // reto e rápido, vibrando; quica e não quebra
        celular: async (v, p) => {
            p.efeito('rastro', p.x0, p.y0, p.x1, p.y1);
            await anima(v, [p.em(p.x0, p.y0, 0, .9), p.em(p.mx, p.my, -12, 1.1, .5), p.em(p.x1, p.y1, 10, 1.1)], 360, 'linear');
            return async () => {
                await anima(v, [p.em(p.x1, p.y1, 10, 1.1), p.em(p.x1 - 70, p.y1 - 90, -200, 1, .4), p.em(p.x1 - 110, p.chao, -270, 1)], 800, 'ease-in');
                p.efeito('intacto', p.x1 - 110, p.chao - 46);
            };
        },
        // gira de lado e soa como sino
        frigideira: async (v, p) => {
            const q = []; for (let i = 0; i <= 8; i++) { const t = i / 8; q.push({ ...p.em(p.x0 + (p.x1 - p.x0) * t, p.y0 + (p.y1 - p.y0) * t - p.alto * Math.sin(Math.PI * t), i * 45, 1.1), transform: p.em(p.x0 + (p.x1 - p.x0) * t, p.y0 + (p.y1 - p.y0) * t - p.alto * Math.sin(Math.PI * t), i * 45, 1.1).transform + ` scaleX(${i % 2 ? .25 : 1})` }); }
            await anima(v, q, 620);
            p.efeito('ondas-som', p.x1, p.y1);
            return () => anima(v, [p.em(p.x1, p.y1, 360, 1.1), p.em(p.x1 + 40, p.chao + innerHeight, 700, 1)], 900, 'ease-in');
        },
        // cai aos pés, apita e explode
        bomba: async (v, p) => {
            await anima(v, [p.em(p.x0, p.y0, 0, .8), p.em(p.mx, p.my - p.alto, 200, 1, .5), p.em(p.x1, p.chao - 26, 360, 1)], 650, 'cubic-bezier(.35,0,.65,1)');
            v.classList.add('piscando');
            for (const t of [0, 380, 640, 820, 940]) setTimeout(() => p.c.isConnected && tocar('bipe'), t);
            await espera(1050);
            p.explodir(p.x1, p.chao - 40); v.remove();
            return () => { };
        },
        // cai, arma com as luzes pulsando e explode
        dispositivo: async (v, p) => {
            await anima(v, [p.em(p.x0, p.y0, 0, .8), p.em(p.mx, p.my - p.alto, 180, 1, .5), p.em(p.x1 + 10, p.chao - 24, 360, 1)], 620, 'cubic-bezier(.35,0,.65,1)');
            v.classList.add('armando');
            for (const t of [0, 300, 520, 680, 790, 870]) setTimeout(() => p.c.isConnected && tocar('bipe'), t);
            await espera(950);
            p.efeito('cupula', p.x1 + 10, p.chao - 24);
            p.explodir(p.x1 + 10, p.chao - 40); v.remove();
            return () => { };
        },
        // gira até a cabeça e dá uma marretada que achata
        marreta: async (v, p) => {
            const topo = p.y1 - p.foto * .75;
            await anima(v, [p.em(p.x0, p.y0, 0, .9), p.em(p.mx, p.my - p.alto, 360, 1.2, .55), p.em(p.x1 + 20, topo, 640, 1.3)], 560, 'ease-out');
            await anima(v, [p.em(p.x1 + 20, topo, 640, 1.3), p.em(p.x1 + 10, topo + 24, 690, 1.3)], 110, 'ease-in');
            tocar('squeak');
            p.vitima.classList.add('achatado');
            p.efeito('estrelas-tontas', p.x1, p.y1 - p.foto * .55);
            return () => anima(v, [p.em(p.x1 + 10, topo + 24, 690, 1.3), p.em(p.x1 + 60, topo - 40, 760, 1.2, .4), p.em(p.x1 + 90, p.chao + innerHeight, 900, 1)], 1000, 'ease-in');
        },
        // desliza pelo chão, bate e ricocheteia
        casco: async (v, p) => {
            const ch = p.chao - 20;
            tocar('rolar');
            await anima(v, [p.em(p.x0, ch, 0, 1), p.em(p.mx, ch, 8, 1.05, .5), p.em(p.x1 - 26, ch, -6, 1.1)], 480, 'linear');
            p.efeito('faiscas', p.x1 - 20, ch);
            return () => anima(v, [p.em(p.x1 - 26, ch, -6, 1.1), p.em(p.x1 - 160, ch - 40, 10, 1, .35), p.em(-160, ch, 0, 1)], 900, 'ease-out');
        },
    };

    /** Sobrevivência: o atacante taca um objeto (sorteado) no alvo; se as vidas acabaram, ele cai e vira fantasma. */
    function cenaEliminacao(d) {
        const calmo = reduzirMovimento();
        const nomes = Object.keys(OBJETOS);
        const obj = d.objeto && OBJETOS[d.objeto] ? d.objeto : nomes[Math.floor(Math.random() * nomes.length)];
        const c = abrirCena('eliminacao obj-' + obj + (d.eliminado ? ' eliminado' : ''), calmo ? 2600 : 5200);
        c.innerHTML = '<span class="faixa-cinema cima"></span><span class="faixa-cinema baixo"></span><span class="clarao"></span>';
        const palco = document.createElement('div');
        palco.className = 'cena-palco';
        const atacante = jogadorCena(d.atacante, 'atacante');
        const vitima = jogadorCena(d.vitima, 'vitima');
        const pow = document.createElement('span'); pow.className = 'pow';
        vitima.appendChild(pow);
        const marca = document.createElement('span'); marca.className = 'marca';   // "X" sobre a foto (desenhado no CSS)
        vitima.appendChild(marca);
        if (d.eliminado) {
            vitima.appendChild(jogadorCena(d.vitima, 'fantasma'));
        } else {
            const coracao = document.createElement('span');
            coracao.className = 'coracao-partido';
            coracao.innerHTML = '<svg viewBox="0 0 24 24"><path d="M12 20s-7.5-4.6-9.2-9.3C1.7 7.6 3.6 4.5 7 4.5c2 0 3.6 1.1 5 3 1.4-1.9 3-3 5-3 3.4 0 5.3 3.1 4.2 6.2C19.5 15.4 12 20 12 20z" fill="#ff4f6d" stroke="#fff" stroke-width="1.5"/><path d="M12 7.5 10.5 11l3 2-1.5 3.5" fill="none" stroke="#2a0b00" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>';
            vitima.appendChild(coracao);
        }
        palco.append(atacante, vitima);
        c.appendChild(palco);
        titulo(c, d.eliminado ? 'ELIMINADO!' : 'PERDEU UMA VIDA!',
            d.eliminado ? `${d.atacante.nome} tacou ${NOMES_OBJETOS[obj]} e tirou ${d.vitima.nome} do jogo`
                        : `${d.atacante.nome} tacou ${NOMES_OBJETOS[obj]} em ${d.vitima.nome}`);

        const voador = document.createElement('div');
        voador.className = 'objeto-voando';
        voador.innerHTML = objetoSvg(obj);
        c.appendChild(voador);
        tocar('suspense');

        const impacto = () => {
            if (!c.isConnected || c.classList.contains('impacto')) return;
            c.classList.add('impacto');
            tocar(obj === 'frigideira' ? 'clang' : 'golpe'); vibrar(180);
            setTimeout(() => { if (c.isConnected) tocar(d.eliminado ? 'fantasma' : 'vida'); }, 650);
        };

        setTimeout(async () => {
            if (!c.isConnected) return;
            // mede as posições só depois que os dois terminaram de entrar
            await Promise.all(c.getAnimations({ subtree: true })
                .filter(an => ['entrar-esq', 'entrar-dir', 'arremessar'].includes(an.animationName))
                .map(an => an.finished.catch(() => { })));
            if (!c.isConnected) return;
            const a = atacante.querySelector('.cena-foto').getBoundingClientRect();
            const b = vitima.querySelector('.cena-foto').getBoundingClientRect();
            const x0 = a.right - a.width * .15, y0 = a.top + a.height * .25;
            const x1 = b.left + b.width * .5, y1 = b.top + b.height * .45;
            const em = (x, y, rot = 0, esc = 1, offset) => {
                const q = { transform: `translate(calc(-50% + ${x - x0}px), calc(-50% + ${y - y0}px)) rotate(${rot}deg) scale(${esc})` };
                if (offset !== undefined) q.offset = offset;
                return q;
            };
            const efeito = (classe, x, y, x2, y2) => {
                const e = document.createElement('span');
                e.className = 'efeito ' + classe;
                e.style.left = x + 'px'; e.style.top = y + 'px';
                if (x2 !== undefined) { e.style.width = Math.hypot(x2 - x, y2 - y) + 'px'; e.style.rotate = Math.atan2(y2 - y, x2 - x) + 'rad'; }
                if (classe === 'intacto') e.textContent = 'nem arranhou!';
                if (classe === 'estrelas-tontas') e.innerHTML = '<i></i><i></i><i></i>';
                if (classe === 'faiscas' || classe === 'ondas-som') e.innerHTML = '<i></i><i></i><i></i><i></i><i></i><i></i>';
                c.appendChild(e);
                setTimeout(() => e.remove(), 2500);
            };
            const p = {
                c, vitima, x0, y0, x1, y1, em, efeito,
                mx: (x0 + x1) / 2, my: (y0 + y1) / 2, alto: Math.max(90, Math.abs(x1 - x0) * .3),
                chao: b.bottom + 34, foto: b.height,
                marcaChao: classe => efeito(classe, x1, b.bottom + 30),
                explodir: (x, y) => {
                    const boom = document.createElement('div');
                    boom.className = 'explosao';
                    boom.style.left = x + 'px'; boom.style.top = y + 'px';
                    boom.innerHTML = '<i class="onda"></i><i class="bola"></i>' + Array.from({ length: 12 }, (_, i) => `<b style="--a:${i * 30}deg"></b>`).join('');
                    c.appendChild(boom);
                    c.classList.add('tremendo');
                    tocar('explosao');
                },
            };
            voador.style.left = x0 + 'px';
            voador.style.top = y0 + 'px';
            voador.classList.add('visivel');
            tocar('arremesso');
            if (calmo) { voador.style.transform = em(x1, y1).transform; impacto(); return; }
            const depois = await MOVIMENTOS[obj](voador, p);
            impacto();
            await espera(obj === 'picareta' ? 0 : 120);
            if (c.isConnected) depois?.();
        }, calmo ? 0 : 550);
    }

    const TNT = '<svg class="tnt" viewBox="0 0 64 64"><path class="pavio" d="M32 19c0-7 5-12 13-12" fill="none" stroke="#7a5230" stroke-width="3.2" stroke-linecap="round"/>'
        + '<rect x="12" y="21" width="13" height="36" rx="4" fill="#d7263d" stroke="#2a0b00" stroke-width="3"/><rect x="39" y="21" width="13" height="36" rx="4" fill="#d7263d" stroke="#2a0b00" stroke-width="3"/>'
        + '<rect x="25.5" y="18" width="13" height="39" rx="4" fill="#f0435a" stroke="#2a0b00" stroke-width="3"/><path d="M16 26v24M29.5 23v27M43 26v24" stroke="#fff" stroke-opacity=".35" stroke-width="2.4" stroke-linecap="round"/>'
        + '<rect x="9" y="33" width="46" height="10" rx="2.5" fill="#ffd23f" stroke="#2a0b00" stroke-width="3"/><path d="M17 33l-4 10M27 33l-4 10M37 33l-4 10M47 33l-4 10" stroke="#2a0b00" stroke-width="3"/>'
        + '<g class="faisca"><circle cx="46" cy="7" r="5.5" fill="#ff9d2e"/><circle cx="46" cy="7" r="2.8" fill="#fff6c2"/></g></svg>';

    /** Batata quente: a bomba voa de quem acertou para o próximo; na última pergunta, explode. */
    function cenaBatata(d) {
        const calmo = reduzirMovimento();
        const passou = !!d.para;
        const c = abrirCena('batata' + (d.explodiu ? ' explodiu' : ''), (passou ? 2600 : 900) + (d.explodiu ? 2600 : 900));
        const palco = document.createElement('div');
        palco.className = 'cena-palco';
        const de = jogadorCena(d.de, 'de');
        palco.appendChild(de);
        const para = passou ? jogadorCena(d.para, 'para') : null;
        if (para) palco.appendChild(para);
        c.appendChild(palco);
        const alvo = d.explodiu ? (para || de) : null;
        if (alvo) {
            const perda = document.createElement('b'); perda.className = 'placa menos'; perda.textContent = '-' + d.perda;
            alvo.appendChild(perda);
        }
        titulo(c, 'BATATA QUENTE!', passou ? `${d.de.nome} acertou e passou a bomba para ${d.para.nome}`
                                           : `${d.de.nome} errou e a bomba vai explodir…`);
        const bomba = document.createElement('div');
        bomba.className = 'bomba-voando';
        bomba.innerHTML = TNT;
        c.appendChild(bomba);
        tocar('pavio');

        const topo = el => { const r = el.querySelector('.cena-foto').getBoundingClientRect(); return { x: r.left + r.width / 2, y: r.top - 8 }; };
        const explodir = () => {
            if (!c.isConnected || !alvo) return;
            const pos = topo(alvo);
            const r = alvo.querySelector('.cena-foto').getBoundingClientRect();
            const boom = document.createElement('div');
            boom.className = 'explosao';
            boom.style.left = r.left + r.width / 2 + 'px';
            boom.style.top = r.top + r.height / 2 + 'px';
            boom.innerHTML = '<i class="onda"></i><i class="bola"></i>' + Array.from({ length: 12 }, (_, i) => `<b style="--a:${i * 30}deg"></b>`).join('');
            c.appendChild(boom);
            bomba.remove();
            alvo.classList.add('queimado');
            c.classList.add('tremendo');
            c.querySelector('.cena-titulo').remove();
            titulo(c, 'BUM!', `A bomba explodiu com ${d.explodiu.nome}` + (d.perda ? `: -${d.perda} pontos!` : '!'));
            tocar('explosao'); vibrar([120, 60, 200]);
        };

        // espera os jogadores entrarem para medir as posições
        const entradas = c.getAnimations({ subtree: true }).filter(an => ['entrar-esq', 'entrar-dir', 'surgir-meio'].includes(an.animationName))
            .map(an => an.finished.catch(() => { }));
        Promise.all(entradas).then(() => {
            if (!c.isConnected) return;
            const a = topo(de);
            bomba.style.left = a.x + 'px';
            bomba.style.top = a.y + 'px';
            bomba.classList.add('visivel');
            if (!passou) { setTimeout(explodir, calmo ? 100 : 1100); return; }
            const b = topo(para);
            const dx = b.x - a.x, alto = Math.max(110, Math.abs(dx) * .35);
            setTimeout(() => {
                if (!c.isConnected) return;
                tocar('arremesso');
                const voo = bomba.animate([
                    { transform: 'translate(-50%, -100%) rotate(0)' },
                    { transform: `translate(calc(-50% + ${dx * .5}px), calc(-100% - ${alto}px)) rotate(200deg) scale(1.15)`, offset: .5 },
                    { transform: `translate(calc(-50% + ${dx}px), -100%) rotate(360deg)` },
                ], { duration: calmo ? 1 : 900, easing: 'cubic-bezier(.4, 0, .6, 1)', fill: 'forwards' });
                voo.finished.then(() => {
                    if (!c.isConnected) return;
                    para.classList.add('pegou');
                    tocar('tique');
                    if (d.explodiu) setTimeout(explodir, calmo ? 100 : 900);
                }).catch(() => { });
            }, calmo ? 0 : 700);
        });
    }

    // ------------------------------------------- itens: tinta nas respostas
    // Manchas de tinta cobrem a cruz de respostas e escorrem devagar. Passar o mouse
    // (ou o dedo) por cima limpa. A tinta não bloqueia o clique: dá para chutar no escuro.
    let tintaAtual = null;
    function limparTinta() {
        if (!tintaAtual) return;
        clearInterval(tintaAtual.escorrer);
        tintaAtual.alvo.removeEventListener('pointermove', tintaAtual.esfregar);
        tintaAtual.canvas.classList.add('sumindo');
        const c = tintaAtual.canvas;
        setTimeout(() => c.remove(), 500);
        tintaAtual = null;
    }
    function tinta(seletor) {
        limparTinta();
        // espera as respostas aparecerem na tela
        setTimeout(() => sujar(seletor), 120);
    }
    function sujar(seletor) {
        if (tintaAtual) return;
        const alvo = document.querySelector(seletor || '.cruz');
        if (!alvo) return;
        const r = alvo.getBoundingClientRect();
        const canvas = document.createElement('canvas');
        canvas.className = 'tinta';
        const esc = window.devicePixelRatio || 1;
        canvas.width = Math.round(r.width * esc); canvas.height = Math.round(r.height * esc);
        alvo.appendChild(canvas);
        const g = canvas.getContext('2d');
        g.scale(esc, esc);
        const cor = ['#1a0633', '#2b0b52', '#12002a'];
        const gotas = [];
        // manchas grandes + respingos
        // espalha as manchas numa grade para cobrir quase todas as respostas
        const lugares = [];
        for (let cx = 0; cx < 4; cx++) for (let cy = 0; cy < 3; cy++) lugares.push([(cx + .5) / 4, (cy + .5) / 3]);
        for (let i = 0; i < lugares.length; i++) {
            const x = r.width * (lugares[i][0] + (Math.random() - .5) * .12), y = r.height * (lugares[i][1] + (Math.random() - .5) * .15);
            const raio = Math.max(r.width / 8, r.height / 5) * (0.85 + Math.random() * 0.35);
            g.fillStyle = cor[i % cor.length];
            g.beginPath();
            for (let a = 0; a <= Math.PI * 2 + 0.01; a += Math.PI / 9) {
                const rr = raio * (0.75 + Math.random() * 0.45);
                const px = x + Math.cos(a) * rr, py = y + Math.sin(a) * rr;
                a === 0 ? g.moveTo(px, py) : g.lineTo(px, py);
            }
            g.closePath(); g.fill();
            for (let k = 0; k < 6; k++) {
                g.beginPath();
                g.arc(x + (Math.random() - 0.5) * raio * 3, y + (Math.random() - 0.5) * raio * 3, 3 + Math.random() * 9, 0, Math.PI * 2);
                g.fill();
            }
            if (i % 2 === 0) gotas.push({ x: x + (Math.random() - 0.5) * raio, y: y + raio * 0.6, l: 4 + Math.random() * 5, c: cor[i % cor.length] });
        }
        // escorre
        const escorrer = setInterval(() => {
            for (const d of gotas) {
                if (d.y > r.height) continue;
                g.fillStyle = d.c;
                g.beginPath(); g.arc(d.x, d.y, d.l, 0, Math.PI * 2); g.fill();
                g.fillRect(d.x - d.l, d.y - 6, d.l * 2, 6);
                d.y += 1.2 + Math.random(); d.l = Math.max(2, d.l - 0.02);
            }
        }, 60);
        // limpa por onde o ponteiro passa
        const esfregar = e => {
            const b = alvo.getBoundingClientRect();
            const x = e.clientX - b.left, y = e.clientY - b.top;
            g.save();
            g.globalCompositeOperation = 'destination-out';
            g.beginPath(); g.arc(x, y, e.pointerType === 'touch' ? 34 : 26, 0, Math.PI * 2); g.fill();
            g.restore();
        };
        alvo.addEventListener('pointermove', esfregar);
        tocar('squeak');
        tintaAtual = { canvas, alvo, escorrer, esfregar };
    }

    return { tinta, limparTinta, cenaBatata, cenaRoubo, cenaEliminacao, objetoSvg, objetos: Object.keys(OBJETOS), tocar, tocarItens, narrar, narrarDepois, calar, vozes, definirVoz, vozIA, definirVozIA, definirVelocidade, testarVoz, velocidade: () => velocidade, volumeNarrador: () => volumeNarrador, definirVolumeNarrador, confete, vibrar, flip, configurar, ouvirTeclas, pararTeclas, avisarSeBloqueado, compartilhar };
})();
