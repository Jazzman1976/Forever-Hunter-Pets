// #328: tools/build-data.mjs mit fremden Lesungen der Wildtierausbildung. Neue Familien zählen zusammen mit Zähmungen,
// bei den TP gilt der höchste Preis, und abweichende Lesungen stehen in einer Liste. Aufbau wie t327-generator.mjs:
// Kopie von tools/eigene/ in einem Ordner auf Zeit, erfundene Zauber (ab 99100000), Familien (ab 9101) und Melder.
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const TOOLS = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const TIME = 1798000000, DAY = '2026-12-23';
const REPS = Array.from({ length: 7 }, (_, i) => `f328000${i + 1}`);   // jeder über einen eigenen Absender

function build(change) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'fhp-t328-'));
  try {
    const own = path.join(dir, 'eigene'), out = path.join(dir, 'data.json');
    fs.cpSync(path.join(TOOLS, 'eigene'), own, { recursive: true });
    const open = {};
    const d = (name) => (open[name] ??= JSON.parse(fs.readFileSync(path.join(own, `${name}.json`), 'utf8')));
    for (const r of REPS) d('melder-wege')[r] = [r];
    change(d);
    for (const [name, v] of Object.entries(open)) fs.writeFileSync(path.join(own, `${name}.json`), JSON.stringify(v));
    const run = spawnSync(process.execPath, [path.join(TOOLS, 'build-data.mjs'), '--neue-faehigkeiten', '--neue-zonen'],
      { encoding: 'utf8', env: { ...process.env, FHP_EIGENE: own, FHP_DATEN: out } });
    if (run.status !== 0) throw new Error(`build-data.mjs: ${run.stderr || run.error}`);
    return { data: JSON.parse(fs.readFileSync(out, 'utf8')), text: run.stdout };
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

const SPELL = 1742, SPELL_LEVEL = 5;   // Ducken Rang 1, steht in der eigenen Erhebung (8 TP)
const reading = (d, melder, familie, zeilen, stufen, datum = DAY) =>
  d('erhebung-fremd').push({ familie, zeit: TIME, datum, melder, zeilen, stufen });
const rank = (d, id, name, rang, petStufe = 10) => {
  d('erhebung').raenge[id] = { name: { deDE: name }, rang, icon: 1, petStufe, datum: DAY };
};
const list = (d, fam, zeilen) => (d('erhebung').listen[fam] ??= []).push({ zeit: TIME, datum: DAY, zeilen });

export default function run(ok) {
  const F = { three: 9101, two: 9102, mixed: 9103, same: 9104, level: 9105 };
  const P = { zero: 99100001, zeroFree: 99100002, two: 99100003, dev1: 99100004, dev2: 99100005, few: 99100006 };
  const { data, text } = build((d) => {
    // ---- Familien ----
    const duck = { [SPELL]: 'available/8' }, lvl = { [SPELL]: SPELL_LEVEL };
    for (const r of REPS.slice(0, 3)) reading(d, r, F.three, duck, lvl);
    for (const r of REPS.slice(0, 2)) reading(d, r, F.two, duck, lvl);
    for (const r of REPS.slice(0, 2)) for (const f of [F.mixed, F.same]) reading(d, r, f, duck, lvl);
    for (const r of REPS.slice(0, 3)) reading(d, r, F.level, duck, { [SPELL]: SPELL_LEVEL + 1 });
    for (const [npc, fam, melder] of [[99000101, F.mixed, REPS[2]], [99000102, F.same, REPS[1]]]) {
      d('sichtungen').push({ npc, stufe: 20, einstufung: 0, familie: fam, sprache: 'deDE', name: `Prüftier ${npc}`, zeit: TIME, melder, tempo: 2 });
      d('beobachtungen').push({ npc, stufe: 20, zauber: [SPELL], tempo: 2, zeit: TIME, melder });
      d('unter-schwelle')[npc] = { name: 'Prüftier', aufnehmen: true, quelle: 'Prüfung', datum: DAY };
    }
    // ---- Preise ----
    // 0 TP aus eigenen Lesungen zweier Familien, einmal mit, einmal ohne fremden Preis
    rank(d, P.zero, 'Prüfbiss', 1); rank(d, P.zeroFree, 'Prüfruf', 1);
    for (const fam of [1, 2]) list(d, fam, { [P.zero]: 'available/0', [P.zeroFree]: 'available/0' });
    for (const r of REPS.slice(0, 3)) reading(d, r, 1, { [P.zero]: 'available/7' }, { [P.zero]: 10 });
    for (const r of REPS.slice(0, 2)) reading(d, r, 1, { [P.zeroFree]: 'available/7' }, { [P.zeroFree]: 10 });
    // zwei fremde Preise: 4 Melder sahen 5 TP, 3 sahen 9
    rank(d, P.two, 'Prüfhieb', 1);
    list(d, 1, { [P.two]: 'available/0' });
    REPS.forEach((r, i) => reading(d, r, 1, { [P.two]: i < 4 ? 'available/5' : 'available/9' }, { [P.two]: 10 }));
    // ---- Abweichungen ----
    // Rang 1 kostet 3, Rang 2 kostet 10: 7 ist der Aufpreis, 4 nicht
    rank(d, P.dev1, 'Prüfsprung', 1); rank(d, P.dev2, 'Prüfsprung', 2, 20); rank(d, P.few, 'Prüfblick', 1);
    list(d, 1, { [P.dev1]: 'available/3', [P.dev2]: 'available/10', [P.few]: 'available/6' });
    list(d, 2, { [P.dev1]: 'available/2' });
    const l2 = { [P.dev2]: 20 };
    for (const r of REPS.slice(0, 3)) reading(d, r, 1, { [P.dev2]: 'available/7' }, l2);
    REPS.slice(3, 6).forEach((r, i) => reading(d, r, i ? 1 : 2, { [P.dev2]: 'available/4' }, l2, i ? DAY : '2026-12-20'));
    for (const r of REPS.slice(0, 2)) reading(d, r, 1, { [P.few]: 'available/1' }, { [P.few]: 10 });
  });

  const duck = data.abilities.find((a) => a.ranks.some((r) => r.id === SPELL));
  ok(duck.families.includes(F.three), 'neue Familie ab 3 fremden Lesungen');
  ok(!duck.families.includes(F.two), 'mit 2 noch nicht');
  ok(duck.families.includes(F.mixed), '2 Lesungen und 1 Zähmung von drei Spielern zählen zusammen');
  ok(!duck.families.includes(F.same), 'Lesung und Zähmung desselben Spielers zählen einmal');
  ok(!duck.families.includes(F.level), 'eine andere Pet-Stufe belegt keine Familie');
  const section = (head) => {
    const lines = text.split('\n'), at = lines.findIndex((l) => l.startsWith(head)), out = [];
    for (let i = at + 1; at >= 0 && i < lines.length && lines[i].startsWith('  '); i++) out.push(lines[i].trim());
    return out;
  };
  const fresh = section('Neue Familien gegenüber Git');
  ok(fresh.some((l) => l.includes(`Familie ${F.three} (3 Melder)`)), 'Ausgabe: neue Familie mit Zahl der Melder');
  ok(!fresh.some((l) => l.includes(`Familie ${F.two} `)), 'eine wartende steht nicht bei den neuen');
  ok(section('Wartende Familien').some((l) => l.includes(`Familie ${F.two} (2 Melder)`)), 'Ausgabe: wartende Familie');

  const tp = (id) => data.abilities.flatMap((a) => a.ranks).find((r) => r.id === id).tp;
  ok(tp(P.zero) === 7, '0 TP aus zwei eigenen Familien weicht einem fremden Preis ab 3 Meldern: ' + tp(P.zero));
  ok(tp(P.zeroFree) === 0, 'mit nur 2 Meldern bleibt die 0');
  ok(tp(P.two) === 9, 'zwei fremde Preise ab 3 Meldern: der höchste gilt: ' + tp(P.two));
  ok(tp(P.dev1) === 3 && tp(P.dev2) === 10, 'Abweichungen ändern keinen Preis');

  const dev = section('Abweichende Lesungen');
  ok(dev.some((l) => l.includes(`(${P.dev2}): TP 4 statt 10`) && l.includes('(1 Melder)') && l.includes('(2 Melder)')
    && l.includes('2026-12-20 bis 2026-12-23')), 'Abweichung ab 3 Meldern über alle Familien, mit Zeitraum');
  ok(dev.some((l) => l.includes(`(${P.dev1}): TP 2 statt 3`) && l.includes('eigene Lesung')), 'eigene Abweichung sofort');
  ok(!dev.some((l) => l.includes(`(${P.dev2}): TP 7`)), 'ein Aufpreis ist keine Abweichung');
  ok(!dev.some((l) => l.includes(`(${P.few})`)) && /weitere abweichende Angaben von weniger als 3 Meldern/.test(text),
    '2 Melder: nur als Zahl');
}
