// Relais de Powder : le point de rencontre des amis qui ne sont pas sur le même wifi. Chaque partie est une « salle » au code de six signes.
// Il fait passer les paquets sans les lire et ne garde rien des parties. Les adresses Internet des joueurs ne sont jamais montrées aux autres.
//   /ouvrir        celui qui invite : une salle neuve, il y est le numéro 1
//   /salle/CODE    un ami : numéros 2 et suivants
// Message reçu : [à qui (0 = tous), sauf qui (0 = personne), contenu…] ; message rendu : [de qui, contenu…].
// De qui = 0 : le relais lui-même. [0, 1, numéro, code en lettres] bienvenue ; [0, 2, numéro] quelqu'un est parti.
import { DurableObject } from "cloudflare:workers";
export { Neige } from "./neige.js";      // /neige : les traces de tous, gardées

const LETTRES = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
const MAX = 8;            // joueurs par salle
const TAILLE = 4096;      // octets par message
const DEBIT = 40;         // messages par seconde et par joueur (le jeu en envoie une dizaine)

export default {
  async fetch(req, env) {
    const u = new URL(req.url);
    if (u.pathname === "/neige" && !req.headers.get("Origin")) return env.NEIGE.get(env.NEIGE.idFromName("domaine")).fetch(req);
    if (req.headers.get("Upgrade") !== "websocket") return new Response(u.pathname === "/" ? "Powder : relais en marche\n" : "", { status: u.pathname === "/" ? 200 : 404 });
    if (req.headers.get("Origin")) return new Response("", { status: 403 });            // le jeu n'en envoie pas : aucune page web ne peut se servir du relais
    const salle = (c, hote) => env.SALLES.get(env.SALLES.idFromName(c)).fetch(new Request(`https://salle/?c=${c}&h=${hote}`, req));
    if (u.pathname === "/ouvrir") {
      for (let i = 0; i < 5; i++) {
        const c = Array.from(crypto.getRandomValues(new Uint8Array(6)), (v) => LETTRES[v & 31]).join("");
        const r = await salle(c, 1);
        if (r.status === 101) return r;
      }
      return new Response("", { status: 503 });
    }
    const m = u.pathname.match(/^\/salle\/([2-9A-HJ-NP-Z]{6})$/);
    return m ? salle(m[1], 0) : new Response("", { status: 404 });
  },
};

export class Salle extends DurableObject {
  jetons = new Map();

  // les numéros vivent dans les connexions elles-mêmes : la salle peut s'endormir (et ne rien coûter) sans perdre personne
  numero(ws) { return ws.deserializeAttachment()?.n ?? 0; }
  presents() { return this.ctx.getWebSockets().filter((w) => w.readyState === 1); }

  fetch(req) {
    const u = new URL(req.url), hote = u.searchParams.get("h") === "1", c = u.searchParams.get("c");
    const pris = this.presents().map((w) => this.numero(w));
    if (hote ? pris.length > 0 : !pris.includes(1)) return new Response("", { status: hote ? 409 : 404 });
    if (pris.length >= MAX) return new Response("", { status: 429 });
    const [client, ws] = Object.values(new WebSocketPair());
    let n = 1;
    if (!hote) { do n = 2 + Math.floor(Math.random() * 250); while (pris.includes(n)); }
    this.ctx.acceptWebSocket(ws);
    ws.serializeAttachment({ n });
    ws.send(new Uint8Array([0, 1, n, ...new TextEncoder().encode(c)]));
    return new Response(null, { status: 101, webSocket: client });
  }

  webSocketMessage(ws, m) {
    const n = this.numero(ws);
    if (!n || typeof m === "string" || m.byteLength < 3 || m.byteLength > TAILLE || !this.debit(n)) return ws.close(1008, "refus");
    const b = new Uint8Array(m), a = b[0], sauf = b[1], o = b.subarray(1);
    o[0] = n;                                                                            // le relais signe : personne ne parle pour un autre
    for (const w of this.presents()) {
      const k = this.numero(w);
      if (k !== n && (a === 0 ? k !== sauf : k === a)) try { w.send(o); } catch {}
    }
  }

  debit(n) {
    const t = Date.now(), j = this.jetons.get(n) ?? { q: DEBIT * 2, t };
    j.q = Math.min(DEBIT * 2, j.q + ((t - j.t) * DEBIT) / 1000) - 1; j.t = t;
    this.jetons.set(n, j);
    return j.q > 0;
  }

  webSocketClose(ws) { this.parti(ws); }
  webSocketError(ws) { this.parti(ws); }

  parti(ws) {
    const n = this.numero(ws);
    if (!n) return;
    ws.serializeAttachment({ n: 0 }); this.jetons.delete(n);
    try { ws.close(1000); } catch {}
    for (const w of this.presents()) {
      if (w === ws) continue;
      if (n === 1) { try { w.close(4000, "fini"); } catch {} }                            // sans celui qui invite, plus de partie
      else if (this.numero(w) === 1) try { w.send(new Uint8Array([0, 2, n])); } catch {}
    }
  }
}
