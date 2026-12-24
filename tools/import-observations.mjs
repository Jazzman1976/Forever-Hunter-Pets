// Führt die Beobachtungen beim Zähmen aus den SavedVariables des Addons in tools/eigene/beobachtungen.json
// zusammen und merkt sich die Kürzel der eigenen Charaktere (myReps) in tools/eigene/eigene-melder.json.
// Dazu die Sichtungen beim Anvisieren (Core/Sightings.lua) nach tools/eigene/sichtungen.json, die
// Fundort-Zellen nach tools/eigene/zellen.json (eigene) und zellen-fremd.json (fremde, mit Melder), die Herkunft
// fremder Melder nach tools/eigene/melder-wege.json, die
// Erhebung der Fähigkeiten aus Wildtierausbildung, Tierausbilder und Zauberbuch (Core/Survey.lua)
// nach tools/eigene/erhebung.json und Name und Rang unbekannter Zauber aus fremden Zähmungen (Core/ForeignRanks.lua,
// #103) nach tools/eigene/fremde-raenge.json, die Skin-Nummern aus /fhp skins (Core/Skins.lua, #289) nach
// tools/eigene/aussehen.json, gleiches Aussehen (/fhp skins edit, ersetzt den Standard) nach tools/eigene/aussehen-gleich.json und Spezialisierung und Ernährung der Familien (Core/Trophies.lua, #292) nach
// tools/eigene/familien.json, und ob Wildtierkunde ein Tier als zähmbar zeigt (Core/Tameable.lua, #306), nach
// tools/eigene/zaehmbar.json.
// Eingelesen werden nur die eigenen SavedVariables (#104): Darin steht, was man selbst gesehen hat, und alles, was
// andere im Spiel geteilt haben. Fremde Daten kommen über die Kanäle im Addon herein, nicht als fremde Datei.
// Aufruf: node tools/import-observations.mjs [Schalter] <Pfad> [<Pfad> …]
//   Ein Pfad ist eine Forever-Hunter-Pets.lua (früher ForeverHunterPets.lua) oder ein Ordner, unter dem sie
//   gesucht wird (etwa der WoW-Ordner).
// Gespeichert werden keine Namen: Beobachtungen tragen ein Kürzel; eine ohne Kürzel ist unbrauchbar (#62).
// Welche Kontoordner eigene sind, steht privat in .ignore/eigene-konten.json, nicht im Repo (#62).
// Fremde Einträge werden entschärft, bevor sie ins öffentliche Repo kommen (#48): Das Kürzel ist ein ungesalzener
// Hash des Charakternamens und ließe sich mit einer Namensliste zurückrechnen. Es wird deshalb mit einem geheimen
// Salz neu gehasht (pseudo), und die Zeit gilt nur auf den Tag (dayStart). Eigene Kürzel bleiben, wie sie sind.
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseSavedVariables } from './lua-table.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const OUT = path.join(HERE, 'eigene', 'beobachtungen.json');
const OWN_OUT = path.join(HERE, 'eigene', 'eigene-melder.json');
const SURVEY_OUT = path.join(HERE, 'eigene', 'erhebung.json');
const SURVEY_VERSION = 10; // wie VERSION in Core/Survey.lua; Version 4 und 9 können Jägerzauber enthalten (#16, #34), 5 bis 8 falsche Tierausbilder-Angaben (#32)
const SIGHT_OUT = path.join(HERE, 'eigene', 'sichtungen.json');
const CELLS_OUT = path.join(HERE, 'eigene', 'zellen.json');
const FOREIGN_CELLS_OUT = path.join(HERE, 'eigene', 'zellen-fremd.json');
const WAYS_OUT = path.join(HERE, 'eigene', 'melder-wege.json');
const INSTANCES_OUT = path.join(HERE, 'eigene', 'instanzen.json');
const NAMES_OUT = path.join(HERE, 'eigene', 'namen.json');
const SKINS_OUT = path.join(HERE, 'eigene', 'aussehen.json');
const SAME_OUT = path.join(HERE, 'eigene', 'aussehen-gleich.json');
const FAMILIES_OUT = path.join(HERE, 'eigene', 'familien.json');
const CAM_OUT = path.join(HERE, 'eigene', 'kamera.json');
const TAMEABLE_OUT = path.join(HERE, 'eigene', 'zaehmbar.json');
// Namen der eigenen Kontoordner (#104, #62): privat wie das Salz, weil ein Hash des Namens sich zurückrechnen ließe
const ACCOUNTS_FILE = path.join(HERE, '..', '.ignore', 'eigene-konten.json');
const BLOCK_OUT = path.join(HERE, 'eigene', 'nicht-zaehmbar.json');
const FOREIGN_RANKS_OUT = path.join(HERE, 'eigene', 'fremde-raenge.json');
const MIN_TIME = 1788220800; // 01.09.2026, wie im Addon (Core/Comm.lua)
// Familien, die es nur bei Dämonen gibt, wie ns.DEMON_FAMILY in Core/Sightings.lua (#80): Solche Tiere sind nicht
// zähmbar. Ihre Sichtungen, Fundort-Zellen und Familien kommen nicht in die Daten, auch nicht aus dem Bestand.
const DEMON_FAMILY = new Set([15, 16, 17, 19, 23]);
const demons = new Set(); // NPC-IDs als Zeichenkette

// djb2, wie ns.ReporterHash im Addon
function hash(s) {
  let h = 5381;
  for (const ch of Buffer.from(s, 'utf8')) h = (h * 33 + ch) % 4294967296;
  return h.toString(16).padStart(8, '0');
}

// Schalter (vor dem Pfad). Ein unbekannter bricht ab, damit ein Tippfehler nicht als Pfad gilt.
// --ohne-tierausbilder: aus den SavedVariables weder das Kennzeichen „Tierausbilder“ noch Jägerstufe und Goldpreis
// übernehmen; was erhebung.json schon hat, bleibt. Für Dateien, in denen das Addon die Wildtierausbildung
// als Tierausbilder erhoben hat (#30: Pet-Stufen als Jägerstufe, TP als Preis).
// --neues-salz: fehlt das Salz, ein neues anlegen (#108), statt abzubrechen.
// --neues-konto: Dateien aus einem Kontoordner, der noch nicht als eigener bekannt ist, als eigene aufnehmen (#104).
const FLAGS = ['--ohne-tierausbilder', '--neues-salz', '--neues-konto'];
const USAGE = `Aufruf: node tools/import-observations.mjs [${FLAGS.join('] [')}] <SavedVariables-Datei oder WoW-Ordner> […]`;
const flags = process.argv.slice(2).filter((a) => a.startsWith('--'));
const args = process.argv.slice(2).filter((a) => !a.startsWith('--'));
for (const a of flags) {
  if (!FLAGS.includes(a)) { console.error(`Unbekannter Schalter: ${a}\n${USAGE}`); process.exit(1); }
}
const NO_TRAINER = flags.includes('--ohne-tierausbilder');
if (!args.length) { console.error(USAGE); process.exit(1); }

// Salz für fremde Kürzel: privat in .ignore/, nie im Repo. Geht es verloren, bekommen dieselben Melder beim
// nächsten Import neue Kürzel und zählen doppelt – deshalb sichern. Fehlt es, bricht der Import ab (#108):
// frischer Klon, Worktree oder anderer Rechner haben kein .ignore/, ein still neu angelegtes Salz fiele nicht auf.
const SALT_FILE = path.join(HERE, '..', '.ignore', 'melder-salz.txt');
if (!fs.existsSync(SALT_FILE)) {
  if (!flags.includes('--neues-salz')) {
    console.error(`Salz fehlt: ${SALT_FILE}\n` +
      'Die Datei aus der Sicherung dorthin legen. Ohne dasselbe Salz bekommen alle bekannten fremden Melder ' +
      'neue Kürzel und zählen doppelt. Nur wenn es wirklich verloren ist: --neues-salz.');
    process.exit(1);
  }
  fs.mkdirSync(path.dirname(SALT_FILE), { recursive: true });
  fs.writeFileSync(SALT_FILE, crypto.randomBytes(32).toString('hex') + '\n');
  console.log(`Neues Salz angelegt: ${SALT_FILE} – bitte sichern. Bekannte fremde Melder zählen ab jetzt doppelt.`);
}
const SALT = fs.readFileSync(SALT_FILE, 'utf8').trim();

