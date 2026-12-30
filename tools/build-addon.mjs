// Baut aus tools/data.json die Datendatei des Addons: Data/Data.lua
// Aufruf: node tools/build-addon.mjs   (vorher node tools/build-data.mjs, wenn sich Daten geändert haben)
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const OUT = path.join(ROOT, 'Data', 'Data.lua');
const D = JSON.parse(fs.readFileSync(path.join(ROOT, 'tools', 'data.json'), 'utf8'));

// ---- Lua schreiben ----
const str = (s) => `"${String(s).replace(/\\/g, '\\\\').replace(/"/g, '\\"').replace(/\r?\n/g, '\\n')}"`;
const val = (v) => (typeof v === 'string' ? str(v) : Array.isArray(v) ? `{ ${v.map(val).join(', ')} }` : String(v));
// Felder mit null, undefined oder leerem Text fallen weg – in Lua ist ein fehlendes Feld ohnehin nil
const rec = (o) => `{ ${Object.entries(o).filter(([, v]) => v != null && v !== '').map(([k, v]) => `${k} = ${val(v)}`).join(', ')} }`;
const byNum = (o) => Object.keys(o).map(Number).sort((a, b) => a - b);

const lines = [
  '-- Automatisch erzeugt von tools/build-addon.mjs aus tools/data.json – nicht von Hand bearbeiten.',
  '-- Selbst im Spiel erhobene Daten (tools/eigene/). Namen, Texte und Icons liefert der Client;',
  '-- sie gehören Blizzard Entertainment – siehe NOTICE.md.',
  'local _, ns = ...',
  'ns.Data = {',
  `  generatedAt = ${str(D.generatedAt)},`,
];

lines.push('  families = {');
for (const id of byNum(D.families)) lines.push(`    [${id}] = ${rec(D.families[id])},`);
lines.push('  },');

// Zonen sind uiMapIDs: die Karte, auf der ein Fundort erfasst wurde. Ihren Namen nennt der Client.
const zones = new Set();
for (const id of Object.keys(D.coords)) for (const z of Object.keys(D.coords[id])) zones.add(+z);
lines.push('  zones = {');
// Instanzen (#231) sind Zonen ab 1000000 + Instanz-ID; ihr Typ (2 Dungeon, 3 Schlachtzug) zählt beim Aufwand.
const INSTANCE_BASE = 1000000;
const INST = { party: 2, raid: 3 };
for (const z of [...zones].sort((a, b) => a - b)) {
  const typ = z > INSTANCE_BASE ? (D.instances || {})[z - INSTANCE_BASE]?.typ : null;
  lines.push(`    [${z}] = { map = ${z}${INST[typ] ? `, inst = ${INST[typ]}` : ''} },`);
}
lines.push('  },');

lines.push('  beasts = {');
for (const id of byNum(D.beasts)) {
  const b = D.beasts[id];
  const zs = byNum(D.coords[id] || {});
  // open (#306): weder gezähmt noch nach Wildtierkunde zähmbar, nur dann true
  // disp: Skin-Nummer (displayID, #289), eine Zahl bei einem Skin, eine Liste bei mehreren; ns.BeastSkins liest beides
  const disp = b.disp?.length ? (b.disp.length === 1 ? b.disp[0] : b.disp) : null;
  lines.push(`    [${id}] = ${rec({ de: b.de, en: b.en, fam: b.fam, min: b.min, max: b.max, cls: b.cls, open: b.open, disp, zones: zs })},`);
}
lines.push('  },');

// Fundorte: je Punkt sechs Ziffern (x und y in Promille der Karte). Das Addon packt sie erst aus,
// wenn eine Karte aufgeht.
const pad = (n) => String(Math.max(0, Math.min(999, n))).padStart(3, '0');
let points = 0;
lines.push('  coords = {');
for (const id of byNum(D.coords)) {
  const zs = byNum(D.coords[id]).map((z) => {
    points += D.coords[id][z].length / 2;
    return `[${z}] = "${D.coords[id][z].map(pad).join('')}"`;
  });
  lines.push(`    [${id}] = { ${zs.join(', ')} },`);
}
lines.push('  },');

