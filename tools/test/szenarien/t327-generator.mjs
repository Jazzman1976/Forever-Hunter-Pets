// #327: tools/build-data.mjs. Welche Familie eine Fähigkeit aus Zähmungen bekommt und wie lange ein Nein in
// unter-schwelle.json gilt. Gebaut wird aus einer Kopie von tools/eigene/ in einem Ordner auf Zeit, mit erfundenen
// Tieren (NPC-IDs ab 99000000); tools/data.json bleibt unberührt.
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const TOOLS = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const TIME = 1798000000;
const REPS = ['f3270001', 'f3270002', 'f3270003'];   // fremde Melder, jeder über einen eigenen Absender

// change(d): ändert die eingelesenen Dateien, d('name') liefert den Inhalt von name.json
function build(change) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'fhp-t327-'));
  try {
    const own = path.join(dir, 'eigene'), out = path.join(dir, 'data.json');
    fs.cpSync(path.join(TOOLS, 'eigene'), own, { recursive: true });
    const open = {};
    const d = (name, empty) => {
      const file = path.join(own, `${name}.json`);
      return (open[name] ??= fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, 'utf8')) : empty);
    };
    for (const r of REPS) d('melder-wege')[r] = [r];
    change(d);
    for (const [name, v] of Object.entries(open)) fs.writeFileSync(path.join(own, `${name}.json`), JSON.stringify(v));
    const run = spawnSync(process.execPath, [path.join(TOOLS, 'build-data.mjs'), '--neue-faehigkeiten', '--neue-zonen'],
      { encoding: 'utf8', env: { ...process.env, FHP_EIGENE: own, FHP_DATEN: out } });
    if (run.status !== 0) throw new Error(`build-data.mjs: ${run.stderr || run.error}`);
    return JSON.parse(fs.readFileSync(out, 'utf8'));
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

const SPELL = 1742;   // Ducken Rang 1, steht in der eigenen Erhebung
const sight = (d, npc, fam) => d('sichtungen').push({ npc, stufe: 20, einstufung: 0, familie: fam, sprache: 'deDE',
  name: `Prüftier ${npc}`, zeit: TIME, melder: REPS[0], tempo: 2 });
const tame = (d, npc, melder, zauber = [SPELL]) => d('beobachtungen').push({ npc, stufe: 20, zauber, tempo: 2, zeit: TIME, melder });

export default function run(ok) {
  // ---- Familien ----
  // Familien, die es im Spiel nicht gibt, damit neue echte Daten das Ergebnis nie ändern
  const F = { three: 9001, two: 9002, own: 9003, confirmed: 9004, one: 9005 };
  let data = build((d) => {
    let npc = 99000000;
    for (const [fam, reps] of [[F.three, REPS], [F.two, REPS.slice(0, 2)], [F.own, [d('eigene-melder')[0]]], [F.one, REPS.slice(0, 1)]]) {
      npc++;
      sight(d, npc, fam);
      for (const r of reps) tame(d, npc, r);
      d('unter-schwelle', {})[npc] = { name: 'Prüftier', aufnehmen: true, quelle: 'Prüfung', datum: '2026-12-29' };
    }
    d('familien-bestaetigt', []).push({ faehigkeit: 'Ducken', rang: SPELL, familie: F.confirmed, quelle: 'Prüfung', datum: '2026-12-29' });
  });
  const fams = data.abilities.find((a) => a.ranks.some((r) => r.id === SPELL)).families;
  ok(fams.includes(F.three), 'Rang der eigenen Erhebung: Familie ab 3 fremden Meldern');
  ok(!fams.includes(F.two) && !fams.includes(F.one), 'mit 1 oder 2 fremden Meldern noch nicht');
  ok(fams.includes(F.own), 'mit einer eigenen Zähmung sofort');
  ok(fams.includes(F.confirmed), 'vom Maintainer bestätigt');

  // ---- Nein in unter-schwelle.json ----
  const N = { no: 99000011, tamed: 99000012, lore: 99000013, loreFew: 99000014, open: 99000015, ownCell: 99000016 };
  data = build((d) => {
    for (const npc of Object.values(N)) {
      sight(d, npc, 1);
      d('zellen-fremd')[npc] = { 1429: Object.fromEntries(REPS.map((r) => [r, 'KK'])) };
      if (npc !== N.open) d('unter-schwelle', {})[npc] = { name: 'Prüftier', aufnehmen: false, quelle: 'Prüfung', datum: '2026-12-29' };
    }
    d('zellen')[N.ownCell] = { 1429: 'KK' };
    tame(d, N.tamed, REPS[0], []);
    for (const r of REPS) d('zaehmbar', []).push({ npc: N.lore, zaehmbar: true, zeit: TIME, melder: r });
    d('zaehmbar').push({ npc: N.loreFew, zaehmbar: true, zeit: TIME, melder: REPS[0] });
  });
  const has = (npc) => !!data.beasts[npc] && !!data.coords[npc], gone = (npc) => !data.beasts[npc] && !data.coords[npc];
  ok(has(N.open), 'ohne Entscheidung gilt ein Fundort von 3 Meldern');
  ok(gone(N.no), 'Nein gilt auch mit 3 Meldern für den Fundort, ohne Tier und ohne Fundort');
  ok(gone(N.ownCell), 'auch mit eigenem Fundort');
  ok(has(N.tamed), 'nach einer Zähmung gilt die Schwelle');
  ok(has(N.lore), 'ebenso, wenn Wildtierkunde es als zähmbar belegt');
  ok(gone(N.loreFew), 'eine einzelne fremde Angabe reicht dafür nicht');
}