function findFiles(p, depth = 0, out = []) {
  let st;
  try { st = fs.statSync(p); } catch { return out; }
  if (st.isFile()) {
    if (/^Forever-?Hunter-?Pets\.lua$/.test(path.basename(p)) && /SavedVariables/i.test(p)) out.push(p);
    return out;
  }
  if (!st.isDirectory() || depth > 8) return out;
  for (const e of fs.readdirSync(p)) {
    if (/^(Interface|Cache|Logs|Data|Errors|Screenshots)$/i.test(e)) continue;
    findFiles(path.join(p, e), depth + 1, out);
  }
  return out;
}

// Konto-Datei (nicht die je Charakter): …/WTF/Account/<Konto>/SavedVariables/ForeverHunterPets.lua
function accountOf(file) {
  const parts = file.split(/[\\/]/);
  const i = parts.findIndex((x) => /^account$/i.test(x));
  return i >= 0 ? parts[i + 1] : file;
}

function parseObs(text) {
  const m = text.match(/\["obs"\]\s*=\s*\{([^}]*)\}/);
  if (!m) return [];
  return [...m[1].matchAll(/"([^"]*)"/g)].map((x) => x[1]);
}

// Kürzel der eigenen Charaktere: ["myReps"] = { ["758ea066"] = true, … }
function parseMyReps(text) {
  const m = text.match(/\["myReps"\]\s*=\s*\{([^}]*)\}/);
  return m ? [...m[1].matchAll(/\["([0-9a-f]{8})"\]/g)].map((x) => x[1]) : [];
}

// Felder, die neuere Versionen hinten anhängen, werden übergangen (Protokollregel #12, #57).
function record(s) {
  const m = s.match(/^(\d+);(\d+);([\d,]*);([\d.]*);(\d*);([0-9a-f]*)(?:;.*)?$/);
  if (!m) return null;
  const r = {
    npc: +m[1], stufe: +m[2],
    zauber: m[3] ? m[3].split(',').map(Number) : [],
    tempo: m[4] ? +m[4] : null,
    zeit: m[5] ? +m[5] : null,
    melder: m[6],
  };
  if (r.stufe < 1 || r.stufe > 63 || !r.zeit || r.zeit < MIN_TIME) return null;
  if (r.tempo != null && (r.tempo < 0.5 || r.tempo > 4)) return null;
  if (!/^[0-9a-f]{8}$/.test(r.melder)) return null;
  return r;
}

const files = [...new Set(args.flatMap((a) => findFiles(path.resolve(a))))]
  .filter((f) => /[\\/]Account[\\/][^\\/]+[\\/]SavedVariables[\\/]/i.test(f));
if (!files.length) {
  console.error('Keine Forever-Hunter-Pets.lua unter WTF/Account/<Konto>/SavedVariables gefunden.');
  process.exit(1);
}

// Eigene Kürzel: Beobachtungen damit gelten im Generator schon mit einem Melder als belegt. Vor allem anderen
// aus allen Dateien gesammelt, damit pseudo() kein eigenes Kürzel salzt.
const own = new Set(fs.existsSync(OWN_OUT) ? JSON.parse(fs.readFileSync(OWN_OUT, 'utf8')) : []);
// Nur eigene Konten (#104): Eine Datei aus einem anderen Konto machte dessen Spieler zu eigenen Meldern: sofort
// belegt und nicht entschärft (#48). Die eigenen Kontoordner stehen in .ignore/eigene-konten.json (#62).
const kontoHash = (name) => hash('konto:' + name);
let accounts;
if (fs.existsSync(ACCOUNTS_FILE)) {
  accounts = new Set(JSON.parse(fs.readFileSync(ACCOUNTS_FILE, 'utf8')));
} else {
  // Einmalige Umstellung (#62): Bis dahin stand der Hash jedes eigenen Kontoordners in eigene-melder.json.
  accounts = new Set(files.map(accountOf).filter((a) => own.has(kontoHash(a))));
  console.log(`Umstellung (#62): ${accounts.size} eigene(r) Kontoordner nach ${ACCOUNTS_FILE}` +
    (accounts.size ? `: ${[...accounts].join(', ')}` : ''));
}
const foreign = files.filter((f) => !accounts.has(accountOf(f)));
if (foreign.length && !flags.includes('--neues-konto')) {
  console.error('Nicht aus einem eigenen Konto, Import abgebrochen:\n' + foreign.map((f) => '  ' + f).join('\n') +
    '\nEingelesen werden nur die eigenen SavedVariables. Ist es ein weiteres eigenes Konto: --neues-konto.');
  process.exit(1);
}
// Sicherung, bevor irgendetwas geschrieben wird: Was seit dem letzten Import nur in den SavedVariables steht, wäre bei
// einer kaputten Datei weg. Privat nach .ignore/sv-backup/<Datum>/, benannt nach Kontoordner und Zeitstempel der Datei;
// derselbe Stand wird nicht noch einmal kopiert.
const pad = (n) => String(n).padStart(2, '0');
const now = new Date();
const backupDir = path.join(HERE, '..', '.ignore', 'sv-backup', `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())}`);
fs.mkdirSync(backupDir, { recursive: true });
for (const f of files) {
  const stamp = fs.statSync(f).mtime.toISOString().replace(/[:.]/g, '-');
  const target = path.join(backupDir, `${accountOf(f)}_${stamp}.lua`);
  if (!fs.existsSync(target)) fs.copyFileSync(f, target);
}
console.log(`Sicherung: ${files.length} SavedVariables → ${path.relative(process.cwd(), backupDir)}`);
for (const f of files) accounts.add(accountOf(f));
fs.mkdirSync(path.dirname(ACCOUNTS_FILE), { recursive: true });
fs.writeFileSync(ACCOUNTS_FILE, JSON.stringify([...accounts].sort()) + '\n');
// Hashes der eigenen Kontoordner gehören nicht mehr in die öffentliche eigene-melder.json
for (const a of accounts) {
  if (own.delete(kontoHash(a))) console.log(`Konto-Hash von ${a} aus ${path.relative(process.cwd(), OWN_OUT)} entfernt`);
}
for (const f of files) {
  for (const rep of parseMyReps(fs.readFileSync(f, 'utf8'))) own.add(rep);
}
// fremdes Kürzel → gesalzenes (8 Hex-Zeichen wie bisher), eigenes bleibt
const pseudo = (rep) => own.has(rep) ? rep : crypto.createHmac('sha256', SALT).update(rep).digest('hex').slice(0, 8);
// Beginn des Tages (UTC), für die Zeit fremder Einträge
const dayStart = (t) => t - (t % 86400);
// Datum (UTC) einer Zeit, für Belege
const day = (t) => new Date(t * 1000).toISOString().slice(0, 10);
// fremden Eintrag entschärfen (Kürzel und Zeit), eigenen unverändert lassen
const mask = (r) => own.has(r.melder) ? r : { ...r, melder: pseudo(r.melder), zeit: dayStart(r.zeit) };

