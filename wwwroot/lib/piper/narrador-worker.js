// Gera a fala do narrador com a voz neural Piper, fora da thread da tela
// (assim o cronômetro e as animações não travam enquanto a voz é calculada).
import { TtsSession } from './piper-tts-web.js';

let sessao = null;

self.onmessage = async ({ data }) => {
    if (data.tipo === 'preparar') {
        try {
            sessao = await TtsSession.create({
                voiceId: data.voz,
                wasmPaths: data.caminhos,
                progress: p => self.postMessage({ tipo: 'progresso', url: p.url, loaded: p.loaded, total: p.total }),
            });
            self.postMessage({ tipo: 'pronta' });
        } catch (e) {
            self.postMessage({ tipo: 'erro', mensagem: String(e?.message || e) });
        }
    } else if (data.tipo === 'falar') {
        try {
            const wav = await sessao.predict(data.texto);
            self.postMessage({ tipo: 'audio', id: data.id, wav });
        } catch (e) {
            self.postMessage({ tipo: 'falhou', id: data.id, mensagem: String(e?.message || e) });
        }
    }
};
