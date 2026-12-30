// #333: tools/build-data.mjs mit Kosten je Familie (tools/eigene/kosten-je-familie.json). Aufbau wie t328-generator.mjs:
// Kopie von tools/eigene/ in einem Ordner auf Zeit, erfundene Zauber (ab 99300000), Familien (ab 9301) und Melder. Die drei
// Läufe hängen nicht voneinander ab und laufen gleichzeitig.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const TOOLS = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const SEEN = '2026-12-20', DAY = '2026-12-23', TIME = 1798000000;
const REPS = Array.from({ length: 4 }, (_, i) => `f333000${i + 1}`);   // jeder über einen eigenen Absender

async function build(change) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'fhp-t333-'));
  try {
    const own = path.join(dir, 'eigene'), out = path.join(dir, 'data.json');
    fs.cpSync(path.join(TOOLS, 'eigene'), own, { recursive: true });
    const open = {};
    const d = (name) => (open[name] ??= JSON.parse(fs.readFileSync(path.join(own, `${name}.json`), 'utf8')));
    for (const r of REPS) d('melder-wege')[r] = [r];
    change(d);
    for (const [name, v] of Object.entries(open)) fs.writeFileSync(path.join(own, `${name}.json`), JSON.stringify(v));
    const run = spawn(process.execPath, [path.join(TOOLS, 'build-data.mjs'), '--neue-faehigkeiten', '--neue-zonen'],
      { env: { ...process.env, FHP_EIGENE: own, FHP_DATEN: out } });
    let text = '', err = '';
    run.stdout.setEncoding('utf8').on('data', (x) => { text += x; });
    run.stderr.setEncoding('utf8').on('data', (x) => { err += x; });
    const status = await new Promise((done, fail) => run.on('close', done).on('error', fail));
    return { status, text, err, data: status === 0 ? JSON.parse(fs.readFileSync(out, 'utf8')) : null };
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

const P = { r1: 99300001, r2: 99300002 }, F = { free: 9301, back: 9302, few: 9303 };
const rank = (d, id, rang, petStufe) => {
  d('erhebung').raenge[id] = { name: { deDE: 'Prüfspurt' }, rang, icon: 1, petStufe, datum: DAY };
};
const list = (d, fam, zeilen, datum = DAY) => (d('erhebung').listen[fam] ??= []).push({ zeit: TIME, datum, zeilen });
const price = (d, familie, more = {}) => d('kosten-je-familie').push(
  { faehigkeit: 'Prüfspurt', rang: P.r1, familie, tp: 0, quelle: 'Prüfung', datum: SEEN, ...more });
const base = (d) => {
  rank(d, P.r1, 1, 10); rank(d, P.r2, 2, 20);
  list(d, 1, { [P.r1]: 'available/15', [P.r2]: 'available/20' });
};

export default async function run(ok) {
  const [good, bad, high] = await Promise.all([
    build((d) => {
      base(d);
      for (const fam of Object.values(F)) price(d, fam);
      // Rang 1 kostenlos gelernt, Rang 2 für volle 20: daraus dürfen keine 35 werden
      list(d, F.free, { [P.r1]: 'used/0', [P.r2]: 'available/20' });
      const read = (melder, familie, zeilen, datum = DAY) => d('erhebung-fremd').push(
        { familie, zeit: TIME, datum, melder, zeilen, stufen: { [P.r1]: 10 } });
      for (const r of REPS.slice(0, 3)) read(r, F.back, { [P.r1]: 'available/15' });
      for (const r of REPS.slice(0, 2)) read(r, F.few, { [P.r1]: 'available/15' });
      for (const r of REPS) read(r, F.free, { [P.r1]: 'available/15' }, SEEN);   // nicht neuer als die Ausnahme
    }),
    build((d) => { base(d); price(d, F.free, { quelle: '' }); price(d, F.back, { rang: 99300099 }); }),
    build((d) => { base(d); price(d, F.free, { tp: 15 }); }),
  ]);

  ok(good.status === 0, `Lauf mit Ausnahmen: ${good.err}`);
  const a = good.data.abilities.find((x) => x.ranks.some((r) => r.id === P.r1));
  const [r1, r2] = a.ranks;
  ok(r1.tp === 15, `Normalpreis bleibt: ${r1.tp}`);
  ok(r2.tp === 20, `Rang 2 über dem kostenlosen Rang 1: ${r2.tp}`);
  ok(r1.tpFam[F.free][0] === 0 && r1.tpFam[F.free][1] === Date.parse('2026-12-21') / 1000, 'Ausnahme mit dem Ende des Tages');
  ok(r2.tpFam === undefined, 'Rang ohne Ausnahme ohne Feld');
  ok(Object.values(F).every((f) => a.families.includes(f)), 'eine Ausnahme belegt die Familie');
  const outdated = good.text.split('\n').filter((l) => l.includes('Kosten je Familie überholt') && l.includes(`(${P.r1})`));
  ok(outdated.length === 1 && outdated[0].includes(`Familie ${F.back} `) && outdated[0].includes('3 Melder'),
    `überholt erst ab 3 Meldern und nur durch neuere Lesungen: ${outdated.join(' | ')}`);
  ok(good.text.includes(`(${P.r1}): TP 15 statt 0`), '15 TP bei einer Ausnahme stehen unter „Abweichende Lesungen“');
  ok(!good.text.includes(`(${P.r1}): TP 0 statt`), '0 TP dort nicht');

  ok(bad.status !== 0 && bad.err.includes('ohne Quelle oder Datum') && bad.err.includes('Rang gehört zu keiner Fähigkeit'),
    'Abbruch ohne Quelle und bei unbekanntem Rang');
  ok(high.status !== 0 && high.err.includes('liegen nicht unter dem Normalpreis'), 'Abbruch, wenn der Preis nicht unter dem normalen liegt');
}