const old = fs.existsSync(OUT) ? JSON.parse(fs.readFileSync(OUT, 'utf8')) : [];
// Dieselbe Zähmung: gleiches Tier zur selben Sekunde. Fremde tragen
// nur den Tag; bei ihnen gilt nur der ganz gleiche Eintrag als derselbe, sonst fielen verschiedene Zähmungen
// am selben Tag zusammen.
const key = (r) => own.has(r.melder) ? `${r.npc}:${r.zeit}` : JSON.stringify(r);
const all = new Map(old.map((r) => [key(r), r]));
let read = 0, bad = 0;
for (const f of files) {
  const text = fs.readFileSync(f, 'utf8');
  for (const s of parseObs(text)) {
    read++;
    let r = record(s);
    if (!r) { bad++; continue; }
    r = mask(r);
    const had = all.get(key(r));
    if (!had) all.set(key(r), r);
  }
}
const list = [...all.values()].sort((x, y) => x.zeit - y.zeit || x.npc - y.npc);
// eine Beobachtung je Zeile: gut lesbare Diffs
fs.writeFileSync(OUT, '[\n' + list.map((r) => '  ' + JSON.stringify(r)).join(',\n') + '\n]\n');
fs.writeFileSync(OWN_OUT, JSON.stringify([...own].sort()) + '\n');
const reps = new Set(list.map((r) => r.melder));
console.log(`${files.length} Datei(en), ${read} Beobachtungen gelesen (${bad} unbrauchbar), ` +
  `${list.length - old.length} neu → ${list.length} in tools/eigene/beobachtungen.json von ${reps.size} Meldern ` +
  `(${own.size} eigene Kürzel)`);

// ---- Sperrliste (#90): Tooltip-Treffer (Core/Sightings.lua) → tools/eigene/nicht-zaehmbar.json ----
// ForeverHunterPetsDB.owned[npc] = { name, maps = { [uiMapID] = Zeit } }: ein Tier, dessen Tooltip einen Besitzer nannte
// (Begleiter eines NPCs). Je Tier und Karte ein Beleg; was die Liste schon sperrt, kommt nicht noch einmal hinein.
// Danach filtert die Liste Sichtungen und Zellen wie die Dämonen, auch aus dem Bestand: Zellen je Karte, Sichtungen
// (ohne Karte) nur bei Einträgen, die überall gelten. Gleiche Regel wie ns.Blocked im Addon und in build-data.mjs.
const blockList = fs.existsSync(BLOCK_OUT) ? JSON.parse(fs.readFileSync(BLOCK_OUT, 'utf8')) : [];
const blocked = (npc, map, level) => blockList.some((e) => e.npc === Number(npc)
  && (e.karten == null || (map != null && e.karten.includes(Number(map))))
  && (e.stufen == null || (level != null && level >= e.stufen.min && level <= (e.stufen.max ?? e.stufen.min))));
let blockNew = 0;
// Die Stammdaten dominieren (#124): Führen sie ein Tier auf einer Karte, wird es dort nicht gesperrt, gleiche Regel
// wie ns.Blocked im Addon. Die Karten eines Tiers sind die seiner Fundorte (wie zones in tools/build-addon.mjs).
const DATA_FILE = path.join(HERE, 'data.json');
const stamm = fs.existsSync(DATA_FILE) ? JSON.parse(fs.readFileSync(DATA_FILE, 'utf8')) : { beasts: {}, coords: {} };
const inData = (npc, map) => stamm.beasts?.[npc] != null && stamm.coords?.[npc]?.[map] != null;
let blockSkipped = 0;
// Ein Tier, das schon jemand gezähmt hat, gibt es auch wild: Der Treffer zählt nicht (#305, wie tamedOnce im Addon)
const tamedOnce = new Set(list.map((r) => r.npc));
let blockTamed = 0;
for (const f of files) {
  let owned;
  try {
    owned = parseSavedVariables(fs.readFileSync(f, 'utf8')).ForeverHunterPetsDB?.owned;
  } catch { continue; }
  for (const [npcRaw, o] of Object.entries(owned || {})) {
    const npc = Number(npcRaw);
    if (!Number.isInteger(npc) || npc < 1 || !o || typeof o.maps !== 'object') continue;
    for (const [mapRaw, t] of Object.entries(o.maps)) {
      const map = Number(mapRaw);
      if (!Number.isInteger(map) || map < 1 || typeof t !== 'number' || t < MIN_TIME || blocked(npc, map)) continue;
      if (inData(npc, map)) { blockSkipped++; continue; }
      if (tamedOnce.has(npc)) { blockTamed++; continue; }
      const datum = day(t);
      let e = blockList.find((x) => x.npc === npc && x.grund === 'besitzer' && x.karten && x.stufen == null);
      if (!e) {
        e = { npc, ...(typeof o.name === 'string' && o.name ? { name: o.name } : {}), karten: [], grund: 'besitzer',
          quelle: 'Tooltip nennt einen Besitzer (Begleiter eines NPCs), eigener Treffer im Spiel', datum };
        blockList.push(e);
      }
      e.karten = [...e.karten, map].sort((a, b) => a - b);
      if (datum < e.datum) e.datum = datum;
      blockNew++;
    }
  }
}
blockList.sort((x, y) => x.npc - y.npc);
fs.writeFileSync(BLOCK_OUT, '[\n' + blockList.map((e) => '  ' + JSON.stringify(e)).join(',\n') + '\n]\n');
console.log(`${blockNew} neue Karten nicht zähmbarer Tiere → tools/eigene/nicht-zaehmbar.json (${blockList.length} Einträge)`
  + (blockSkipped ? `, ${blockSkipped} übergangen: Tier steht auf der Karte in den Stammdaten` : '')
  + (blockTamed ? `, ${blockTamed} übergangen: Tier wurde schon gezähmt` : ''));

// ---- Sichtungen (Core/Sightings.lua) → tools/eigene/sichtungen.json ----
// „npc;stufe;einstufung;familie;sprache;name;zeit;melder[;tempo]“, je Tier, Stufe, Sprache und Melder eine
const sightKey = (r) => `${r.npc}:${r.stufe}:${r.sprache}:${r.melder}`;
const sightsOld = fs.existsSync(SIGHT_OUT) ? JSON.parse(fs.readFileSync(SIGHT_OUT, 'utf8')) : [];
const sightsAll = new Map(sightsOld.map((r) => [sightKey(r), r]));
let sightsRead = 0;
for (const f of files) {
  const m = fs.readFileSync(f, 'utf8').match(/\["sights"\]\s*=\s*\{([^}]*)\}/);
  for (const [, s] of m ? m[1].matchAll(/"((?:[^"\\]|\\.)*)"/g) : []) {
    const x = s.match(/^(\d+);(\d+);(\d);(\d+);([a-z]{2}[A-Z]{2});([^;|]+);(\d+);([0-9a-f]{8});?([\d.]*)(?:;.*)?$/);
    if (!x) continue;
    sightsRead++;
    let r = { npc: +x[1], stufe: +x[2], einstufung: +x[3], familie: +x[4], sprache: x[5], name: x[6].replace(/\\(.)/g, '$1'),
      zeit: +x[7], melder: x[8], ...(x[9] ? { tempo: +x[9] } : {}) };
    if (r.stufe < 1 || r.stufe > 63 || r.zeit < MIN_TIME) continue;
    r = mask(r);
    if (r.tempo != null && (r.tempo < 0.5 || r.tempo > 5)) delete r.tempo;
    // eine Sichtung mit Tempo ersetzt dieselbe ohne
    const had = sightsAll.get(sightKey(r));
    if (!had || (r.tempo != null && had.tempo == null)) sightsAll.set(sightKey(r), r);
  }
}
for (const [k, r] of sightsAll) if (DEMON_FAMILY.has(r.familie)) { demons.add(String(r.npc)); sightsAll.delete(k); }
for (const [k, r] of sightsAll) if (blocked(r.npc, null, r.stufe)) sightsAll.delete(k);
const sightList = [...sightsAll.values()].sort((x, y) => x.npc - y.npc || x.stufe - y.stufe || x.zeit - y.zeit);
fs.writeFileSync(SIGHT_OUT, '[\n' + sightList.map((r) => '  ' + JSON.stringify(r)).join(',\n') + '\n]\n');
console.log(`${sightsRead} Sichtungen gelesen, ${sightList.length - sightsOld.length} neu → ${sightList.length} in tools/eigene/sichtungen.json `
  + `(${new Set(sightList.map((r) => r.npc)).size} Tiere)`);

