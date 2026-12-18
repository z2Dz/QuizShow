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

    function tocar(nome) {
        try { sons[nome]?.(); } catch { /* áudio indisponível */ }
    }

    // --------------------------------------------------------------- narrador
    // A qualidade depende das vozes instaladas no aparelho/navegador. As mais humanas são
    // as "Natural"/"Online" (Microsoft Edge) e as neurais/aprimoradas de Android e iPhone.
    const CHAVE_VOZ = 'quizshow.voz', CHAVE_VELOCIDADE = 'quizshow.velocidade';
    let voz = null;
    let velocidade = parseFloat(localStorage.getItem(CHAVE_VELOCIDADE)) || 1;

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
                + (idioma(v) === 'pt-pt' ? ' (Portugal)' : '') + (i === 0 ? ' ★' : ''),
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

    let falaAtual = 0, audioAtual = null;

    function pararAudio() {
        if (audioAtual) { audioAtual.pause(); audioAtual = null; }
    }

    async function falarIA(texto) {
        const minha = ++falaAtual;
        pararAudio();
        const wav = await sintetizar(texto);
        if (minha !== falaAtual) return;              // já veio outra fala (ou calar)
        if (!wav) { falarNavegador(texto); return; }  // deu errado: usa a voz do navegador
        const a = new Audio(URL.createObjectURL(wav));
        a.playbackRate = velocidade;
        a.preservesPitch = true;
        // passa o áudio por um medidor de volume para o bico acompanhar a fala
        let medidor = null;
        const c = audio();
        if (c && c.state === 'running') {
            try {
                const fonte = c.createMediaElementSource(a);
                medidor = c.createAnalyser();
                medidor.fftSize = 1024;
                fonte.connect(medidor);
                medidor.connect(c.destination);
            } catch { medidor = null; }
        }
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

    function narrar(texto) {
        if (!prefs.narrador || !texto) return;
        try { falar(texto); } catch { /* sem narrador */ }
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
        b.textContent = '🔊 Toque para ativar som e narrador';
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
            const teclas = ['ArrowUp', 'ArrowLeft', 'ArrowRight', 'ArrowDown', '1', '2', '3', '4'];
            if (!teclas.includes(e.key)) return;
            e.preventDefault();
            ref.invokeMethodAsync('Tecla', e.key).catch(() => { });
        };
        window.addEventListener('keydown', ouvinteTeclas);
    }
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

    return { tocar, narrar, calar, vozes, definirVoz, vozIA, definirVozIA, definirVelocidade, testarVoz, velocidade: () => velocidade, confete, vibrar, flip, configurar, ouvirTeclas, pararTeclas, avisarSeBloqueado, compartilhar };
})();