lines.push('  abilities = {');
for (const a of D.abilities) {
  lines.push('    {');
  lines.push(`      ${rec({ de: a.de, en: a.en, icon: a.icon, kind: a.kind, source: a.source, speed: a.speed })
    .slice(2, -2)},`);
  lines.push(`      families = ${val(a.families)},`);
  lines.push('      ranks = {');
  for (const r of a.ranks) {
    // tpFam (#333): Familien-ID → { TP, gesehen bis }, Ausnahmen vom Normalpreis tp; ns.RankPrice in Core/Index.lua
    const fams = byNum(r.tpFam || {}).map((f) => `[${f}] = ${val(r.tpFam[f])}`);
    const line = rec({ id: r.id, rank: r.rank, level: r.level, tp: r.tp });
    lines.push(`        ${fams.length ? `${line.slice(0, -2)}, tpFam = { ${fams.join(', ')} } }` : line},`);
  }
  lines.push('      },');
  // { NPC-ID, Rang } für belegt, { NPC-ID, Rang, 2 } unsicher
  lines.push(`      teach = { ${a.teach.map((t) => `{ ${t.id}, ${t.rank}${t.conf > 1 ? `, ${t.conf}` : ''} }`).join(', ')} },`);
  lines.push('    },');
}
lines.push('  },');

// Sperrliste (#90, Core/Sightings.lua): je NPC true (überall gesperrt) oder eine Liste von Bedingungen
// { maps = { [uiMapID] = true }, min, max }
const blocks = new Map();
for (const e of D.nichtZaehmbar || []) {
  const l = blocks.get(e.npc) ?? blocks.set(e.npc, []).get(e.npc);
  l.push(e.karten == null && e.stufen == null ? true
    : `{ ${[e.karten ? `maps = { ${e.karten.map((m) => `[${m}] = true`).join(', ')} }` : null,
      e.stufen ? `min = ${e.stufen.min}, max = ${e.stufen.max ?? e.stufen.min}` : null].filter(Boolean).join(', ')} }`);
}
lines.push('  notTameable = {');
for (const [npc, l] of [...blocks].sort(([a], [b]) => a - b)) {
  lines.push(`    [${npc}] = ${l.includes(true) ? 'true' : `{ ${l.join(', ')} }`},`);
}
lines.push('  },');
// gleiches Aussehen (#185): Skin-Nummer → Haupt-Nummer, ns.SkinMain in Core/Index.lua
const same = Object.entries(D.sameSkin || {}).sort(([a], [b]) => a - b);
lines.push(`  sameSkin = {${same.length ? '' : ' },'}`);
for (let i = 0; i < same.length; i += 8) {
  lines.push('    ' + same.slice(i, i + 8).map(([d, m]) => `[${d}] = ${m},`).join(' '));
}
if (same.length) lines.push('  },');
// Kameraabstand der Trophäenwand (#298): Familien-ID bzw. Skin-Nummer → Abstand, ns.SkinCamDist in Core/Trophies.lua
for (const [key, tbl] of [['camFam', D.camFam], ['camSkin', D.camSkin]]) {
  const e = Object.entries(tbl || {}).sort(([a], [b]) => a - b);
  lines.push(`  ${key} = {${e.length ? '' : ' },'}`);   // mit Komma: danach kommt noch ein Feld
  for (let i = 0; i < e.length; i += 8) lines.push('    ' + e.slice(i, i + 8).map(([k, v]) => `[${k}] = ${v},`).join(' '));
  if (e.length) lines.push('  },');
}
lines.push('}', '');

fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, lines.join('\n'));

const ranks = D.abilities.reduce((s, a) => s + a.ranks.length, 0);
console.log(`Fertig: ${D.abilities.length} Fähigkeiten, ${ranks} Ränge, ${Object.keys(D.families).length} Familien, `
  + `${Object.keys(D.beasts).length} Tiere, ${points} Fundorte auf ${zones.size} Karten → ${path.relative(ROOT, OUT)} `
  + `(${Math.round(fs.statSync(OUT).size / 1024)} KB)`);