// ---- Eigene Fundort-Zellen (Core/Places.lua) → tools/eigene/zellen.json ----
// { npc: { uiMapID: "xyxy…" } }, zwei Zeichen je Zelle (Spalte, Zeile im Raster 50 × 50), aus
// ForeverHunterPetsDB.loc. Fremde (locIn) siehe unten.
const CELL_ALPHA = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmn';
const cellsOut = fs.existsSync(CELLS_OUT) ? JSON.parse(fs.readFileSync(CELLS_OUT, 'utf8')) : {};
let cellsNew = 0;
for (const f of files) {
  let loc;
  try {
    loc = parseSavedVariables(fs.readFileSync(f, 'utf8')).ForeverHunterPetsDB?.loc;
  } catch { continue; }
  for (const [npc, maps] of Object.entries(loc || {})) {
    for (const [map, cells] of Object.entries(maps || {})) {
      if (typeof cells !== 'string' || cells.length % 2 || [...cells].some((c) => !CELL_ALPHA.includes(c))) continue;
      const have = ((cellsOut[npc] ??= {})[map] ??= '');
      const set = new Set(have.match(/../g) || []);
      let add = '';
      for (const c of cells.match(/../g)) if (!set.has(c)) { set.add(c); add += c; }
      cellsOut[npc][map] = have + add;
      cellsNew += add.length / 2;
    }
  }
}
for (const npc of demons) delete cellsOut[npc];
for (const [npc, maps] of Object.entries(cellsOut)) {
  for (const map of Object.keys(maps)) if (blocked(npc, map)) delete maps[map];
  if (!Object.keys(maps).length) delete cellsOut[npc];
}
const sortedCells = Object.fromEntries(Object.entries(cellsOut).sort(([a], [b]) => a - b)
  .map(([npc, maps]) => [npc, Object.fromEntries(Object.entries(maps).sort(([a], [b]) => a - b))]));
fs.writeFileSync(CELLS_OUT, '{\n' + Object.entries(sortedCells).map(([npc, maps]) => `  ${JSON.stringify(npc)}: ${JSON.stringify(maps)}`).join(',\n') + '\n}\n');
console.log(`${cellsNew} neue eigene Fundort-Zellen → tools/eigene/zellen.json (${Object.keys(sortedCells).length} Tiere)`);

// ---- Fremde Fundort-Zellen (Core/Places.lua) → tools/eigene/zellen-fremd.json ----
// { npc: { uiMapID: { melder: "xyxy…" } } }, aus ForeverHunterPetsDB.locIn. Ältere Einträge ohne Melder
// (String je Karte oder Melder „-“) zählen nicht und werden übergangen. Ob eine Zelle ausgeliefert wird
// (ab 3 Meldern), entscheidet der Generator.
const foreignOut = fs.existsSync(FOREIGN_CELLS_OUT) ? JSON.parse(fs.readFileSync(FOREIGN_CELLS_OUT, 'utf8')) : {};
let foreignNew = 0;
for (const f of files) {
  let locIn;
  try {
    locIn = parseSavedVariables(fs.readFileSync(f, 'utf8')).ForeverHunterPetsDB?.locIn;
  } catch { continue; }
  for (const [npc, maps] of Object.entries(locIn || {})) {
    for (const [map, byRep] of Object.entries(maps || {})) {
      if (!byRep || typeof byRep !== 'object') continue;
      for (const [raw, cells] of Object.entries(byRep)) {
        if (!/^[0-9a-f]{8}$/.test(raw)) continue;
        if (typeof cells !== 'string' || cells.length % 2 || [...cells].some((c) => !CELL_ALPHA.includes(c))) continue;
        const rep = pseudo(raw);
        const have = (((foreignOut[npc] ??= {})[map] ??= {})[rep] ??= '');
        const set = new Set(have.match(/../g) || []);
        let add = '';
        for (const c of cells.match(/../g)) if (!set.has(c)) { set.add(c); add += c; }
        foreignOut[npc][map][rep] = have + add;
        foreignNew += add.length / 2;
      }
    }
  }
}
for (const npc of demons) delete foreignOut[npc];
for (const [npc, maps] of Object.entries(foreignOut)) {
  for (const map of Object.keys(maps)) if (blocked(npc, map)) delete maps[map];
  if (!Object.keys(maps).length) delete foreignOut[npc];
}
const sortedForeign = Object.fromEntries(Object.entries(foreignOut).sort(([a], [b]) => a - b)
  .map(([npc, maps]) => [npc, Object.fromEntries(Object.entries(maps).sort(([a], [b]) => a - b)
    .map(([map, byRep]) => [map, Object.fromEntries(Object.entries(byRep).sort(([a], [b]) => a.localeCompare(b)))]))]));
fs.writeFileSync(FOREIGN_CELLS_OUT, '{\n' + Object.entries(sortedForeign).map(([npc, maps]) => `  ${JSON.stringify(npc)}: ${JSON.stringify(maps)}`).join(',\n') + '\n}\n');
console.log(`${foreignNew} neue fremde Fundort-Zellen → tools/eigene/zellen-fremd.json (${Object.keys(sortedForeign).length} Tiere)`);

// ---- Typ der Instanzen (Core/Places.lua, #231) → tools/eigene/instanzen.json ----
// { Instanz-ID: { typ: "party" | "raid", quelle, datum } }, aus ForeverHunterPetsDB.instances, das das Addon beim
// Betreten einer Instanz füllt (GetInstanceInfo). Den Namen nennt der Client, er steht deshalb nicht hier. Vorhandene
// Einträge bleiben, auch Felder, die von Hand dazukamen; die Datei entsteht erst, wenn es eine Instanz gibt.
const instancesOut = fs.existsSync(INSTANCES_OUT) ? JSON.parse(fs.readFileSync(INSTANCES_OUT, 'utf8')) : {};
let instancesNew = 0;
for (const f of files) {
  let inst;
  try {
    inst = parseSavedVariables(fs.readFileSync(f, 'utf8')).ForeverHunterPetsDB?.instances;
  } catch { continue; }
  for (const [id, typ] of Object.entries(inst || {})) {
    if (!/^\d{1,5}$/.test(id) || !['party', 'raid'].includes(typ) || instancesOut[id]) continue;
    instancesOut[id] = { typ, quelle: 'GetInstanceInfo im Spiel (SavedVariables)', datum: new Date().toISOString().slice(0, 10) };
    instancesNew++;
  }
}
if (Object.keys(instancesOut).length) {
  const sortedInst = Object.fromEntries(Object.entries(instancesOut).sort(([a], [b]) => a - b));
  fs.writeFileSync(INSTANCES_OUT, '{\n' + Object.entries(sortedInst).map(([id, e]) => `  ${JSON.stringify(id)}: ${JSON.stringify(e)}`).join(',\n') + '\n}\n');
  console.log(`${instancesNew} neue Instanzen → tools/eigene/instanzen.json (${Object.keys(sortedInst).length})`);
}

