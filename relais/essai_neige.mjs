// node essai_neige.mjs http://127.0.0.1:8787 : traces gardées, doublons, secteur plein, envois refusés (relais lancé sur place : il écrit des traces dans les secteurs 1 et 2)
const u = process.argv[2] + "/neige"; let mal = 0;
const ok = (b, t) => { mal += !b; console.log("NEIGE", b ? "ok     " : "DÉFAUT ", t); };
const passage = (s, id, n, pas = 200) => { const b = new Uint8Array(14 + n * 14), d = new DataView(b.buffer); d.setUint16(0, s, true); d.setUint32(2, id, true); d.setUint16(10, n, true); for (let i = 0; i < n; i++) { d.setUint16(14 + i * 14, 1000 + (Math.floor((i * pas) / 60000) % 2 ? 60000 - ((i * pas) % 60000) : (i * pas) % 60000), true); d.setUint16(16 + i * 14, 5000, true); } return b; };
const colle = (...l) => new Uint8Array(l.flatMap((b) => [...b]));
const lis = async (s) => { const b = new Uint8Array(await (await fetch(u + "?s=" + s)).arrayBuffer()), d = new DataView(b.buffer), o = {}; for (let k = 0; k < b.length; ) { const l = d.getUint32(k + 2, true); o[d.getUint16(k, true)] = b.slice(k + 6, k + 6 + l); k += 6 + l; } return o; };
const poste = async (b) => (await fetch(u, { method: "POST", body: b })).status;
const base = Math.floor(Math.random() * 1e9) + 1;
ok((await poste(colle(passage(1, base, 50), passage(2, base + 1, 20)))) === 200, "deux passages acceptés");
let r = await lis("1,2,3"); ok(r[1].length >= 712 && r[2].length >= 292 && r[3].length === 0, "relus dans leurs secteurs");
const n = r[1].length; await poste(passage(1, base, 50)); r = await lis("1"); ok(r[1].length === n, "le même deux fois : un seul gardé");
ok((await poste(passage(1, base + 5, 50, 2000))) === 400, "points trop écartés : refusé"); ok((await poste(passage(3000, base + 6, 5))) === 400, "secteur inconnu : refusé"); ok((await poste(passage(1, base + 7, 50).slice(0, 300))) === 400, "coupé : refusé"); ok((await poste(new Uint8Array(70000))) === 413, "trop gros : refusé");
ok((await fetch(u + "?s=1", { headers: { Origin: "https://exemple.org" } })).status !== 200, "une page web : refusée");
for (let i = 0; i < 4; i++) await poste(colle(...Array.from({ length: 7 }, (_, j) => passage(1, base + 100 + i * 7 + j, 590))));
r = await lis("1"); const der = new DataView(r[1].buffer); let k = 0, dernier = 0; while (k < r[1].length) { dernier = der.getUint32(k, true); k += 12 + der.getUint16(k + 8, true) * 14; }
ok(r[1].length <= 96 * 1024 && r[1].length > 80 * 1024 && dernier === base + 127, "secteur plein : les plus récents restent (" + r[1].length + " octets)");
let refus = 0; for (let i = 0; i < 130; i++) refus += (await fetch(u + "?s=2")).status === 429; ok(refus > 0, "trop de demandes : freinées");
console.log("NEIGE bilan :", mal, "défaut(s)"); process.exit(mal ? 1 : 0);