// ---- Namen und Familien vom Client (Core/Observe.lua, #231) → tools/eigene/namen.json ----
// { NPC-ID: { name: { Sprache: Name }, familie?, quelle, datum } }, aus ForeverHunterPetsDB.names (Namen, die der eigene
// Client zur NPC-ID eines selbst gezähmten Tiers nannte, C_TooltipInfo.GetHyperlink) und ForeverHunterPetsDB.tameFams
// (Familie des eigenen Pets nach dem Zähmen). Vorhandenes bleibt, Neues kommt dazu; die Datei entsteht erst mit dem
// ersten Eintrag.
const namesOut = fs.existsSync(NAMES_OUT) ? JSON.parse(fs.readFileSync(NAMES_OUT, 'utf8')) : {};
let namesNew = 0;
for (const f of files) {
  let names, fams;
  try {
    const db = parseSavedVariables(fs.readFileSync(f, 'utf8')).ForeverHunterPetsDB;
    names = db?.names;
    fams = db?.tameFams;
  } catch { continue; }
  for (const [npc, fam] of Object.entries(fams || {})) {
    if (!/^\d{1,7}$/.test(npc) || !Number.isInteger(fam) || fam < 1 || fam > 1000) continue;
    const e = (namesOut[npc] ??= { name: {}, quelle: 'C_TooltipInfo.GetHyperlink und Pet nach dem Zähmen im Spiel (SavedVariables)', datum: new Date().toISOString().slice(0, 10) });
    if (e.familie != null) continue;
    e.familie = fam;
    namesNew++;
  }
  for (const [npc, byLang] of Object.entries(names || {})) {
    if (!/^\d{1,7}$/.test(npc) || !byLang || typeof byLang !== 'object') continue;
    for (const [lang, name] of Object.entries(byLang)) {
      if (!/^[a-z]{2}[A-Z]{2}$/.test(lang) || typeof name !== 'string' || !name.trim() || name.length > 80) continue;
      const e = (namesOut[npc] ??= { name: {}, quelle: 'C_TooltipInfo.GetHyperlink und Pet nach dem Zähmen im Spiel (SavedVariables)', datum: new Date().toISOString().slice(0, 10) });
      if (e.name[lang]) continue;
      e.name[lang] = name.trim();
      namesNew++;
    }
  }
}
if (Object.keys(namesOut).length) {
  const sortedNames = Object.fromEntries(Object.entries(namesOut).sort(([a], [b]) => a - b));
  fs.writeFileSync(NAMES_OUT, '{\n' + Object.entries(sortedNames).map(([id, e]) => `  ${JSON.stringify(id)}: ${JSON.stringify(e)}`).join(',\n') + '\n}\n');
  console.log(`${namesNew} neue Namen und Familien vom Client → tools/eigene/namen.json (${Object.keys(sortedNames).length} Tiere)`);
}

// ---- Skin-Nummern (Core/Skins.lua, #289) → tools/eigene/aussehen.json ----
// { NPC-ID: { disp: [Nummern], quelle, datum } }, aus ForeverHunterPetsDB.skins (je NPC-ID die Nummer, die der eigene
// Client mit /fhp skins oder beim Lesen im Reiter „Trophäen“ nannte, #294; auch für Tiere außerhalb der Stammdaten). Eine NPC-ID kann mehrere Skins haben: Neue Nummern kommen in die Liste, Vorhandenes
// bleibt; die Datei entsteht erst mit dem ersten Eintrag.
const skinsOut = fs.existsSync(SKINS_OUT) ? JSON.parse(fs.readFileSync(SKINS_OUT, 'utf8')) : {};
let skinsNew = 0;
for (const f of files) {
  let skins;
  try {
    skins = parseSavedVariables(fs.readFileSync(f, 'utf8')).ForeverHunterPetsDB?.skins;
  } catch { continue; }
  for (const [npc, disp] of Object.entries(skins || {})) {
    if (!/^\d{1,7}$/.test(npc) || !Number.isInteger(disp) || disp < 1 || disp > 9999999) continue;
    const e = (skinsOut[npc] ??= { disp: [], quelle: 'SetCreature und GetDisplayInfo im Spiel, /fhp skins oder Reiter Trophäen (SavedVariables)', datum: new Date().toISOString().slice(0, 10) });
    if (e.disp.includes(disp)) continue;
    e.disp = [...e.disp, disp].sort((a, b) => a - b);
    skinsNew++;
  }
}
if (Object.keys(skinsOut).length) {
  const sortedSkins = Object.fromEntries(Object.entries(skinsOut).sort(([a], [b]) => a - b));
  fs.writeFileSync(SKINS_OUT, '{\n' + Object.entries(sortedSkins).map(([id, e]) => `  ${JSON.stringify(id)}: ${JSON.stringify(e)}`).join(',\n') + '\n}\n');
  console.log(`${skinsNew} neue Skin-Nummern → tools/eigene/aussehen.json (${Object.keys(sortedSkins).length} Tiere)`);
}

// ---- Gleiches Aussehen (/fhp skins edit, Core/Trophies.lua, #185) → tools/eigene/aussehen-gleich.json ----
// { Nummer: { wie: Haupt-Nummer, quelle, datum } }. Die eigene Gruppierung des Maintainers (ForeverHunterPetsDB.skinSame)
// ersetzt den Standard ganz, sie ergänzt ihn nicht: Sie begann als Kopie des Standards, Getrenntes fehlt darin. Ohne
// eigene Gruppierung (es gilt der Standard) bleibt die Datei unverändert. Ein Eintrag, der sich nicht ändert, behält
// sein Datum.
{
  const groups = [];
  for (const f of files) {
    try {
      const same = parseSavedVariables(fs.readFileSync(f, 'utf8')).ForeverHunterPetsDB?.skinSame;
      if (same && typeof same === 'object') groups.push([f, same]);
    } catch { /* unlesbar: übergehen */ }
  }
  if (groups.length > 1) console.warn(`Achtung: ${groups.length} SavedVariables mit eigener Gruppierung, genommen wird ${groups[0][0]}`);
  if (groups.length) {
    const old = fs.existsSync(SAME_OUT) ? JSON.parse(fs.readFileSync(SAME_OUT, 'utf8')) : {};
    const out = {};
    for (const [d, wie] of Object.entries(groups[0][1])) {
      if (!/^\d{1,7}$/.test(d) || !Number.isInteger(wie) || wie < 1 || wie > 9999999 || String(wie) === d) continue;
      out[d] = old[d]?.wie === wie ? old[d]
        : { wie, quelle: 'Befund im Spiel, Trophäenwand, /fhp skins edit (SavedVariables)', datum: new Date().toISOString().slice(0, 10) };
    }
    const added = Object.keys(out).filter((d) => !old[d] || old[d].wie !== out[d].wie).length;
    const dropped = Object.keys(old).filter((d) => !out[d]).length;
    const sorted = Object.fromEntries(Object.entries(out).sort(([x], [y]) => x - y));
    fs.writeFileSync(SAME_OUT, '{\n' + Object.entries(sorted).map(([id, e]) => `  ${JSON.stringify(id)}: ${JSON.stringify(e)}`).join(',\n') + (Object.keys(sorted).length ? '\n' : '') + '}\n');
    console.log(`Gruppierung: ${added} neu oder geändert, ${dropped} getrennt → tools/eigene/aussehen-gleich.json (${Object.keys(sorted).length} Einträge, ersetzt den Standard)`);
  }
}

// ---- Kameraabstand der Trophäenwand (/fhp skins edit, #298) → tools/eigene/kamera.json ----
// { familien: { Familien-ID: { abstand, quelle, datum } }, skins: { Skin-Nummer: { abstand, quelle, datum } } }. Die
// eigenen Werte des Maintainers (ForeverHunterPetsDB.camFam, camSkin) ergänzen die Datei Eintrag für Eintrag, anders
// als die Gruppierung: Ein eigener Wert ersetzt seinen Eintrag, alles andere bleibt. Ein unveränderter Eintrag behält
// sein Datum. Genommen wird die erste SavedVariables-Datei mit eigenen Werten.
{
  const found = [];
  for (const f of files) {
    try {
      const db = parseSavedVariables(fs.readFileSync(f, 'utf8')).ForeverHunterPetsDB;
      if (db && (typeof db.camFam === 'object' || typeof db.camSkin === 'object')) found.push([f, db]);
    } catch { /* unlesbar: übergehen */ }
  }
  if (found.length > 1) console.warn(`Achtung: ${found.length} SavedVariables mit eigenen Kameraabständen, genommen wird ${found[0][0]}`);
  if (found.length) {
    const out = fs.existsSync(CAM_OUT) ? JSON.parse(fs.readFileSync(CAM_OUT, 'utf8')) : {};
    let changed = 0;
    for (const [part, field, key] of [['familien', 'camFam', /^\d{1,4}$/], ['skins', 'camSkin', /^\d{1,7}$/]]) {
      const own = found[0][1][field];
      const t = (out[part] ??= {});
      for (const [k, v] of Object.entries(own && typeof own === 'object' ? own : {})) {
        if (!key.test(k) || typeof v !== 'number' || !(v >= 0.3 && v <= 3)) continue;
        if (t[k]?.abstand === v) continue;
        t[k] = { abstand: v, quelle: 'Augenmaß des Maintainers im Spiel, Trophäenwand, /fhp skins edit (SavedVariables)', datum: new Date().toISOString().slice(0, 10) };
        changed++;
      }
      out[part] = Object.fromEntries(Object.entries(t).sort(([x], [y]) => x - y));
    }
    const block = (o) => '{\n' + Object.entries(o).map(([k, e]) => `    ${JSON.stringify(k)}: ${JSON.stringify(e)}`).join(',\n') + (Object.keys(o).length ? '\n' : '') + '  }';
    fs.writeFileSync(CAM_OUT, `{\n  "familien": ${block(out.familien)},\n  "skins": ${block(out.skins)}\n}\n`);
    console.log(`Kameraabstand: ${changed} neu oder geändert → tools/eigene/kamera.json`);
  }
}

// ---- Spezialisierung und Ernährung der Familien (Core/Trophies.lua, #292) → tools/eigene/familien.json ----
// Aus ForeverHunterPetsDB.famInfo (je Familie die eigene Lesung des Tooltips nach Wildtierkunde): diet „Meat,Fish“
// (englische Namen als Schlüssel) und spec { Sprache: Text }. In familien.json als ernaehrung [Schlüssel] und
// spezialisierung { Sprache: Text } mit quelle und datum; Namen und Icon dort (von Hand) bleiben. Was schon steht,
// bleibt; nur Fehlendes kommt dazu. Ein Wort, das keine bekannte Nahrungsart ist, wird gemeldet (feste Übersetzung im
// Addon nachtragen).
const FOODS = new Set(['Meat', 'Fish', 'Fruit', 'Fungus', 'Bread', 'Cheese', 'Raw Meat', 'Raw Fish']);
const familiesOut = fs.existsSync(FAMILIES_OUT) ? JSON.parse(fs.readFileSync(FAMILIES_OUT, 'utf8')) : {};
let famInfoNew = 0;
const unknownFood = new Set();
for (const f of files) {
  let info;
  try {
    info = parseSavedVariables(fs.readFileSync(f, 'utf8')).ForeverHunterPetsDB?.famInfo;
  } catch { continue; }
  for (const [fam, e] of Object.entries(info || {})) {
    if (!/^\d{1,4}$/.test(fam) || DEMON_FAMILY.has(+fam) || !e || typeof e !== 'object') continue;
    const out = (familiesOut[fam] ??= {});
    const stamp = () => { out.quelle ??= 'Tooltip nach Wildtierkunde im Spiel (SavedVariables)'; out.datum ??= new Date().toISOString().slice(0, 10); };
    if (!out.ernaehrung && typeof e.diet === 'string' && e.diet.trim()) {
      const diet = e.diet.split(',').map((w) => w.trim()).filter((w) => w && w.length <= 40);
      if (diet.length) {
        out.ernaehrung = diet;
        diet.filter((w) => !FOODS.has(w)).forEach((w) => unknownFood.add(w));
        stamp();
        famInfoNew++;
      }
    }
    for (const [lang, text] of Object.entries(e.spec && typeof e.spec === 'object' ? e.spec : {})) {
      if (!/^[a-z]{2}[A-Z]{2}$/.test(lang) || typeof text !== 'string' || !text.trim() || text.length > 40) continue;
      out.spezialisierung ??= {};
      if (out.spezialisierung[lang]) continue;
      out.spezialisierung[lang] = text.trim();
      stamp();
      famInfoNew++;
    }
  }
}
if (famInfoNew) {
  const sortedFam = Object.fromEntries(Object.entries(familiesOut).sort(([a], [b]) => a - b));
  fs.writeFileSync(FAMILIES_OUT, '{\n' + Object.entries(sortedFam).map(([id, e]) => `  ${JSON.stringify(id)}: ${JSON.stringify(e)}`).join(',\n') + '\n}\n');
  console.log(`${famInfoNew} neue Angaben zu Spezialisierung und Ernährung → tools/eigene/familien.json`);
}
if (unknownFood.size) console.log(`Unbekannte Nahrungsarten (in Core/Trophies.lua und Locales/deDE.lua nachtragen): ${[...unknownFood].join(', ')}`);

// ---- Herkunft fremder Kürzel (Core/Comm.lua, #15) → tools/eigene/melder-wege.json ----
// { melder: [absender, …] }, aus ForeverHunterPetsDB.via (je Melder „abs1abs2…“), nur Kürzel. Über alle Dateien
// vereinigt: Kam ein Melder bei zwei Spielern über verschiedene Absender, sind das zwei Wege. Die Datei entsteht
// erst, wenn es etwas zu vermerken gibt; ohne sie zählt der Generator wie bisher. Melder und Absender laufen
// durch dasselbe pseudo(), damit „direkt gekommen“ (Absender = Melder) erhalten bleibt.
const wegeOld = fs.existsSync(WAYS_OUT) ? JSON.parse(fs.readFileSync(WAYS_OUT, 'utf8')) : null;
const wege = new Map(Object.entries(wegeOld || {}).map(([rep, l]) => [rep, new Set(l)]));
let wegeNew = 0;
for (const f of files) {
  let via;
  try {
    via = parseSavedVariables(fs.readFileSync(f, 'utf8')).ForeverHunterPetsDB?.via;
  } catch { continue; }
  for (const [raw, s] of Object.entries(via || {})) {
    if (!/^[0-9a-f]{8}$/.test(raw) || typeof s !== 'string' || !/^([0-9a-f]{8})+$/.test(s)) continue;
    const rep = pseudo(raw);
    const set = wege.get(rep) ?? wege.set(rep, new Set()).get(rep);
    for (const from of s.match(/.{8}/g).map(pseudo)) if (!set.has(from)) { set.add(from); wegeNew++; }
  }
}
if (wegeOld || wege.size) {
  const sortedWege = [...wege].sort(([a], [b]) => a.localeCompare(b)).map(([rep, set]) => `  ${JSON.stringify(rep)}: ${JSON.stringify([...set].sort())}`);
  fs.writeFileSync(WAYS_OUT, '{\n' + sortedWege.join(',\n') + '\n}\n');
  console.log(`${wegeNew} neue Absender → tools/eigene/melder-wege.json (Herkunft bekannt für ${wege.size} Melder)`);
} else {
  console.log('Noch keine Herkunft fremder Melder vermerkt (tools/eigene/melder-wege.json bleibt aus)');
}

// ---- Erhebung (Core/Survey.lua) → tools/eigene/erhebung.json ----
// Je Rang wird zusammengeführt, was die Dateien wissen (eine fehlende Angabe überschreibt keine vorhandene),
// je Familie werden die Lesungen der Wildtierausbildung einzeln abgelegt (#210). Namen stehen je Client-Sprache.
const survey = fs.existsSync(SURVEY_OUT)
  ? JSON.parse(fs.readFileSync(SURVEY_OUT, 'utf8'))
  : { raenge: {}, listen: {}, familien: {}, zauberbuch: {} };
// Umstellung (#210): Bis dahin hielt `listen[Familie]` eine aus mehreren Lesungen zusammengeführte Liste
// { zeit, datum, zeilen }. Sie wird die erste Lesung der Familie, gekennzeichnet als zusammengeführt (kann Zeilen
// verschiedener Lesungen enthalten, nach 1.3.0 von Hand geprüft).
for (const [fam, l] of Object.entries(survey.listen)) {
  if (!Array.isArray(l)) survey.listen[fam] = [{ zeit: l.zeit, datum: l.datum, zusammengefuehrt: true, zeilen: l.zeilen }];
}
let surveyFiles = 0;
let readingsNew = 0, readingsKnown = 0; // Lesungen der Wildtierausbildung: neu bzw. schon vorhanden (#210)
const sameRows = (a, b) => JSON.stringify(a) === JSON.stringify(b);
const pricesKept = new Set(); // Ränge, deren niedrigerer Goldpreis den vorhandenen nicht überschrieben hat (#209)
for (const f of files) {
  let s;
  try {
    s = parseSavedVariables(fs.readFileSync(f, 'utf8')).ForeverHunterPetsDB?.survey;
  } catch (e) {
    console.error(`${f}: nicht lesbar (${e.message})`);
    continue;
  }
  if (!s || s.v !== SURVEY_VERSION) continue;
  surveyFiles++;
  const lang = s.locale || 'enUS';
  for (const [id, e] of Object.entries(s.ranks || {})) {
    if (!/^\d+$/.test(id)) continue; // ohne Zauber-ID nicht verwertbar
    const r = (survey.raenge[id] ??= { name: {} });
    r.name[lang] = e.name;
    const fields = [['rang', 'rank'], ['icon', 'icon'], ['petStufe', 'petLevel']];
    if (!NO_TRAINER) fields.push(['jaegerStufe', 'hunterLevel'], ['preis', 'gold']);
    for (const [to, from] of fields) {
      if (e[from] == null) continue;
      // Goldpreis (#209): Der Tierausbilder zeigt den Preis nach Ruf-Rabatt, ein Rabatt senkt ihn nur. Der höchste
      // gesehene Preis ist deshalb der Grundpreis; ein niedrigerer überschreibt ihn nicht.
      if (to === 'preis' && r.preis != null && e[from] < r.preis) { pricesKept.add(id); continue; }
      r[to] = e[from];
    }
    if (e.bw) r.wildtierausbildung = true;
    if (e.npc && !NO_TRAINER) r.tierausbilder = true;
    if (e.t) r.datum = r.datum && r.datum < day(e.t) ? r.datum : day(e.t);
  }
  // Lesungen je Familie (#210): Die Wildtierausbildung zeigt TP relativ zum aktuellen Rang des Pets; build-data.mjs
  // rechnet die Preise deshalb je Lesung zurück. Bis #210 wurden die Listen zeilenweise gemischt (#139), und eine
  // Gleichung konnte Zeilen zweier Lesungen verbinden (1.3.0: Beißen R2 4 + 1 = 5). Jetzt kommt jede Liste
  // unverändert als eigene Lesung dazu; vorhandene bleiben stehen (#124). Nicht doppelt: dieselbe Zeit oder genau
  // dieselben Zeilen (die Lesung aus einem früheren Lauf oder aus der zusammengeführten Liste).
  for (const [fam, l] of Object.entries(s.lists || {})) {
    const readings = (survey.listen[fam] ??= []);
    const zeilen = Object.fromEntries(Object.entries(l.rows || {}).sort());
    if (!Object.keys(zeilen).length) continue;
    if (readings.some((x) => x.zeit === l.at || sameRows(x.zeilen, zeilen))) { readingsKnown++; continue; }
    readings.push({ zeit: l.at, datum: day(l.at), zeilen });
    readings.sort((a, b) => a.zeit - b.zeit);
    readingsNew++;
  }
  for (const [fam, name] of Object.entries(s.families || {})) {
    const e = (survey.familien[fam] ??= { name: {} });
    e.name[lang] = name;
  }
  for (const [fam, icon] of Object.entries(s.familyIcons || {})) {
    if (icon != null && icon !== '') (survey.familien[fam] ??= { name: {} }).icon = icon;
  }
  for (const [id, e] of Object.entries(s.spells || {})) {
    const z = (survey.zauberbuch[id] ??= { name: {}, familien: [] });
    z.name[lang] = e.name;
    if (e.rank != null) z.rang = e.rank;
    if (e.passive) z.passiv = true;
    z.familien = [...new Set([...z.familien, ...Object.keys(e.fam || {}).map(Number)])].sort((a, b) => a - b);
    if (e.t) z.datum = z.datum && z.datum < day(e.t) ? z.datum : day(e.t);
  }
}
for (const fam of DEMON_FAMILY) delete survey.familien[fam];
const sortKeys = (o) => Object.fromEntries(Object.entries(o).sort(([a], [b]) => a - b));
for (const k of ['raenge', 'listen', 'familien', 'zauberbuch']) survey[k] = sortKeys(survey[k]);
// je Rang eine Zeile, wie bei den Beobachtungen; bei den Listen je Lesung eine Zeile
const block = (o, indent) => '{\n' + Object.entries(o).map(([k, v]) => `${indent}  ${JSON.stringify(k)}: ${JSON.stringify(v)}`).join(',\n') + `\n${indent}}`;
const readingsBlock = (o) => '{\n' + Object.entries(o).map(([k, ls]) => `    ${JSON.stringify(k)}: [\n`
  + ls.map((l) => `      ${JSON.stringify(l)}`).join(',\n') + '\n    ]').join(',\n') + '\n  }';
fs.writeFileSync(SURVEY_OUT, '{\n' + ['raenge', 'listen', 'familien', 'zauberbuch']
  .map((k) => `  ${JSON.stringify(k)}: ${!Object.keys(survey[k]).length ? '{}' : k === 'listen' ? readingsBlock(survey[k]) : block(survey[k], '  ')}`)
  .join(',\n') + '\n}\n');
console.log(`Erhebung aus ${surveyFiles} Datei(en): ${Object.keys(survey.raenge).length} Ränge, `
  + `${Object.keys(survey.listen).length} Familien mit Liste, ${Object.keys(survey.zauberbuch).length} Zauber aus Zauberbüchern `
  + '→ tools/eigene/erhebung.json');
console.log(`Lesungen der Wildtierausbildung: ${readingsNew} neu, ${readingsKnown} schon vorhanden `
  + `(${Object.values(survey.listen).reduce((n, ls) => n + ls.length, 0)} in ${Object.keys(survey.listen).length} Familien)`);
console.log(`Goldpreise des Tierausbilders: bei ${pricesKept.size} Rängen niedrigere ignoriert (Ruf-Rabatt; der höchste gesehene gilt)`);

// ---- Fremde Ränge (Core/ForeignRanks.lua, #103) → tools/eigene/fremde-raenge.json ----
// { Zauber-ID: { name: { Sprache: Name }, rang, quelle, datum } }: Name und Rang, die der eigene Client zu einem
// unbekannten Zauber aus fremden Zähmungen nannte (ForeverHunterPetsDB.spellNames). Der Beleg sind die Zähmungen in
// beobachtungen.json; ob ein Rang daraus wird, entscheidet tools/build-data.mjs (ab 3 Meldern).
const foreignRanks = fs.existsSync(FOREIGN_RANKS_OUT) ? JSON.parse(fs.readFileSync(FOREIGN_RANKS_OUT, 'utf8')) : {};
const today = day(Math.floor(Date.now() / 1000));
let foreignRankFiles = 0, foreignRankNew = 0;
for (const f of files) {
  let names;
  try {
    names = parseSavedVariables(fs.readFileSync(f, 'utf8')).ForeverHunterPetsDB?.spellNames;
  } catch {
    continue; // schon oben gemeldet
  }
  if (!names || typeof names !== 'object') continue;
  foreignRankFiles++;
  for (const [id, e] of Object.entries(names)) {
    const n = Number(id);
    if (!Number.isInteger(n) || n <= 0 || n > 9999999 || !e || typeof e !== 'object') continue;
    if (typeof e.n !== 'string' || !e.n || e.n.length > 60 || /[|;]/.test(e.n)) continue;
    if (!Number.isInteger(e.r) || e.r < 1 || e.r > 20) continue;
    const lang = /^[a-z]{2}[A-Z]{2}$/.test(e.l) ? e.l : 'enUS';
    const r = foreignRanks[id] ?? (foreignRankNew++, { name: {}, rang: e.r, quelle: 'Zähmungen anderer Spieler, Name und Rang vom eigenen Client', datum: today });
    if (r.rang !== e.r) console.log(`Fremder Rang ${id}: Rang ${r.rang} und ${e.r} – der erste bleibt`);
    r.name[lang] = e.n;
    foreignRanks[id] = r;
  }
}
if (Object.keys(foreignRanks).length) {
  fs.writeFileSync(FOREIGN_RANKS_OUT, '{\n' + Object.entries(sortKeys(foreignRanks))
    .map(([k, v]) => `  ${JSON.stringify(k)}: ${JSON.stringify(v)}`).join(',\n') + '\n}\n');
}
console.log(`Fremde Ränge aus ${foreignRankFiles} Datei(en): ${Object.keys(foreignRanks).length} Zauber, davon neu ${foreignRankNew} `
  + '→ tools/eigene/fremde-raenge.json');

// ---- Fremde Lesungen der Wildtierausbildung (Core/Readings.lua, #111) → tools/eigene/erhebung-fremd.json ----
// [{ familie, zeit, datum, melder, zeilen: { Zauber-ID: "Status/angezeigte TP" }, stufen: { Zauber-ID: Pet-Stufe } }],
// je Stück eine Zeile: alle Ränge einer Fähigkeit aus einer bestätigten Lesung eines anderen Spielers (zwei
// Öffnungen nacheinander mit derselben Liste). Eigene Stücke bleiben draußen, die eigene Erhebung kommt über
// erhebung.json. Melder gesalzen wie bei den anderen fremden Daten; dasselbe Stück kommt nicht doppelt. Was daraus
// gilt (ab 3 Meldern, nur Lücken), entscheidet tools/build-data.mjs.
const FOREIGN_READINGS_OUT = path.join(HERE, 'eigene', 'erhebung-fremd.json');
const STATUS_OF = { u: 'used', a: 'available', n: 'unavailable' };
const foreignReadings = fs.existsSync(FOREIGN_READINGS_OUT) ? JSON.parse(fs.readFileSync(FOREIGN_READINGS_OUT, 'utf8')) : [];
const readingKey = (e) => `${e.melder}|${e.familie}|${e.zeit}|${JSON.stringify(e.zeilen)}`;
const readingKeys = new Set(foreignReadings.map(readingKey));
let readingFiles = 0, readingNew = 0, readingBad = 0;
for (const f of files) {
  let list;
  try {
    list = parseSavedVariables(fs.readFileSync(f, 'utf8')).ForeverHunterPetsDB?.readings;
  } catch {
    continue; // schon oben gemeldet
  }
  if (!list || typeof list !== 'object') continue;
  readingFiles++;
  for (const s of Object.values(list)) {
    const m = typeof s === 'string' && s.match(/^(\d+);([\d:a-z,]+);(\d+);([0-9a-f]{8})(;.*)?$/);
    if (!m) { readingBad++; continue; }
    const [, fam, rows, t, raw] = m;
    if (own.has(raw)) continue;
    const familie = Number(fam), zeit = Number(t);
    if (familie < 1 || familie > 1000 || DEMON_FAMILY.has(familie) || zeit < MIN_TIME) { readingBad++; continue; }
    const zeilen = {}, stufen = {};
    let ok = true;
    for (const item of rows.split(',')) {
      const r = item.match(/^(\d+):([uan]):(\d+):(\d+)$/);
      // TP bis 300 wie MAX_TP in Core/Readings.lua (bis #254: 100, verwarf echte Lesungen der höchsten Ränge)
      if (!r || Number(r[3]) > 300 || Number(r[4]) < 1 || Number(r[4]) > 63) { ok = false; break; }
      zeilen[r[1]] = `${STATUS_OF[r[2]]}/${Number(r[3])}`;
      stufen[r[1]] = Number(r[4]);
    }
    if (!ok || !Object.keys(zeilen).length || Object.keys(zeilen).length > 12) { readingBad++; continue; }
    const e = { familie, zeit, datum: day(zeit), melder: pseudo(raw), zeilen, stufen };
    if (readingKeys.has(readingKey(e))) continue;
    readingKeys.add(readingKey(e));
    foreignReadings.push(e);
    readingNew++;
  }
}
if (foreignReadings.length) {
  foreignReadings.sort((a, b) => a.zeit - b.zeit || a.familie - b.familie || a.melder.localeCompare(b.melder));
  fs.writeFileSync(FOREIGN_READINGS_OUT, '[\n' + foreignReadings.map((e) => `  ${JSON.stringify(e)}`).join(',\n') + '\n]\n');
}
console.log(`Fremde Lesungen aus ${readingFiles} Datei(en): ${readingNew} neu, ${foreignReadings.length} insgesamt`
  + (readingBad ? `, ${readingBad} unlesbar` : '') + ' → tools/eigene/erhebung-fremd.json');

// ---- Zähmbar nach Wildtierkunde (Core/Tameable.lua, #306) → tools/eigene/zaehmbar.json ----
// [{ npc, zaehmbar, zeit, melder }], aus ForeverHunterPetsDB.tameable „npc;1|0;zeit;melder“, eigene und fremde, je Tier
// und Melder nur die neueste Angabe. Entschärft wie alles Fremde (mask). Auch Angaben zu gesperrten Tieren kommen
// herein: Was daraus folgt, zeigen die Listen zur Durchsicht in tools/build-data.mjs.
const tameableKey = (r) => `${r.npc}:${r.melder}`;
const tameable = new Map((fs.existsSync(TAMEABLE_OUT) ? JSON.parse(fs.readFileSync(TAMEABLE_OUT, 'utf8')) : [])
  .map((r) => [tameableKey(r), r]));
let tameableNew = 0, tameableBad = 0;
for (const f of files) {
  let list;
  try {
    list = parseSavedVariables(fs.readFileSync(f, 'utf8')).ForeverHunterPetsDB?.tameable;
  } catch { continue; } // schon oben gemeldet
  if (!list || typeof list !== 'object') continue;
  for (const s of Object.values(list)) {
    const m = typeof s === 'string' && s.match(/^(\d+);([01]);(\d+);([0-9a-f]{8})(?:;.*)?$/);
    if (!m || +m[1] < 1 || +m[3] < MIN_TIME) { tameableBad++; continue; }
    const r = mask({ npc: +m[1], zaehmbar: m[2] === '1', zeit: +m[3], melder: m[4] });
    const had = tameable.get(tameableKey(r));
    if (had && (had.zeit > r.zeit || (had.zeit === r.zeit && had.zaehmbar === r.zaehmbar))) continue;
    tameable.set(tameableKey(r), r);
    tameableNew++;
  }
}
if (tameable.size) {
  const out = [...tameable.values()].sort((a, b) => a.npc - b.npc || a.zeit - b.zeit || a.melder.localeCompare(b.melder));
  fs.writeFileSync(TAMEABLE_OUT, '[\n' + out.map((r) => '  ' + JSON.stringify(r)).join(',\n') + '\n]\n');
}
console.log(`Wildtierkunde: ${tameableNew} neue Angaben, ${tameable.size} insgesamt`
  + (tameableBad ? `, ${tameableBad} unlesbar` : '') + ' → tools/eigene/zaehmbar.json');
