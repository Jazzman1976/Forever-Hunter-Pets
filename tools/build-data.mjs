// Baut aus den selbst erhobenen Daten in tools/eigene/ das Datenmodell tools/data.json.
// Aufruf: node tools/build-data.mjs [--neue-faehigkeiten] [--neue-zonen]   (danach node tools/build-addon.mjs)
//
// Grundsatz (docs/konzept/entscheidungen.md): In die Daten kommt nur, was im Spiel selbst erhoben wurde
// – im Ausbildungsfenster, beim Anvisieren, beim Zähmen – oder ein Befund aus dem Spiel. Fremde Quellen
// gibt es hier nicht. Fehlt einer Angabe der Beleg, bricht
// das Skript ab, statt sie still zu übernehmen.
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
// Andere Ordner nur für die Prüfung (tools/test/szenarien/t327-generator.mjs)
const OWN = process.env.FHP_EIGENE || path.join(HERE, 'eigene');
const OUT = process.env.FHP_DATEN || path.join(HERE, 'data.json');
const read = (name) => JSON.parse(fs.readFileSync(path.join(OWN, name), 'utf8'));

// Belegung eines Lehrtiers (`conf`): 1 belegt, 2 unsicher, 3 unbelegt (geschätzt; gibt es noch nicht).
// Widerlegte Paare werden nicht ausgeliefert.
const CONF_SURE = 1, CONF_UNSURE = 2;
// Fremde Beobachtungen zählen ab FOREIGN_SURE verschiedenen Meldern als belegt, Lehrtier-Paare ab FOREIGN_UNSURE als
// unsicher – dieselben Zahlen wie ns.FOREIGN_SURE und ns.FOREIGN_UNSURE in Core/Init.lua (#103). Was nur ein fremder
// Melder zeigt, bleibt in tools/eigene/, kommt aber nicht in die Daten. Eigene gelten sofort als bewiesen, gesehen wie
// nicht gesehen.
const FOREIGN_SURE = 3; // bis 17.10.2026: 10 (#1)
const FOREIGN_UNSURE = 2; // seit #103; vorher genügte ein Melder

// faehigkeiten.json: von Hand, was die Erhebung nicht liefert (etwa das Angriffstempo):
//   [{ en?, de?, icon?, kind: general|family|trait, source: tame|trainer|unknown,
//   speed? (nur trait), families: [Familien-ID], ranks: [{ id, rank, level?, tp? }], beleg }]
const manualAbilities = read('faehigkeiten.json');
// erhebung.json (tools/import-observations.mjs aus Core/Survey.lua): Ränge mit Zauber-ID und die
// Wildtierausbildung je Familie – daraus die übrigen Fähigkeiten, siehe abilitiesFromSurvey
const survey = read('erhebung.json');
// familien.json: { Familien-ID: { de?, en?, icon?, beleg?, ernaehrung?: [Nahrungsart], spezialisierung?: { Sprache: Text },
//   quelle?, datum? } }; Namen und Icon von Hand, Ernährung und Spezialisierung aus dem Tooltip nach Wildtierkunde
//   (tools/import-observations.mjs, #292), mit quelle und datum
const familiesIn = read('familien.json');
// tiere.json: { NPC-ID: { de?, en?, fam?, min?, max?, cls?, beleg } }
const beastsIn = read('tiere.json');
// sichtungen.json: [{ npc, stufe, einstufung, familie, sprache, name, zeit, melder }] (tools/import-observations.mjs)
const sightingsAll = fs.existsSync(path.join(OWN, 'sichtungen.json')) ? read('sichtungen.json') : [];
// beobachtungen.json: [{ npc, stufe, zauber: [IDs], tempo, zeit, melder }] (tools/import-observations.mjs)
const observations = read('beobachtungen.json');
// eigene-melder.json: Kürzel der eigenen Charaktere (ForeverHunterPetsDB.myReps), von import-observations.mjs
const ownReps = new Set(read('eigene-melder.json'));
// korrekturen.json: [{ npc, name, ability (englisch), rank, befund: bestätigt|widerlegt, quelle, datum }]
const corrections = read('korrekturen.json');
// fundorte.json: [{ npc, name, map (uiMapID), punkte: [[x, y], …] in Prozent, quelle, datum }]
const places = read('fundorte.json');
// zellen.json: { npc: { uiMapID: "xyxy…" } }, eigene Fundort-Zellen aus dem Spiel (tools/import-observations.mjs)
const cells = fs.existsSync(path.join(OWN, 'zellen.json')) ? read('zellen.json') : {};
// zellen-fremd.json: { npc: { uiMapID: { melder: "xyxy…" } } }, Zellen anderer Spieler (tools/import-observations.mjs)
const foreignCells = fs.existsSync(path.join(OWN, 'zellen-fremd.json')) ? read('zellen-fremd.json') : {};
// melder-wege.json: { melder: [absender, …] }, über welche Absender ein Kürzel ankam (tools/import-observations.mjs, #15)
const ways = fs.existsSync(path.join(OWN, 'melder-wege.json')) ? read('melder-wege.json') : {};
// nicht-zaehmbar.json: [{ npc, name?, karten?: [uiMapID], stufen?: { min, max }, grund, quelle, datum }], Sperrliste (#90):
// Begleiter von NPCs und andere Tiere, die sich nicht zähmen lassen. Ein Eintrag gilt, wenn alle Felder, die er hat,
// zutreffen; ohne karten überall, ohne stufen auf jeder Stufe.
const blockList = fs.existsSync(path.join(OWN, 'nicht-zaehmbar.json')) ? read('nicht-zaehmbar.json') : [];
// unter-schwelle.json: { NPC-ID: { name, aufnehmen: true | false, quelle, datum } }, Entscheidung des Maintainers zu Tieren,
// deren Nachweis FOREIGN_SURE Melder noch nicht erreicht (#323, unten bei „Unter der Schwelle“)
const belowIn = fs.existsSync(path.join(OWN, 'unter-schwelle.json')) ? read('unter-schwelle.json') : {};
// familien-bestaetigt.json: [{ faehigkeit, rang (Zauber-ID), familie (Familien-ID), quelle, datum }], Familien, die der
// Maintainer zu einer Fähigkeit bestätigt hat, obwohl die Zähmungen dafür noch nicht reichen (#327)
const famConfirmed = fs.existsSync(path.join(OWN, 'familien-bestaetigt.json')) ? read('familien-bestaetigt.json') : [];
// kosten-je-familie.json: [{ faehigkeit, rang (Zauber-ID), familie (Familien-ID), tp, quelle, datum }], Ausnahmen vom
// Normalpreis eines Rangs (#333). Der Normalpreis ist der höchste belegte (#328), eine Ausnahme liegt immer darunter.
// Sie belegt zugleich, dass die Familie die Fähigkeit lernt.
const famPrices = fs.existsSync(path.join(OWN, 'kosten-je-familie.json')) ? read('kosten-je-familie.json') : [];
const famPrice = new Map(famPrices.map((c) => [`${c.rang}:${c.familie}`, c.tp]));
// Preis eines Rangs ({ id, tp }) bei einer Familie: die Ausnahme, sonst der Normalpreis
const priceOf = (r, fam) => famPrice.get(`${r.id}:${fam}`) ?? r.tp;
// instanzen.json: { Instanz-ID: { typ: "party" | "raid", quelle, datum } } (tools/import-observations.mjs, #231). Instanzen
// sind Zonen mit der Kennung INSTANCE_BASE + Instanz-ID (Core/Places.lua). Der Eintrag ist freiwillig: Fehlt er, warnt
// der Generator nur; die Zone kommt trotzdem, ohne Typ (dann ohne Aufschlag beim Aufwand). Den Namen nennt der Client.
const INSTANCE_BASE = 1000000;
const instancesIn = fs.existsSync(path.join(OWN, 'instanzen.json')) ? read('instanzen.json') : {};
// namen.json: { NPC-ID: { name: { Sprache: Name }, familie?, quelle, datum } }, Name vom eigenen Client zur NPC-ID und
// Familie des eigenen Pets eines selbst gezähmten Tiers (tools/import-observations.mjs, #231). Sie füllen nur, was
// Stammdaten und Sichtungen offen lassen.
const clientNamesIn = fs.existsSync(path.join(OWN, 'namen.json')) ? read('namen.json') : {};
// aussehen.json: { NPC-ID: { disp: [Skin-Nummern], quelle, datum } }, Skin-Nummern (displayID) vom eigenen Client
// (tools/import-observations.mjs aus /fhp skins, #289). Sie gruppieren die Tiere auf der Trophäenwand (#185).
const skinsIn = fs.existsSync(path.join(OWN, 'aussehen.json')) ? read('aussehen.json') : {};
// aussehen-gleich.json: { Nummer: { wie: Haupt-Nummer, quelle, datum } }, Skin-Nummern mit gleichem Aussehen (Befund
// des Maintainers in der Trophäenwand, /fhp skins edit, #185). Ketten werden bis zur Haupt-Nummer aufgelöst.
const sameIn = fs.existsSync(path.join(OWN, 'aussehen-gleich.json')) ? read('aussehen-gleich.json') : {};
// kamera.json: { familien: { Familien-ID: { abstand, quelle, datum } }, skins: { Skin-Nummer: { abstand, quelle, datum } } },
// Kameraabstand des ruhenden Modells auf der Trophäenwand (Augenmaß des Maintainers, /fhp skins edit, #298). Der Wert
// einer Skin-Nummer gilt für die Kachel, deren Haupt-Nummer sie ist, und geht vor dem der Familie.
const camIn = fs.existsSync(path.join(OWN, 'kamera.json')) ? read('kamera.json') : {};

// Fremde Melder zählen nur, wenn sie zusammen über mindestens zwei verschiedene Absender kamen – ein einzelner
// Absender genügt nie (#15, wie ns.ViaDistinct in Core/Comm.lua). Ein Melder ohne Angabe trägt nichts bei, und
// ohne melder-wege.json zählt kein fremder Melder (#60: im Zweifel nicht, alle Melder in tools/eigene/ haben eine Angabe).
// n: die Schwelle, sonst FOREIGN_SURE. Eigene Kürzel unter reps zählen wie fremde mit; wer eigene sofort gelten
// lassen will, prüft das vorher.
const enough = (reps, n = FOREIGN_SURE) => {
  if (reps.size < n) return false;
  let first = null;
  for (const rep of reps) {
    const l = ways[rep];
    if (!Array.isArray(l)) continue;
    for (const from of l) {
      if (first == null) first = from; else if (from !== first) return true;
    }
  }
  return false;
};

// zaehmbar.json: [{ npc, zaehmbar, zeit, melder }], was Wildtierkunde über die Zähmbarkeit zeigt (#306,
// tools/import-observations.mjs), je Tier und Melder die neueste Angabe
const tameableIn = fs.existsSync(path.join(OWN, 'zaehmbar.json')) ? read('zaehmbar.json') : [];

const problems = [];
const need = (cond, msg) => { if (!cond) problems.push(msg); };
const warnings = [];

// ---- Sperrliste (#90) ----
// Wie ns.Blocked im Addon (Core/Sightings.lua): Eine Bedingung ohne Wert (etwa die Karte einer Sichtung) trifft nicht zu.
const blocks = new Map(); // NPC-ID → [Eintrag, …]
for (const e of blockList) {
  need(Number.isInteger(e.npc) && e.npc > 0, `Sperrliste: Eintrag ohne NPC-ID: ${JSON.stringify(e)}`);
  need(e.quelle && e.datum, `Sperrliste: ${e.npc} ohne Quelle oder Datum`);
  // grenze (#285): lebt auf dieser Karte nicht, Fundorte kamen über eine Zonengrenze; braucht karten
  need(['besitzer', 'zähmen-scheitert', 'befund', 'grenze'].includes(e.grund), `Sperrliste: ${e.npc} mit unbekanntem Grund ${e.grund}`);
  need(e.grund !== 'grenze' || e.karten, `Sperrliste: ${e.npc} mit Grund grenze ohne Karten`);
  need(e.karten == null || (Array.isArray(e.karten) && e.karten.length && e.karten.every(Number.isInteger)),
    `Sperrliste: ${e.npc} mit ungültigen Karten`);
  need(e.stufen == null || Number.isInteger(e.stufen.min), `Sperrliste: ${e.npc} mit ungültigen Stufen`);
  (blocks.get(e.npc) ?? blocks.set(e.npc, []).get(e.npc)).push(e);
}
const blocked = (npc, map, level) => (blocks.get(Number(npc)) || []).some((e) =>
  (e.karten == null || (map != null && e.karten.includes(Number(map))))
  && (e.stufen == null || (level != null && level >= e.stufen.min && level <= (e.stufen.max ?? e.stufen.min))));
for (const [id, e] of Object.entries(belowIn)) {
  need(/^\d+$/.test(id) && typeof e?.aufnehmen === 'boolean' && e.quelle && e.datum,
    `unter-schwelle.json: ${id} ohne „aufnehmen“ (true oder false), Quelle oder Datum`);
}
// Sichtungen kennen keine Karte: Hier fallen nur die heraus, die überall gesperrt sind. Gesperrte Tiere, von denen nach
// den Fundorten nichts übrig bleibt, fallen unten ganz aus den Tieren (beastIds).
const sightings = sightingsAll.filter((s) => !blocked(s.npc, null, s.stufe));
let blockedOut = sightingsAll.length - sightings.length;

// ---- Fähigkeiten aus der Erhebung ----
// Regeln (Inkrement 2b, 16.10.2026):
// - Ränge mit demselben Namen bilden eine Fähigkeit (deutscher Name vor englischem).
// - Bietet der Tierausbilder in der Stadt einen Rang an, lernt man die Fähigkeit dort („trainer“) und jede
//   Familie kann sie; sonst lernt man sie von Tieren („tame“), und sie gilt nur für die Familien, in deren
//   Wildtierausbildung sie stand – was nicht gesehen wurde, wird nicht angenommen.
// - TP: Die Wildtierausbildung zeigt beim aktuellen Rang des Pets 0, bei höheren den Preis abzüglich dessen,
//   bei niedrigeren den vollen Preis (UI/Training.lua). Daraus wird der Preis zurückgerechnet; was sich noch
//   nicht rechnen lässt, bleibt leer.
// - Aktueller Rang (#4): gelernt („used“) – oder mit 0 angezeigt, und Pets dieser Familie hatten ihn im
//   Zauberbuch. Die Liste zeigt einen Rang, den das Pet mitbrachte, nicht immer als gelernt (Ducken beim
//   Weitschreiter: 0 und 2 statt 8 und 10).
// - Eine 0 als voller Preis ist nur ein Preis, wenn mindestens zwei Familien sie zeigen (verfügbar oder
//   gelernt) und keine Gleichung mehr ergibt (#4). Sonst bleibt der Preis leer: Prankenhieb und Gespinst
//   standen nur mit 0 da, ohne jeden Gegenbeleg; Knurren zeigen viele Familien mit 0.
// Tempo-Einträge heißen alle gleich; das Tempo macht sie eindeutig
const label = (a) => (a.en || a.de) + (a.kind === 'trait' ? ` ${a.speed} s` : '');
const nameOf = (n) => n.deDE ?? n.enUS ?? n.enGB ?? Object.values(n)[0];
const zeroPrices = new Set(); // Zauber-IDs, deren 0 nur aus eigenen Lesungen zweier Familien folgt (#328, unten)
function abilitiesFromSurvey() {
  const groups = new Map();
  for (const [id, r] of Object.entries(survey.raenge)) {
    const name = nameOf(r.name);
    if (!groups.has(name)) groups.set(name, []);
    groups.get(name).push({ id: +id, ...r });
  }
  // Zauber aus dem Zauberbuch eines Pets, die in keiner Liste stehen: Das Pet kann sie, der Jäger noch
  // nicht (etwa Tanz des Täuschers, 16.10.2026). Sie kommen dazu, ohne Pet-Stufe und TP; die Familien
  // sind die der Pets, die sie hatten.
  // Die Familien aus dem Zauberbuch gelten auch für Ränge aus den Listen: Eine Liste zählt nur vollständig, ein
  // Rang kann also in einer Wildtierausbildung gestanden haben, deren Liste fehlt (Wildes Verwunden, #30).
  const fromBook = new Map(); // Zauber-ID → Familien
  for (const [id, z] of Object.entries(survey.zauberbuch || {})) {
    if (z.rang == null) continue;
    if (survey.raenge[id]) { fromBook.set(+id, z.familien || []); continue; }
    const name = nameOf(z.name);
    if (!groups.has(name)) groups.set(name, []);
    groups.get(name).push({ id: +id, name: z.name, rang: z.rang, datum: z.datum });
    fromBook.set(+id, z.familien || []);
  }
  // TP: aus jeder Lesung Gleichungen „Preis(id) = angezeigt (+ Preis(aktueller Rang))“, dann auflösen
  const rankOfId = new Map([...groups.values()].flat().map((r) => [r.id, r]));
  const inBook = (id, fam) => (survey.zauberbuch?.[id]?.familien || []).map(Number).includes(Number(fam));
  const equations = [];
  // je Lesung (#210): Der aktuelle Rang und die angezeigten TP gehören zu derselben Lesung; eine Gleichung verbindet
  // nie Zeilen aus zwei Lesungen
  const readings = Object.entries(survey.listen).flatMap(([fam, ls]) => ls.map((l) => [fam, l]));
  for (const [fam, l] of readings) {
    const current = new Map(); // Name → aktueller Rang (gelernt oder mitgebracht) mit höchstem Rang
    const rows = Object.entries(l.zeilen).map(([id, v]) => {
      const [status, shown] = v.split('/');
      return { r: rankOfId.get(+id), status, shown: Number(shown) };
    }).filter((x) => x.r && Number.isFinite(x.shown));
    for (const x of rows) {
      const name = nameOf(x.r.name);
      const known = x.status === 'used' || (x.shown === 0 && inBook(x.r.id, fam));
      if (known && x.r.rang > (current.get(name)?.rang ?? 0)) current.set(name, x.r);
    }
    for (const x of rows) {
      // Eine Ausnahme je Familie sagt nichts über den Normalpreis (#333)
      if (famPrice.has(`${x.r.id}:${fam}`)) continue;
      const cur = current.get(nameOf(x.r.name));
      if (!cur || x.r.rang < cur.rang) equations.push({ id: x.r.id, tp: x.shown, fam, status: x.status });
      else if (x.r.rang > cur.rang) equations.push({ id: x.r.id, tp: x.shown, plus: cur.id, fam });
    }
  }
  // Eine 0 als voller Preis zählt erst, wenn sie belegt ist (siehe oben); bis dahin rechnet sie nicht mit
  const zeros = new Map(); // Zauber-ID → Familien, die ihn mit 0 als vollem Preis zeigen (verfügbar oder gelernt)
  for (const q of equations) {
    if (q.plus == null && q.tp === 0 && q.status !== 'unavailable') (zeros.get(q.id) ?? zeros.set(q.id, new Set()).get(q.id)).add(q.fam);
  }
  // Bei Widerspruch gilt der größere Wert (#139): Ein kleinerer ist meist der Aufpreis gegenüber einem niedrigeren Rang,
  // den das Pet hat, der aber nicht in der Liste steht. Zeigen zwei Familien wirklich verschiedene Preise (Spurt R1: Wolf
  // 15 TP, Krebs 0), gilt ebenfalls der höchste (Maintainer, 29.12.2026, #328).
  // Die Werte steigen nur, die Schleife endet also.
  const tp = new Map();
  const seen = new Map(); // Zauber-ID → alle errechneten Werte mit Familie, für die Hinweise unten
  // Preis des aktuellen Rangs, zu dem ein Aufpreis kommt: der dieser Familie (#333). Sonst ergäbe ein Krebs, der Spurt 1
  // kostenlos hat und für Spurt 2 volle 20 TP sieht, 35 TP für alle Familien.
  const paid = (q) => priceOf({ id: q.plus, tp: tp.get(q.plus) }, q.fam);
  const solve = () => { for (let changed = true; changed;) {
    changed = false;
    for (const q of equations) {
      if (q.plus == null && q.tp === 0) continue;
      if (q.plus != null && paid(q) == null) continue;
      const v = q.tp + (q.plus != null ? paid(q) : 0);
      (seen.get(q.id) ?? seen.set(q.id, new Map()).get(q.id)).set(v, q.fam);
      if (!tp.has(q.id) || tp.get(q.id) < v) { tp.set(q.id, v); changed = true; }
    }
  } };
  solve();
  for (const [id, fams] of zeros) if (!tp.has(id) && fams.size >= 2) { tp.set(id, 0); zeroPrices.add(id); }
  solve();
  // Hinweis nur, wenn sich ein kleinerer Wert nicht als Aufpreis erklären lässt: voller Preis minus kleinerer Wert
  // muss der Preis eines niedrigeren Rangs derselben Fähigkeit sein (Große Ausdauer R2: 10 − 5 = Preis von R1).
  for (const [id, values] of seen) {
    const full = tp.get(id), r = rankOfId.get(id);
    const lower = new Set([...rankOfId.values()]
      .filter((x) => nameOf(x.name) === nameOf(r.name) && x.rang < r.rang && tp.has(x.id)).map((x) => tp.get(x.id)));
    for (const [v, fam] of values) {
      if (v !== full && !lower.has(full - v)) warnings.push(`TP für Zauber ${id} widersprechen sich: ${full} und ${v} (Familie ${fam})`);
    }
  }

  const out = [];
  for (const [name, ranks] of groups) {
    ranks.sort((x, y) => x.rang - y.rang);
    const ids = new Set(ranks.map((r) => r.id));
    const trainer = ranks.some((r) => r.tierausbilder);
    const families = [...new Set([
      ...Object.entries(survey.listen)
        .filter(([, ls]) => ls.some((l) => Object.keys(l.zeilen).some((id) => ids.has(+id))))
        .map(([fam]) => +fam),
      ...[...ids].flatMap((id) => fromBook.get(id) || []),
    ])].sort((a, b) => a - b);
    const first = ranks[0];
    out.push({
      de: first.name.deDE, en: first.name.enUS ?? first.name.enGB, icon: first.icon,
      kind: trainer ? 'general' : 'family', source: trainer ? 'trainer' : 'tame',
      families: trainer ? [] : families,
      ranks: ranks.map((r) => ({ id: r.id, rank: r.rang, level: r.petStufe ?? null, tp: tp.get(r.id) ?? null })),
      beleg: `Erhebung im Spiel (Wildtierausbildung, Tierausbilder, Zauberbuch), seit ${ranks.map((r) => r.datum).sort()[0]}`,
    });
    if (!name) problems.push(`Rang ohne Namen in erhebung.json: ${[...ids].join(', ')}`);
  }
  return out;
}

// Von Hand Gepflegtes geht vor: Eine erhobene Fähigkeit, die einen Rang mit ihm teilt, entfällt.
const manualIds = new Set(manualAbilities.flatMap((a) => (a.ranks || []).map((r) => r.id)));
// ---- Angriffstempo ----
// Ein abweichendes Tempo ist eine passive Fähigkeit im Zauberbuch des Pets, mit eigener Zauber-ID und dem
// Namen im Spiel („Schnellerer Angriff III“, „Langsamerer Angriff II“; im Spiel geprüft am 16.10.2026).
// Normales Tempo (2,0 s) hat keine. Das Tempo kommt nur aus dem Zauberbuch (#189): Ein gemessenes Tempo
// (UnitAttackSpeed) verfälschen Buffs des Jägers, die unsichtbar aufs Pet wirken (Segen des Kriegshäuptlings:
// 1,739 s statt 2,0 s). Ein passiver Zauber ohne Rang aus dem Zauberbuch einer Zähmung ist eine Tempo-Fähigkeit;
// welches Tempo er bedeutet, steht nur zur Anzeige da: der häufigste gemessene Wert der Zähmungen mit ihm.
// Die Lehrtiere kommen wie bei den Fähigkeiten aus den Zauber-IDs der Zähmungen (siehe unten).
function traitsFromObservations() {
  const have = new Set(manualAbilities.filter((a) => a.kind === 'trait').map((a) => Math.round(Number(a.speed) * 10)));
  const book = survey.zauberbuch || {};
  const isTempoSpell = (id) => book[id]?.passiv && book[id].rang == null && !survey.raenge[id];
  const speedsOf = new Map();   // Zauber-ID → Map(Tempo × 10 → Anzahl Zähmungen)
  for (const o of observations) {
    if (o.tempo == null) continue;
    const k = Math.round(o.tempo * 10);
    for (const id of o.zauber || []) {
      if (!isTempoSpell(id)) continue;
      const m = speedsOf.get(id) ?? speedsOf.set(id, new Map()).get(id);
      m.set(k, (m.get(k) || 0) + 1);
    }
  }
  const out = [];
  const bySpeed = new Map();
  for (const [id, ks] of speedsOf) {
    if (manualIds.has(Number(id))) continue;   // von Hand gepflegt (Tempo aus der Zauberbeschreibung) geht vor
    const sorted = [...ks].sort((x, y) => y[1] - x[1] || x[0] - y[0]);
    const k = sorted[0][0];
    if (sorted.length > 1) {
      warnings.push(`Tempo-Zauber ${id} trat mit verschiedenen Tempi auf (Buff?): ${sorted.map(([t, n]) => `${t / 10} s ×${n}`).join(', ')}; genommen ${k / 10} s`);
    }
    if (have.has(k) || bySpeed.has(k)) continue;
    const z = book[id];
    bySpeed.set(k, true);
    out.push({
      de: z.name.deDE, en: z.name.enUS ?? z.name.enGB, kind: 'trait', source: 'tame', speed: k / 10, families: [],
      ranks: [{ id: Number(id), rank: 1 }],
      beleg: `passiver Zauber im Zauberbuch, Tempo aus den Zähmungen, seit ${z.datum}`,
    });
  }
  // Tempo-Fähigkeiten von Hand stehen mit denen aus den Zähmungen zusammen, nach dem Tempo (die Liste im Spiel
  // übernimmt im deutschen Client die Reihenfolge der Daten)
  return [...manualAbilities.filter((a) => a.kind === 'trait'), ...out].sort((a, b) => a.speed - b.speed);
}

const abilitiesIn = [
  ...manualAbilities.filter((a) => a.kind !== 'trait'),
  ...abilitiesFromSurvey().filter((a) => !a.ranks.some((r) => manualIds.has(r.id))),
  ...traitsFromObservations(),
];

// ---- Ränge aus fremden Zähmungen (#103) ----
// fremde-raenge.json (tools/import-observations.mjs aus Core/ForeignRanks.lua): Name und Rang, die der eigene Client zu
// einer Zauber-ID aus fremden Zähmungen nannte. Eine ID, die keine Fähigkeit kennt, wird zum Rang, wenn ein eigener
// Melder sie zeigte oder FOREIGN_SURE fremde über zwei Absender. Passt der Name zu einer Fähigkeit, die man von Tieren
// lernt, wird sie ein weiterer Rang davon, ohne Pet-Stufe und TP (die bringt erst die Erhebung, und die geht vor).
// Sonst entsteht eine neue Fähigkeit; dann bricht der Vergleich mit Git unten ab, bis sie geprüft ist (#37).
const foreignRanksIn = fs.existsSync(path.join(OWN, 'fremde-raenge.json')) ? read('fremde-raenge.json') : {};
{
  const knownIds = new Set(abilitiesIn.flatMap((a) => (a.ranks || []).map((r) => r.id)));
  const shownBy = new Map(); // Zauber-ID → { own, reps: Set }
  for (const o of observations) {
    for (const id of o.zauber || []) {
      if (knownIds.has(id) || !foreignRanksIn[id]) continue;
      const e = shownBy.get(id) ?? shownBy.set(id, { own: false, reps: new Set() }).get(id);
      if (ownReps.has(o.melder)) e.own = true; else e.reps.add(o.melder);
    }
  }
  const fresh = new Map(); // Name → neue Fähigkeit
  let added = 0, waiting = 0;
  for (const [id, f] of Object.entries(foreignRanksIn)) {
    need(f.quelle && f.datum, `Fremder Rang ${id} ohne Quelle oder Datum`);
    need(Number.isInteger(f.rang) && f.rang > 0 && f.name && Object.keys(f.name).length, `Fremder Rang ${id} ohne Namen oder Rang`);
    const e = shownBy.get(+id);
    if (!e) continue; // schon bekannt (Erhebung geht vor) oder in keiner Zähmung
    if (!e.own && !enough(e.reps)) { waiting++; continue; }
    const de = f.name.deDE ?? null, en = f.name.enUS ?? f.name.enGB ?? null;
    const a = abilitiesIn.find((x) => x.source === 'tame' && x.kind !== 'trait' && ((de && x.de === de) || (en && x.en === en)));
    const rank = { id: +id, rank: f.rang, level: null, tp: null };
    if (a) {
      if (a.ranks.some((r) => r.rank === f.rang)) {
        warnings.push(`Fremder Rang ${id}: ${label(a)} Rang ${f.rang} gibt es schon unter einer anderen Zauber-ID – nicht übernommen`);
        continue;
      }
      a.ranks.push(rank);
      a.ranks.sort((x, y) => x.rank - y.rank);
    } else {
      const key = de ?? en;
      let n = fresh.get(key);
      if (!n) {
        n = { de, en, kind: 'family', source: 'tame', families: [], ranks: [],
          beleg: `Zähmungen anderer Spieler, Name und Rang vom eigenen Client, seit ${f.datum} (tools/eigene/fremde-raenge.json)` };
        fresh.set(key, n);
        // vor die Tempo-Fähigkeiten: die stehen in den Daten am Ende, nach dem Tempo sortiert (#189)
        const firstTrait = abilitiesIn.findIndex((x) => x.kind === 'trait');
        abilitiesIn.splice(firstTrait < 0 ? abilitiesIn.length : firstTrait, 0, n);
      }
      if (n.ranks.some((r) => r.rank === f.rang)) continue;
      n.ranks.push(rank);
      n.ranks.sort((x, y) => x.rank - y.rank);
    }
    added++;
  }
  if (added || waiting) console.log(`Fremde Ränge: ${added} übernommen, ${waiting} warten auf weitere Melder (ab ${FOREIGN_SURE})`);
}

// ---- Familien aus Zähmungen und fremden Lesungen (#103, #327, #328) ----
// Zeigt ein gezähmtes Tier einen Rang, kann seine Familie die Fähigkeit: mit einer eigenen Zähmung sofort, sonst ab
// FOREIGN_SURE fremden Meldern über zwei Absender, gezählt über alle Ränge der Fähigkeit. Das gilt auch für Ränge, die
// die eigene Erhebung schon kennt; sonst ginge eine Familie verloren, sobald man den Rang selbst gelernt hat. Dazu
// kommt, was der Maintainer bestätigt hat (familien-bestaetigt.json). Weggenommen wird nie etwas.
// Fremde Lesungen der Wildtierausbildung (erhebung-fremd.json, siehe unten) zählen mit den Zähmungen zusammen: Wer beides
// meldet, zählt einmal. Zeigt ein Stück eine andere Pet-Stufe als die bekannte, belegt es keine Familie.
const foreignReadingsIn = fs.existsSync(path.join(OWN, 'erhebung-fremd.json')) ? read('erhebung-fremd.json') : [];
const famProof = new Map(); // `Zauber-ID des ersten Rangs:Familie` → Text für die Ausgabe
const famKey = (a, fam) => `${a.ranks[0].id}:${fam}`;
const waitingFams = []; // { a, fam, reps }
{
  const famOf = (npc) => beastsIn[npc]?.fam ?? sightingsAll.find((s) => s.npc === npc && s.familie)?.familie ?? null;
  const byRank = new Map(abilitiesIn.filter((a) => a.kind === 'family').flatMap((a) => a.ranks.map((r) => [r.id, a])));
  const shown = new Map(); // Fähigkeit → Map(Familie → { own, reps: Set })
  for (const o of observations) {
    const list = new Set((o.zauber || []).map((id) => byRank.get(id)).filter(Boolean));
    const fam = list.size ? famOf(o.npc) : null;
    if (fam == null) continue;
    for (const a of list) {
      const m = shown.get(a) ?? shown.set(a, new Map()).get(a);
      const e = m.get(fam) ?? m.set(fam, { own: false, reps: new Set() }).get(fam);
      if (ownReps.has(o.melder)) e.own = true; else e.reps.add(o.melder);
    }
  }
  for (const e of foreignReadingsIn) {
    const ids = Object.keys(e.zeilen || {}).map(Number);
    const a = byRank.get(ids[0]);
    if (!a || ownReps.has(e.melder) || !ids.every((id) => byRank.get(id) === a)) continue;
    if (ids.some((id) => {
      const known = a.ranks.find((r) => r.id === id).level, seen = e.stufen?.[id] ?? null;
      return known != null && seen != null && known !== seen;
    })) continue;
    const m = shown.get(a) ?? shown.set(a, new Map()).get(a);
    (m.get(e.familie) ?? m.set(e.familie, { own: false, reps: new Set() }).get(e.familie)).reps.add(e.melder);
  }
  const addFams = (a, fams) => { a.families = [...new Set([...(a.families || []), ...fams])].sort((x, y) => x - y); };
  for (const [a, m] of shown) addFams(a, [...m].filter(([, e]) => e.own || enough(e.reps)).map(([fam]) => fam));
  for (const c of famConfirmed) {
    const text = `Bestätigte Familie ${c.familie} zu ${c.faehigkeit} (${c.rang})`;
    need(c.quelle && c.datum, `${text} ohne Quelle oder Datum`);
    need(Number.isInteger(c.familie) && byRank.has(c.rang), `${text}: Familie ungültig oder Rang gehört zu keiner Fähigkeit einer Familie`);
    if (byRank.has(c.rang)) {
      addFams(byRank.get(c.rang), [c.familie]);
      famProof.set(famKey(byRank.get(c.rang), c.familie), 'vom Maintainer bestätigt');
    }
  }
  for (const c of famPrices) {
    const a = byRank.get(c.rang), text = `Kosten je Familie ${c.familie} zu ${c.faehigkeit} (${c.rang})`;
    need(c.quelle && /^\d{4}-\d{2}-\d{2}$/.test(c.datum || ''), `${text} ohne Quelle oder Datum`);
    need(Number.isInteger(c.familie) && a, `${text}: Familie ungültig oder Rang gehört zu keiner Fähigkeit einer Familie`);
    if (!a) continue;
    addFams(a, [c.familie]);
    famProof.set(famKey(a, c.familie), 'kosten-je-familie.json');
  }
  for (const [a, m] of shown) {
    for (const [fam, e] of m) {
      if (!a.families.includes(fam)) waitingFams.push({ a, fam, reps: e.reps.size });
      else if (e.own) famProof.set(famKey(a, fam), 'eigene Zähmung');
      else if (enough(e.reps)) famProof.set(famKey(a, fam), `${e.reps.size} Melder`);
    }
  }
}

// ---- Werte aus fremden Lesungen der Wildtierausbildung (#111) ----
// erhebung-fremd.json (tools/import-observations.mjs aus Core/Readings.lua): je Eintrag ein Stück einer bestätigten
// Lesung eines anderen Spielers, alle Ränge einer Fähigkeit mit „Status/angezeigte TP“ und Pet-Stufe. Daraus ergibt
// sich je Rang wie bei den eigenen Lesungen (#210) der volle Preis: unter dem aktuellen Rang (höchster gelernter) der
// angezeigte, darüber angezeigt + Preis des aktuellen. Dieselbe Prüfung wie im Addon (ns.CheckReading): Ränge einer
// Fähigkeit, die die Daten der Familie zuordnen, kein Widerspruch zu bekannten Werten – sonst zählt das Stück nicht.
// Ein Wert gilt ab FOREIGN_SURE Meldern über zwei Absender (enough). Bei den TP gewinnt unter diesen Werten der höchste
// (Maintainer, 29.12.2026, #328; bis dahin der mit den meisten Meldern), bei der Pet-Stufe der mit den meisten Meldern
// (bei Gleichstand keiner); 0 TP erst, wenn Lesungen aus zwei Familien ihn zeigen (wie bei den eigenen, #4). Nur
// Lücken: Was Stammdaten und eigene Erhebung kennen, bleibt (#124), außer einer 0, die nur aus eigenen Lesungen zweier
// Familien folgt (zeroPrices): Zeigen genug fremde Lesungen einen Preis, gilt der. Übernommene Werte rechnen in der
// nächsten Runde mit (ein höherer Rang über einem eben übernommenen).
const foreignValues = []; // für die Ausgabe: übernommene Werte
{
  for (const e of foreignReadingsIn) {
    need(e.melder && e.familie && e.zeilen && e.datum, `Fremde Lesung ohne Melder, Familie, Zeilen oder Datum (erhebung-fremd.json)`);
  }
  const rankIndex = new Map();
  for (const a of abilitiesIn) {
    if (a.kind === 'trait') continue;
    for (const r of a.ranks || []) rankIndex.set(r.id, { a, r });
  }
  const fits = (a, fam) => a.kind !== 'family' || (a.families || []).includes(fam);
  // 0 TP aus zwei eigenen Familien gegen einen fremden Preis (#328)
  for (const id of zeroPrices) {
    const { a, r } = rankIndex.get(id) ?? {};
    if (!r || r.tp !== 0) continue;
    const prices = new Map(); // Preis → Melder
    for (const e of foreignReadingsIn) {
      if (ownReps.has(e.melder) || !(id in (e.zeilen || {})) || !fits(a, e.familie)) continue;
      const rows = Object.entries(e.zeilen).map(([x, v]) => ({ r: rankIndex.get(+x)?.r, v: String(v).split('/') }));
      const [, shown] = String(e.zeilen[id]).split('/');
      if (!(Number(shown) > 0) || rows.some((x) => x.r && x.v[0] === 'used' && x.r.rank <= r.rank)) continue; // Aufpreis
      (prices.get(Number(shown)) ?? prices.set(Number(shown), new Set()).get(Number(shown))).add(e.melder);
    }
    const best = Math.max(0, ...[...prices].filter(([, reps]) => enough(reps)).map(([v]) => v));
    if (best > 0) {
      r.tp = best;
      foreignValues.push(`${label(a)} R${r.rank} (${id}): TP ${best} (${prices.get(best).size} Melder) statt 0 aus eigenen Lesungen`);
    }
  }
  let rejected = 0, waitingValues = 0;
  for (let round = 0; round < 10; round++) {
    const cand = { tp: new Map(), level: new Map() }; // Zauber-ID → Map(Wert → { reps, fams })
    rejected = 0;
    for (const e of foreignReadingsIn) {
      if (ownReps.has(e.melder)) continue;
      const rows = Object.entries(e.zeilen || {}).map(([id, v]) => {
        const [status, shown] = String(v).split('/');
        return { status, shown: Number(shown), lvl: e.stufen?.[id] ?? null, hit: rankIndex.get(+id) };
      });
      if (!rows.length || rows.some((x) => !x.hit || !Number.isFinite(x.shown))) { rejected++; continue; }
      const a = rows[0].hit.a;
      if (rows.some((x) => x.hit.a !== a) || !fits(a, e.familie)) { rejected++; continue; }
      let cur = null;
      for (const x of rows) if (x.status === 'used' && (!cur || x.hit.r.rank > cur.rank)) cur = x.hit.r;
      const values = [];
      let bad = false;
      for (const x of rows) {
        const r = x.hit.r;
        if (x.lvl != null) {
          if (r.level != null) { if (r.level !== x.lvl) bad = true; } else values.push(['level', r.id, x.lvl]);
        }
        let full = null;
        if (!cur || r.rank < cur.rank) full = x.shown;
        else if (r.rank > cur.rank && priceOf(cur, e.familie) != null) full = x.shown + priceOf(cur, e.familie);
        if (full == null) continue;
        if (priceOf(r, e.familie) != null) { if (priceOf(r, e.familie) !== full) bad = true; } else values.push(['tp', r.id, full]);
      }
      if (bad) { rejected++; continue; }
      for (const [k, id, v] of values) {
        const m = cand[k].get(id) ?? cand[k].set(id, new Map()).get(id);
        const c = m.get(v) ?? m.set(v, { reps: new Set(), fams: new Set() }).get(v);
        c.reps.add(e.melder);
        c.fams.add(e.familie);
      }
    }
    let changed = false;
    waitingValues = 0;
    for (const k of ['tp', 'level']) {
      for (const [id, m] of cand[k]) {
        const sorted = [...m].sort((x, y) => y[1].reps.size - x[1].reps.size);
        // TP: der höchste Wert, den genug Melder zeigen (#328); Pet-Stufe: der mit den meisten Meldern
        const priced = k === 'tp' ? sorted.filter(([, x]) => enough(x.reps)).sort((x, y) => y[0] - x[0])[0] : null;
        const [v, c] = priced ?? sorted[0];
        const tie = !priced && sorted[1] && sorted[1][1].reps.size === c.reps.size;
        if (tie || !enough(c.reps) || (k === 'tp' && v === 0 && c.fams.size < 2)) { waitingValues++; continue; }
        const { a, r } = rankIndex.get(id);
        r[k] = v;
        changed = true;
        const what = k === 'tp' ? 'TP' : 'Pet-Stufe';
        foreignValues.push(`${label(a)} R${r.rank} (${id}): ${what} ${v} (${c.reps.size} Melder)`);
        if (sorted.length > 1) {
          warnings.push(`Fremde Lesungen widersprechen sich bei ${label(a)} R${r.rank} (${id}), ${what}: `
            + sorted.map(([val, x]) => `${val} (${x.reps.size} Melder)`).join(', ') + ` – genommen ${v}`);
        }
      }
    }
    if (!changed) break;
  }
  if (foreignValues.length) console.log(`Werte aus fremden Lesungen (${foreignValues.length}):\n  ` + foreignValues.join('\n  '));
  if (foreignReadingsIn.length) {
    console.log(`Fremde Lesungen: ${foreignReadingsIn.length}, davon nicht verwertbar ${rejected}; `
      + `${waitingValues} Werte warten auf weitere Melder (ab ${FOREIGN_SURE})`);
  }
}

// ---- Kosten je Familie (#333) ----
// Eine Ausnahme liegt unter dem Normalpreis. Zeigen neuere Lesungen dieser Familie wieder den Normalpreis (eine eigene
// oder FOREIGN_SURE Melder über zwei Absender), entfällt sie im Spiel von selbst (ns.PriceRefuted in Core/Readings.lua);
// hier steht dann ein Hinweis, der Eintrag wird von Hand gelöscht.
{
  const index = new Map(abilitiesIn.flatMap((a) => (a.ranks || []).map((r) => [r.id, { a, r }])));
  const texts = [];
  for (const c of famPrices) {
    const { a, r } = index.get(c.rang) ?? {};
    if (!r) continue;   // schon oben gemeldet
    const text = `${label(a)} R${r.rank} (${c.rang}), Familie ${c.familie}`;
    need(Number.isInteger(c.tp) && c.tp >= 0 && r.tp != null && c.tp < r.tp,
      `Kosten je Familie: ${text}: ${c.tp} TP liegen nicht unter dem Normalpreis (${r.tp ?? 'unbekannt'})`);
    texts.push(`${text}: ${c.tp} statt ${r.tp} TP`);
    const normal = (zeilen) => Number(String(zeilen?.[c.rang] ?? '').split('/')[1]) === r.tp;
    const own = (survey.listen[c.familie] || []).some((l) => l.datum > c.datum && normal(l.zeilen));
    const reps = new Set(foreignReadingsIn.filter((e) => !ownReps.has(e.melder) && e.familie === c.familie
      && e.datum > c.datum && normal(e.zeilen)).map((e) => e.melder));
    if (own || enough(reps)) {
      warnings.push(`Kosten je Familie überholt: ${text} kostet nach neueren Lesungen ${r.tp} TP `
        + `(${own ? 'eigene Lesung' : `${reps.size} Melder`}); Eintrag in kosten-je-familie.json löschen`);
    }
  }
  if (texts.length) console.log(`Kosten je Familie (${texts.length}):\n  ` + texts.join('\n  '));
}

// ---- Abweichende Lesungen (#328) ----
// Eigene und fremde Lesungen, die einem TP-Preis oder einer Pet-Stufe von oben widersprechen, zur Durchsicht vor dem
// Import: Im Spiel hat sich etwas geändert, oder eine Angabe stimmt nicht. Ändern tut sich dadurch nichts. Je Rang und
// Wert eine Zeile, denn eine Änderung trifft meist alle Familien. Ein kleinerer Preis, der sich als Aufpreis gegenüber
// einem niedrigeren Rang erklären lässt, zählt nicht (wie bei den Hinweisen zu den eigenen Lesungen).
const deviations = new Map(); // `Zauber-ID|Art|Wert|erwartet` → { a, r, kind, value, expected, fams: Familie → { own, reps }, reps, own, first, last }
{
  const index = new Map(abilitiesIn.filter((a) => a.kind !== 'trait').flatMap((a) => a.ranks.map((r) => [r.id, { a, r }])));
  const note = (hit, kind, value, expected, fam, melder, datum) => {
    const key = `${hit.r.id}|${kind}|${value}|${expected}`;
    const e = deviations.get(key) ?? deviations.set(key,
      { ...hit, kind, value, expected, fams: new Map(), reps: new Set(), own: false, first: datum, last: datum }).get(key);
    const x = e.fams.get(fam) ?? e.fams.set(fam, { own: false, reps: new Set() }).get(fam);
    for (const y of [e, x]) if (melder == null) y.own = true; else y.reps.add(melder);
    if (datum < e.first) e.first = datum;
    if (datum > e.last) e.last = datum;
  };
  const compare = (fam, zeilen, stufen, melder, datum) => {
    const rows = Object.entries(zeilen || {}).map(([id, v]) => {
      const [status, shown] = String(v).split('/');
      return { hit: index.get(+id), id, status, shown: Number(shown) };
    }).filter((x) => x.hit && Number.isFinite(x.shown));
    const current = new Map(); // Fähigkeit → aktueller Rang; einen mitgebrachten zeigt die eigene Liste mit 0 (#4)
    for (const { hit, id, status, shown } of rows) {
      const brought = melder == null && shown === 0 && (survey.zauberbuch?.[id]?.familien || []).map(Number).includes(fam);
      if ((status === 'used' || brought) && hit.r.rank > (current.get(hit.a)?.rank ?? 0)) current.set(hit.a, hit.r);
    }
    for (const { hit, id, shown } of rows) {
      const { a, r } = hit, cur = current.get(a), level = stufen?.[id] ?? null;
      if (level != null && r.level != null && level !== r.level) note(hit, 'Pet-Stufe', level, r.level, fam, melder, datum);
      const price = priceOf(r, fam), paid = cur && priceOf(cur, fam);   // mit den Ausnahmen je Familie (#333)
      let full = null;
      if (!cur || r.rank < cur.rank) full = shown; else if (r.rank > cur.rank && paid != null) full = shown + paid;
      if (full == null || price == null || full === price) continue;
      if (a.ranks.some((x) => x.rank < r.rank && priceOf(x, fam) > 0 && priceOf(x, fam) === price - full)) continue;
      note(hit, 'TP', full, price, fam, melder, datum);
    }
  };
  for (const [fam, ls] of Object.entries(survey.listen)) {
    // bis #111 (Release 1.4.0 vom 21.11.2026) galt eine Liste schon nach einmaligem Öffnen; die alten bleiben hier weg
    for (const l of ls) if (l.datum >= '2026-11-22') compare(+fam, l.zeilen, null, null, l.datum);
  }
  for (const e of foreignReadingsIn) if (!ownReps.has(e.melder)) compare(e.familie, e.zeilen, e.stufen, e.melder, e.datum);
}

// ---- Fähigkeiten ----
const spellRank = new Map(); // Zauber-ID → { a, rank }
for (const a of abilitiesIn) {
  need(a.en || a.de, `Fähigkeit ohne Namen: ${JSON.stringify(a).slice(0, 80)}`);
  need(a.beleg, `Fähigkeit ${label(a)} ohne Beleg`);
  need(['general', 'family', 'trait'].includes(a.kind), `Fähigkeit ${label(a)}: unbekannte Art ${a.kind}`);
  need(Array.isArray(a.ranks) && a.ranks.length, `Fähigkeit ${label(a)} ohne Ränge`);
  for (const r of a.ranks || []) {
    need(Number.isInteger(r.id) && (r.id > 0 || a.kind === 'trait'), `Fähigkeit ${label(a)}: Rang ohne Zauber-ID`);
    need(!spellRank.has(r.id), `Zauber-ID ${r.id} doppelt`);
    spellRank.set(r.id, { a, rank: r.rank });
  }
}

// ---- Familien und Tiere: nur mit Beleg ----
for (const [id, f] of Object.entries(familiesIn)) need(f.beleg || (f.quelle && f.datum), `Familie ${id} ohne Beleg`);   // quelle und datum aus dem Import (#292)
for (const [id, b] of Object.entries(beastsIn)) need(b.beleg, `Tier ${id} ohne Beleg`);

// ---- Lehrtiere aus den Beobachtungen beim Zähmen ----
// je Fähigkeit: "npc:rang" → { own: bool, reps: Set }
const seen = new Map(abilitiesIn.map((a) => [a, new Map()]));
const note = (a, npc, rank, rep) => {
  const k = `${npc}:${rank}`;
  const e = seen.get(a).get(k) || { npc, rank, own: false, reps: new Set() };
  e.reps.add(rep);
  if (ownReps.has(rep)) e.own = true;
  seen.get(a).set(k, e);
};
// Stufen je Tier aus den Beobachtungen: eigene sofort, fremde erst ab FOREIGN_SURE Meldern des Tiers (#103)
const levelsOf = new Map(); // NPC-ID → { own: [Stufen], foreign: [Stufen], reps: Set }
let unknownSpells = 0;
for (const o of observations) {
  need(o.melder, `Beobachtung ohne Melder: ${JSON.stringify(o)}`);
  const l = levelsOf.get(o.npc) ?? levelsOf.set(o.npc, { own: [], foreign: [], reps: new Set() }).get(o.npc);
  if (ownReps.has(o.melder)) l.own.push(o.stufe); else { l.foreign.push(o.stufe); l.reps.add(o.melder); }
  for (const id of o.zauber || []) {
    const hit = spellRank.get(id);
    if (!hit) { unknownSpells++; continue; }
    if (hit.a.source === 'trainer') continue; // vom Tierausbilder, sagt nichts über das Tier
    note(hit.a, o.npc, hit.rank, o.melder);
  }
}

const level = new Map(); // NPC-ID → [min, max]
for (const [npc, l] of levelsOf) {
  const use = l.own.length ? l.own : enough(l.reps) ? l.foreign : null;
  if (use) level.set(npc, [Math.min(...use), Math.max(...use)]);
}

// ---- Befunde ----
// Ein Befund nennt die Fähigkeit über die Zauber-ID des Rangs (zauber) oder ihren Namen (ability)
const byName = new Map(abilitiesIn.flatMap((a) => [[a.en, a], [a.de, a]]).filter(([n]) => n));
const refuted = new Set();
for (const c of corrections) {
  need(c.quelle && c.datum, `Befund zu ${c.npc} ohne Quelle oder Datum`);
  const a = (c.zauber && spellRank.get(c.zauber)?.a) || byName.get(c.ability);
  if (!a) continue; // Fähigkeit noch nicht erhoben
  if (c.befund === 'bestätigt') {
    const k = `${c.npc}:${c.rank}`;
    const e = seen.get(a).get(k) || { npc: c.npc, rank: c.rank, own: false, reps: new Set() };
    e.own = true;
    seen.get(a).set(k, e);
  } else if (c.befund === 'widerlegt') refuted.add(`${label(a)}:${c.npc}:${c.rank}`);
}

// ---- Widerlegt und Widersprüche ----
// Die Fähigkeiten hängen an der NPC-ID, nur der Rang an der Stufe. Eine Zähmung widerlegt ein Paar, wenn
// die Stufe reichte und weder dieser noch ein höherer Rang da war (das Zauberbuch zeigt nur den höchsten).
// Eigene Zähmungen gelten als bewiesen: Widerlegt eine eigene ein Paar, das kein eigener Charakter gesehen
// hat, fällt es heraus. Unter Fremden geht gesehen vor. Jeder Widerspruch wird gemeldet – dann wackelt
// die Annahme, dass die NPC-ID die Fähigkeiten festlegt. Eine Zähmung mit einer Zauber-ID, die zu keiner
// erhobenen Fähigkeit gehört, widerlegt nichts: Die ID kann ein höherer Rang sein (#114, wie ns.HasUnknownSpell).
// Hat das Tier den Rang schon unter dessen Pet-Stufe gezeigt (Ducken 4 ab Pet-Stufe 35 auf Stufe 15), widerspricht eine
// Zähmung ohne ihn schon ab dieser Stufe (#311). Das wird nur gemeldet: Von selbst entfällt ein Paar erst ab der
// Pet-Stufe, denn eine einzelne falsche fremde Meldung könnte die Grenze zu weit senken.
const hasUnknown = (o) => (o.zauber || []).some((id) => !spellRank.has(id));
for (const [a, pairs] of seen) {
  if (a.kind === 'trait') continue;
  for (const e of pairs.values()) {
    const r = a.ranks.find((x) => x.rank === e.rank);
    const higher = a.ranks.filter((x) => x.rank > e.rank).map((x) => x.id);
    // Ein Rang ohne Pet-Stufe (aus einem Zauberbuch oder aus fremden Zähmungen) widerlegt nichts (#103, wie verdict in
    // Core/Observe.lua): Man weiß nicht, ab welcher Stufe er käme.
    if (r.level == null) continue;
    const from = Math.min(r.level, ...observations.filter((o) => o.npc === e.npc && (o.zauber || []).includes(r.id))
      .map((o) => o.stufe));
    const against = observations.filter((o) => o.npc === e.npc && o.stufe >= from && !hasUnknown(o)
      && !(o.zauber || []).includes(r.id) && !higher.some((id) => (o.zauber || []).includes(id)));
    if (!against.length) continue;
    const ownAgainst = !e.own && against.some((o) => ownReps.has(o.melder) && o.stufe >= r.level);
    if (ownAgainst) refuted.add(`${label(a)}:${e.npc}:${e.rank}`);
    warnings.push(`Widerspruch: NPC ${e.npc} mit ${label(a)} ${e.rank} gesehen, aber ${against.length} Zähmung(en) `
      + `ohne (Stufe ${against.map((o) => o.stufe).join(', ')})`
      + (ownAgainst ? ' – eigene Zähmung entscheidet, das Paar entfällt' : ''));
  }
}

// ---- Fundorte (Promille, wie bisher im Addon) ----
const coords = {};
for (const p of places) {
  need(p.quelle && p.datum, `Fundort zu ${p.npc} ohne Quelle oder Datum`);
  need(Number.isInteger(p.map), `Fundort zu ${p.npc} ohne uiMapID`);
  if (blocked(p.npc, p.map)) { blockedOut++; continue; }
  const list = ((coords[p.npc] ??= {})[p.map] ??= []);
  for (const [x, y] of p.punkte) list.push(Math.round(x * 10), Math.round(y * 10));
}
// Zellen aus dem Spiel: Mittelpunkt jeder Zelle (Raster 50 × 50, Core/Places.lua). Eigene sofort, fremde wie
// Zähmungen und Sichtungen: ab FOREIGN_SURE verschiedenen Meldern, ein eigenes Kürzel gilt als eigen (#2).
const CELL_ALPHA = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmn';
const shipCells = new Map(); // "npc:map" → Set der Zellen
for (const [npc, maps] of Object.entries(cells)) {
  for (const [map, s] of Object.entries(maps)) {
    if (blocked(npc, map)) { blockedOut++; continue; }
    const set = shipCells.get(`${npc}:${map}`) ?? new Set();
    for (const c of s.match(/../g) || []) set.add(c);
    shipCells.set(`${npc}:${map}`, set);
  }
}
let foreignShipped = 0;
for (const [npc, maps] of Object.entries(foreignCells)) {
  for (const [map, byRep] of Object.entries(maps)) {
    if (blocked(npc, map)) { blockedOut++; continue; }
    const reps = new Map(); // Zelle → Set der Melder
    for (const [rep, s] of Object.entries(byRep)) {
      for (const c of s.match(/../g) || []) (reps.get(c) ?? reps.set(c, new Set()).get(c)).add(rep);
    }
    const set = shipCells.get(`${npc}:${map}`) ?? new Set();
    for (const [c, who] of reps) {
      if (set.has(c)) continue;
      if (enough(who) || [...who].some((r) => ownReps.has(r))) { set.add(c); foreignShipped++; }
    }
    if (set.size) shipCells.set(`${npc}:${map}`, set);
  }
}
for (const [key, set] of shipCells) {
  const [npc, map] = key.split(':');
  const list = ((coords[npc] ??= {})[map] ??= []);
  for (const c of set) {
    const cx = CELL_ALPHA.indexOf(c[0]), cy = CELL_ALPHA.indexOf(c[1]);
    need(cx >= 0 && cy >= 0, `Zelle „${c}“ bei ${npc} ungültig`);
    list.push(Math.round((cx + 0.5) * 20), Math.round((cy + 0.5) * 20));
  }
}
if (foreignShipped) console.log(`${foreignShipped} fremde Fundort-Zellen belegt (ab ${FOREIGN_SURE} Meldern)`);

// ---- Instanzen (#231) ----
const instances = {};
for (const [id, e] of Object.entries(instancesIn)) {
  need(e && e.quelle && e.datum, `Instanz ${id} ohne Quelle oder Datum`);
  need(['party', 'raid'].includes(e?.typ), `Instanz ${id}: Typ „${e?.typ}“ unbekannt`);
  instances[id] = { typ: e.typ };
}
const instanceZones = new Set();
for (const maps of Object.values(coords)) {
  for (const z of Object.keys(maps)) if (+z > INSTANCE_BASE) instanceZones.add(+z - INSTANCE_BASE);
}
for (const id of [...instanceZones].sort((a, b) => a - b)) {
  if (!instances[id]) warnings.push(`Instanz ${id} (Zone ${INSTANCE_BASE + id}) ohne Eintrag in instanzen.json – ohne Typ übernommen`);
}

if (problems.length) {
  console.error(`Abbruch – ${problems.length} Angaben ohne Beleg oder fehlerhaft:\n  ` + problems.join('\n  '));
  process.exit(1);
}

// ---- Ausgabe ----
// Ein Paar kommt in die Daten, wenn eine eigene Zähmung es zeigt (belegt) oder fremde Melder über zwei Absender:
// ab FOREIGN_SURE belegt, ab FOREIGN_UNSURE unsicher (#103). Was weniger zeigen, wartet auf weitere Melder.
// Kosten je Familie (#333): tpFam = { Familien-ID: [TP, seit] }; widerlegen können sie nur Lesungen nach „seit“, dem Ende
// des Tages, an dem die Ausnahme gesehen wurde
const exceptions = (id) => {
  const list = famPrices.filter((c) => c.rang === id);
  return list.length ? { tpFam: Object.fromEntries(list.map((c) => [c.familie, [c.tp, Date.parse(c.datum) / 1000 + 86400]])) } : {};
};
let tooFew = 0;
const abilities = abilitiesIn.map((a) => {
  const teach = [...seen.get(a).values()]
    .filter((e) => !refuted.has(`${label(a)}:${e.npc}:${e.rank}`))
    .filter((e) => e.own || enough(e.reps, FOREIGN_UNSURE) || (tooFew++, false))
    .map((e) => ({ id: e.npc, rank: e.rank, conf: e.own || enough(e.reps) ? CONF_SURE : CONF_UNSURE }))
    .sort((x, y) => x.rank - y.rank || x.conf - y.conf || x.id - y.id);
  return {
    en: a.en || null, de: a.de || null, icon: a.icon || null, kind: a.kind, source: a.source || 'unknown',
    speed: a.kind === 'trait' ? Number(a.speed) : null,
    families: a.families || [],
    ranks: a.ranks.map((r) => ({ id: r.id, rank: r.rank, level: r.level ?? null, tp: r.tp ?? null, ...exceptions(r.id) })),
    teach,
  };
});

// ---- Sichtungen: Name, Stufe, Familie, Einstufung je Tier ----
// Eigene Sichtungen zählen sofort, fremde erst, wenn FOREIGN_SURE verschiedene Melder das Tier gesehen haben (wie
// beim Zähmen). Familie und Einstufung: die eigene, sonst die häufigste.
// Namen (#3, #47): je Sprache aus den Sichtungen dieser Sprache. Sie kommen nur an Tiere, die ohnehin ausgeliefert
// werden (siehe beastIds unten). Der eigene Name geht vor; ein fremder nur, wenn genug verschiedene Melder ihn nennen
// (enough), unter mehreren der mit den meisten Meldern. Mehrere Namen je Tier und Sprache stehen unter „Hinweise“.
const sighted = new Map(); // NPC-ID → { de, en, fam, cls, min, max }
const sightedNames = new Map(); // NPC-ID → { de, en }
{
  const byNpc = new Map();
  for (const s of sightings) {
    need(s.melder, `Sichtung ohne Melder: ${JSON.stringify(s)}`);
    if (!byNpc.has(s.npc)) byNpc.set(s.npc, []);
    byNpc.get(s.npc).push(s);
  }
  const pick = (list, f) => {
    const own = list.find((s) => ownReps.has(s.melder) && f(s) != null);
    if (own) return f(own);
    const count = new Map();
    for (const s of list) if (f(s) != null) count.set(f(s), (count.get(f(s)) || 0) + 1);
    return [...count].sort((x, y) => y[1] - x[1])[0]?.[0] ?? null;
  };
  const pickName = (npc, lang, list) => {
    const own = list.find((s) => ownReps.has(s.melder));
    const reps = new Map(); // Name → Set der Melder
    for (const s of list) {
      if (!reps.has(s.name)) reps.set(s.name, new Set());
      reps.get(s.name).add(s.melder);
    }
    if (reps.size > 1) {
      warnings.push(`Tier ${npc} (${lang}): mehrere Namen – `
        + [...reps].map(([n, r]) => `„${n}“ (${r.size} Melder)`).join(', '));
    }
    if (own) return own.name;
    const best = [...reps].filter(([, r]) => enough(r)).sort((x, y) => y[1].size - x[1].size)[0];
    return best ? best[0] : null;
  };
  for (const [npc, list] of byNpc) {
    sightedNames.set(npc, {
      de: pickName(npc, 'deDE', list.filter((s) => s.sprache === 'deDE')),
      en: pickName(npc, 'enUS', list.filter((s) => s.sprache === 'enUS' || s.sprache === 'enGB')),
    });
    const own = list.filter((s) => ownReps.has(s.melder));
    const foreignReps = new Set(list.filter((s) => !ownReps.has(s.melder)).map((s) => s.melder));
    const use = own.length ? own : enough(foreignReps) ? list : null;
    if (!use) continue;
    const levels = use.map((s) => s.stufe);
    sighted.set(npc, {
      fam: pick(use, (s) => s.familie), cls: pick(use, (s) => s.einstufung),
      min: Math.min(...levels), max: Math.max(...levels),
    });
  }
}

// Jedes Tier, das etwas beibringt, einen Fundort hat oder gesichtet wurde. Von Hand Gepflegtes geht vor,
// dann die Sichtung; die Stufe umfasst Sichtungen und Zähmungen.
// Ein gesperrtes Tier ohne Fundort und ohne Lehre fällt ganz heraus (#90): Von ihm weiß man nur, dass es nicht
// zähmbar ist. Von Hand Gepflegtes bleibt.
const teachers = new Set(abilities.flatMap((a) => a.teach.map((t) => t.id)));
// Nachweis (#305): Nur gesichtet reicht nicht. Ein Tier braucht dazu eine Zähmung oder eine Fundort-Zelle; sonst ist
// offen, ob man es überhaupt finden und zähmen kann (oft Tiere von NPCs aus der Zeit vor dem Filter #229). Gesperrt wird
// nichts: Es wird weiter gesammelt. Gibt es einen Nachweis, aber noch unter der Melder-Schwelle, entscheidet der
// Maintainer (#323, unten bei „Unter der Schwelle“).
const proven = new Set(observations.map((o) => o.npc));
for (const src of [cells, foreignCells]) {
  for (const [npc, maps] of Object.entries(src)) {
    if (Object.keys(maps).some((map) => !blocked(npc, map))) proven.add(Number(npc));
  }
}
// Zähmbarkeit (#306): letzte Zähmung und Angaben aus Wildtierkunde je Tier. „Zähmbar“ gilt mit einer eigenen Angabe
// sofort, sonst ab FOREIGN_SURE Meldern über zwei Absender. Als Nachweis im Sinn von #305 zählt es nicht: Es belegt
// nicht, dass man das Tier findet.
const lastTame = new Map(); // NPC-ID → Zeit
for (const o of observations) lastTame.set(o.npc, Math.max(lastTame.get(o.npc) ?? 0, o.zeit));
const lore = new Map(); // NPC-ID → { yes: [Angabe, …], no: [Angabe, …] }
for (const e of tameableIn) {
  need(Number.isInteger(e.npc) && typeof e.zaehmbar === 'boolean' && e.zeit && e.melder, `Wildtierkunde: unbrauchbarer Eintrag ${JSON.stringify(e)}`);
  const l = lore.get(e.npc) ?? lore.set(e.npc, { yes: [], no: [] }).get(e.npc);
  l[e.zaehmbar ? 'yes' : 'no'].push(e);
}
const loreYes = (npc) => {
  const yes = lore.get(npc)?.yes || [];
  return yes.some((e) => ownReps.has(e.melder)) || enough(new Set(yes.map((e) => e.melder)));
};
const unproven = [];
const beastIds = new Set([
  ...Object.keys(beastsIn).map(Number),
  ...Object.keys(coords).map(Number),
  ...teachers,
  ...[...sighted.keys()].filter((id) => !(blocks.has(id) && !coords[id] && !teachers.has(id)))
    .filter((id) => proven.has(id) || coords[id] || (unproven.push(id), false)),
]);
{
  const out = unproven.filter((id) => !beastIds.has(id)).sort((x, y) => x - y);
  if (out.length) {
    console.log(`${out.length} Tiere nur gesichtet, ohne Zähmung und ohne Fundort – noch nicht übernommen: `
      + out.map((id) => `${sightedNames.get(id)?.de || sightedNames.get(id)?.en || '?'} (${id})`).join(', '));
  }
}
const beasts = {};
for (const id of [...beastIds].sort((x, y) => x - y)) {
  const b = beastsIn[id] || {};
  const s = sighted.get(id) || {};
  const n = sightedNames.get(id) || {};
  const cn = clientNamesIn[id];
  if (cn && !(cn.quelle && cn.datum)) warnings.push(`Name vom Client zu ${id} ohne Quelle oder Datum – nicht übernommen`);
  const cName = (cn && cn.quelle && cn.datum && cn.name) || {};
  const lv = [level.get(id), s.min != null ? [s.min, s.max] : null].filter(Boolean);
  const min = lv.length ? Math.min(...lv.map((x) => x[0])) : null;
  const max = lv.length ? Math.max(...lv.map((x) => x[1])) : null;
  beasts[id] = {
    de: b.de || n.de || cName.deDE || null, en: b.en || n.en || cName.enUS || cName.enGB || null,
    fam: b.fam ?? s.fam ?? (cn && cn.quelle && cn.datum ? cn.familie : null) ?? null,
    min: b.min ?? min, max: b.max ?? max, cls: b.cls ?? s.cls ?? 0,
  };
  const sk = skinsIn[id];
  if (sk && !(sk.quelle && sk.datum)) warnings.push(`Skin-Nummern zu ${id} ohne Quelle oder Datum – nicht übernommen`);
  const disp = sk && sk.quelle && sk.datum && Array.isArray(sk.disp)
    ? [...new Set(sk.disp.filter((d) => Number.isInteger(d) && d > 0))].sort((x, y) => x - y) : [];
  if (disp.length) beasts[id].disp = disp;
  // offen (#306): weder gezähmt noch nach Wildtierkunde zähmbar; das geht im Addon beim Teilen vor (Core/Tameable.lua)
  if (!lastTame.has(id) && !loreYes(id)) beasts[id].open = true;
}

// ---- Unter der Schwelle (#323) ----
// Im Spiel zeigt das Addon ein Tier außerhalb der Stammdaten erst ab FOREIGN_SURE Meldern (ns.TrophyBeasts, ns.BeastsIn).
// In die Stammdaten kommt oder darin bleibt es darunter nur, wenn der Maintainer es in unter-schwelle.json so entschieden
// hat; ohne Entscheidung bricht der Lauf unten ab. Belegt ist ein Tier mit einem eigenen oder ausgelieferten Fundort,
// einer eigenen Zähmung, von Hand (tiere.json) oder mit FOREIGN_SURE Meldern einer Zähmung oder eines Fundorts, gezählt
// je Tier und Karte wie im Addon (ns.ForeignCellsOk), beides nicht zusammen. „aufnehmen: false“ sperrt nichts: Es wird
// weiter gesammelt. Das Nein gilt auch ab der Schwelle weiter, solange das Tier nie gezähmt wurde und Wildtierkunde es
// nicht als zähmbar zeigt (#327): Mehr Fundorte sagen nicht, dass man es zähmen kann. Danach gilt die Schwelle.
const tamers = new Map(); // NPC-ID → Set(Melder)
for (const o of observations) (tamers.get(o.npc) ?? tamers.set(o.npc, new Set()).get(o.npc)).add(o.melder);
const cellReps = (id) => Object.entries(foreignCells[id] || {}).filter(([map]) => !blocked(id, map))
  .map(([map, byRep]) => [map, new Set(Object.keys(byRep))]);
const sure = (reps) => [...reps].some((r) => ownReps.has(r)) || enough(reps);
const below = []; // { id, b, decision }
for (const id of Object.keys(beasts).map(Number)) {
  const decision = belowIn[id];
  const no = decision && !decision.aufnehmen && !beastsIn[id] && !lastTame.has(id) && !loreYes(id);
  if (!no && (beastsIn[id] || Object.keys(coords[id] || {}).length || sure(tamers.get(id) || new Set())
    || cellReps(id).some(([, reps]) => sure(reps)))) continue;
  below.push({ id, b: beasts[id], decision });
  if (decision && !decision.aufnehmen) {
    delete beasts[id];
    delete coords[id];
    for (const a of abilities) a.teach = a.teach.filter((t) => t.id !== id);
  }
}
const belowDone = Object.keys(belowIn).map(Number).filter((id) => !below.some((x) => x.id === id));

const families = {};
// erhobene Familien (Name, wie der Client ihn nennt), von Hand Gepflegtes geht vor
for (const [id, f] of Object.entries(survey.familien)) families[id] = { de: f.name.deDE || null, en: f.name.enUS || f.name.enGB || null, icon: f.icon ?? null };
for (const [id, f] of Object.entries(familiesIn)) {
  const base = families[id] || {};
  families[id] = { de: f.de || base.de || null, en: f.en || base.en || null, icon: f.icon || base.icon || null };
  // Ernährung (englische Schlüssel) und Spezialisierung (Text je Sprache) der Familie, nur mit Beleg (#292)
  if ((f.ernaehrung || f.spezialisierung) && !(f.quelle && f.datum)) {
    warnings.push(`Ernährung oder Spezialisierung der Familie ${id} ohne Quelle oder Datum – nicht übernommen`);
  } else {
    if (Array.isArray(f.ernaehrung) && f.ernaehrung.length) families[id].diet = f.ernaehrung;
    const sp = f.spezialisierung || {};
    if (sp.deDE) families[id].specDe = sp.deDE;
    if (sp.enUS || sp.enGB) families[id].specEn = sp.enUS || sp.enGB;
  }
}

// Sperrliste fürs Addon (ns.Data.notTameable): nur NPC, Karten und Stufen
const nichtZaehmbar = blockList.map((e) => ({
  npc: e.npc, karten: e.karten ?? null, stufen: e.stufen ?? null,
})).sort((x, y) => x.npc - y.npc);
if (blockedOut) console.log(`${blockedOut} gesperrte Einträge (Sichtungen, Fundorte, Zellen je Karte) nicht übernommen (Sperrliste)`);

// gleiches Aussehen: Nummer → Haupt-Nummer, Ketten aufgelöst, Schleifen fallen weg. Nummern, deren Tier (noch) nicht in
// den Daten steht, bleiben (#305): Sonst zerfiele eine Gruppe, sobald das Tier ihrer Haupt-Nummer fehlt, und ein Tier, das
// zur Laufzeit dazukommt, stünde bis zum nächsten Release auf einer eigenen Kachel.
const knownDisp = new Set(Object.values(beasts).flatMap((b) => b.disp || []));
const sameRaw = {};
for (const [d, e] of Object.entries(sameIn)) {
  if (!(e && e.quelle && e.datum)) { warnings.push(`Gleiches Aussehen zu ${d} ohne Quelle oder Datum – nicht übernommen`); continue; }
  if (!Number.isInteger(e.wie) || String(e.wie) === d) { warnings.push(`Gleiches Aussehen zu ${d}: „wie“ ungültig – nicht übernommen`); continue; }
  sameRaw[d] = e.wie;
}
const sameSkin = {};
for (const d of Object.keys(sameRaw)) {
  let main = sameRaw[d];
  const seen = new Set([Number(d)]);
  while (sameRaw[main] !== undefined && !seen.has(main)) { seen.add(main); main = sameRaw[main]; }
  if (seen.has(main)) { warnings.push(`Gleiches Aussehen: Schleife bei ${d} – nicht übernommen`); continue; }
  sameSkin[d] = main;
}
for (const [d, main] of Object.entries(sameSkin)) { knownDisp.add(Number(d)); knownDisp.add(main); }   // Kameraabstände gelten auch für sie

// Kameraabstand je Familie und je Skin-Nummer (#298): ohne Beleg, außerhalb von 0,3 bis 3,0, zu einer unbekannten
// Familie oder einer Nummer ohne Tier nicht übernommen
const CAM_MIN = 0.3, CAM_MAX = 3.0;
const camFam = {}, camSkin = {};
for (const [part, out, known, what] of [['familien', camFam, (k) => families[k] !== undefined, 'Familie'],
  ['skins', camSkin, (k) => knownDisp.has(Number(k)), 'Skin-Nummer']]) {
  for (const [k, e] of Object.entries(camIn[part] || {})) {
    if (!(e && e.quelle && e.datum)) { warnings.push(`Kameraabstand zu ${what} ${k} ohne Quelle oder Datum – nicht übernommen`); continue; }
    if (typeof e.abstand !== 'number' || e.abstand < CAM_MIN || e.abstand > CAM_MAX) { warnings.push(`Kameraabstand zu ${what} ${k}: „abstand“ ungültig – nicht übernommen`); continue; }
    if (!/^\d+$/.test(k) || !known(k)) { warnings.push(`Kameraabstand: ${what} ${k} unbekannt – nicht übernommen`); continue; }
    out[k] = Math.round(e.abstand * 100) / 100;
  }
}

const data = { generatedAt: new Date().toISOString(), families, beasts, coords, abilities, nichtZaehmbar, instances, sameSkin, camFam, camSkin };

// Feste Regel (#213): Ein höherer Rang derselben Fähigkeit kostet nicht weniger TP und kommt nicht bei einer niedrigeren
// Pet-Stufe. Ein festes Muster über die Fähigkeiten hinweg gibt es nach den eigenen Daten nicht (gleichmäßige Schritte
// etwa nicht: Große Ausdauer 5/10/15/25), deshalb nur diese Regel. Ränge ohne Wert zählen nicht mit.
for (const a of abilities) {
  const ranks = [...a.ranks].sort((x, y) => x.rank - y.rank);
  for (const [key, label] of [['tp', 'TP'], ['level', 'Pet-Stufe']]) {
    let prev = null;
    for (const r of ranks) {
      if (r[key] == null) continue;
      if (prev && r[key] < prev[key]) {
        warnings.push(`${a.de || a.en} R${r.rank}: ${label} ${r[key]} liegt unter R${prev.rank} (${prev[key]})`);
      }
      prev = r;
    }
  }
}

// ---- Grenzfälle bei den Fundorten (#285) ----
// Eine Zelle ist die Position des Spielers (ns.CellHere): Wer an einer Zonengrenze steht, trägt ein Tier aus der
// Nachbarzone in seiner eigenen Zone ein. Verdächtig ist deshalb eine Zone mit wenigen Fundorten, wenn dasselbe Tier
// in einer anderen Zone viele hat. Die Prüfung sperrt nie selbst, denn es gibt richtige Fälle (Krokilisk zwischen
// Durotar und Brachland). Ob die Punkte am Rand liegen, sieht man auf der Karte; die Umrisse der Zonen kennt das Skript
// nicht. Bei einer Zone, die gegenüber HEAD neu ist, bricht es ab (unten, --neue-zonen). Alle Grenzfälle und alle
// Sperren mit Grund grenze stehen am Ende in der Liste zur Durchsicht: Der Maintainer bespricht sie vor jedem Import
// und entscheidet von Fall zu Fall (Regel des Maintainers, 18.12.2026).
const BORDER_FEW = 3, BORDER_RATIO = 3, BORDER_MIN = 6;
const CONTINENTS = new Set([1414, 1415]);   // Kalimdor, Östliche Königreiche: Zellen ohne Zonenkarte (bekannt)
const zoneList = (npc) => Object.entries(data.coords[npc] || {})
  .filter(([z]) => !CONTINENTS.has(+z) && +z < INSTANCE_BASE)
  .map(([z, pts]) => ({ z: +z, pts, n: pts.length / 2 }))
  .sort((a, b) => b.n - a.n || a.z - b.z);
const beastName = (npc) => { const b = beasts[npc] || {}; return `${b.de || b.en || '?'} (${npc})`; };
const others = (list, z) => list.filter((x) => x.z !== z).map((x) => `${x.z}: ${x.n}`).join(', ') || 'keine';
const borderCases = [];
for (const npc of Object.keys(data.coords)) {
  const list = zoneList(npc);
  if (list.length < 2) continue;
  const top = list[0];
  for (const e of list.slice(1)) {
    if (e.n > BORDER_FEW || top.n < BORDER_RATIO * e.n || top.n < BORDER_MIN) continue;
    const where = [];
    for (let i = 0; i < e.pts.length; i += 2) where.push(`${e.pts[i] / 10}/${e.pts[i + 1] / 10}`);
    borderCases.push({ npc, z: e.z, text: `${beastName(npc)} in Zone ${e.z}: ${e.n} ${e.n === 1 ? 'Fundort' : 'Fundorte'} `
      + `(${where.join(', ')} %) – anderswo ${others(list, e.z)}` });
  }
}
const borderBlocks = blockList.filter((e) => e.grund === 'grenze').flatMap((e) => (e.karten || []).map((z) =>
  `gesperrt: ${beastName(e.npc)} in Zone ${z} seit ${e.datum} – Fundorte ${others(zoneList(e.npc), z)}`));

// ---- Zähmbarkeit zur Durchsicht (#306) ----
// Drei Listen, die der Maintainer vor jedem Import durchgeht. Nichts wird von selbst gesperrt oder entsperrt.
// - Verdächtige: von mindestens SUSPECT_SEEN Spielern gesehen (Sichtungen und Fundorte, eigene Charaktere zusammen als
//   einer), aber nie gezähmt und nicht als zähmbar gezeigt. 30, weil von den so oft gesehenen Tieren nur 6 % ohne
//   Zähmung waren (24.12.2026).
// - Vielleicht geändert: Wildtierkunde zeigte „nicht zähmbar“, und danach spricht nichts mehr für zähmbar. Eine ältere
//   Zähmung verdeckt das nicht, damit eine Änderung durch Blizzard auffällt. Verglichen wird auf den Tag, genauer ist
//   die Zeit fremder Angaben nicht.
// - Gesperrt, aber zähmbar: eine Zähmung oder „zähmbar“ zu einem gesperrten Tier, außer Grenzfällen (#285).
const SUSPECT_SEEN = 30;
const seenBy = new Map(); // NPC-ID → Set(Melder, eigene als „eigen“)
const saw = (npc, rep) => (seenBy.get(Number(npc)) ?? seenBy.set(Number(npc), new Set()).get(Number(npc)))
  .add(ownReps.has(rep) ? 'eigen' : rep);
for (const s of sightingsAll) saw(s.npc, s.melder);
for (const npc of Object.keys(cells)) saw(npc, [...ownReps][0]);
for (const [npc, maps] of Object.entries(foreignCells)) for (const m of Object.values(maps)) for (const rep of Object.keys(m)) saw(npc, rep);
const dayOf = (t) => new Date(t * 1000).toISOString().slice(0, 10);
const newest = (l) => Math.max(...l.map((e) => e.zeit));
const loreText = (l, label) => `${label} laut ${l.length} ${l.length === 1 ? 'Melder' : 'Meldern'}`
  + `${l.some((e) => ownReps.has(e.melder)) ? ' (auch eigene Angabe)' : ''}, zuletzt ${dayOf(newest(l))}`;
const tameText = (npc) => (lastTame.has(npc) ? `zuletzt gezähmt ${dayOf(lastTame.get(npc))}` : 'nie gezähmt');
const CLS_NAME = { 1: 'Elite', 2: 'Rar-Elite', 3: 'Boss', 4: 'Rar' };
const suspects = [], changed = [];
for (const npc of Object.keys(beasts).map(Number)) {
  const b = beasts[npc], l = lore.get(npc), seen = seenBy.get(npc)?.size || 0;
  if (b.open && seen >= SUSPECT_SEEN) {
    const lv = b.min == null ? '?' : b.min === b.max ? b.min : `${b.min}-${b.max}`;
    suspects.push({ seen, text: `${beastName(npc)}, Stufe ${lv}${CLS_NAME[b.cls] ? `, ${CLS_NAME[b.cls]}` : ''}: ${seen} Spieler` });
  }
  if (!l?.no.length) continue;
  const pro = Math.max(lastTame.get(npc) ?? 0, loreYes(npc) ? newest(l.yes) : 0);
  if (pro && dayOf(pro) > dayOf(newest(l.no))) continue;
  changed.push(`${beastName(npc)}: ${loreText(l.no, '„nicht zähmbar“')}; `
    + `${l.yes.length ? `${loreText(l.yes, '„zähmbar“')}; ` : ''}${tameText(npc)}`);
}
suspects.sort((a, b) => b.seen - a.seen);
const unblock = [];
for (const [npc, list] of blocks) {
  const hard = list.filter((e) => e.grund !== 'grenze');
  const yes = lore.get(npc)?.yes || [];
  if (!hard.length || !(lastTame.has(npc) || yes.length)) continue;
  unblock.push(`${hard[0].name || beastName(npc)} (${npc}), gesperrt als „${[...new Set(hard.map((e) => e.grund))].join(', ')}“: `
    + `${yes.length ? `${loreText(yes, '„zähmbar“')}; ` : ''}${tameText(npc)}`);
}

// Unter der Schwelle (#323): was man für die Entscheidung braucht, noch offene zuerst
const rawName = (id) => { // auch ein Name, der selbst noch auf Melder wartet, deutsch zuerst
  const list = sightingsAll.filter((x) => x.npc === id && x.name);
  return (list.find((x) => x.sprache === 'deDE') || list[0])?.name;
};
const belowText = ({ id, b, decision }) => {
  const lv = b.min == null ? '?' : b.min === b.max ? b.min : `${b.min}-${b.max}`;
  const fam = families[b.fam]?.de || families[b.fam]?.en || 'Familie unbekannt';
  const places = cellReps(id).map(([map, reps]) => `${map}: ${reps.size}`).join(', ');
  return `${b.de || decision?.name || rawName(id) || b.en || '?'} (${id}), ${fam}, Stufe ${lv}${CLS_NAME[b.cls] ? `, ${CLS_NAME[b.cls]}` : ''}; `
    + `gezähmt von ${tamers.get(id)?.size || 0}; Fundort (Karte: Melder) ${places || 'keiner'}`
    + (decision ? ` → ${decision.aufnehmen ? 'aufgenommen' : 'draußen'} seit ${decision.datum}` : '');
};
const belowOpen = below.filter((x) => !x.decision);

// ---- Vergleich mit dem Stand in Git (#37) ----
// Neue, weggefallene und umgezogene Fähigkeiten (Herkunft tame ↔ trainer) brechen ab, bis man sie geprüft hat und
// mit --neue-faehigkeiten bestätigt: So wären die Jägerzauber aus #34 nicht unbemerkt in die Stammdaten gekommen.
// Verglichen wird mit HEAD, nicht mit der Datei auf der Platte – sonst meldete ein zweiter Lauf nichts mehr.
// Eine Fähigkeit ist dieselbe, wenn sie einen Rang (Zauber-ID) mit ihr teilt.
const countPairs = (d) => d.abilities.reduce((s, a) => s + a.teach.length, 0);
const countPoints = (d) => Object.values(d.coords).reduce((s, z) => s + Object.values(z).reduce((t, l) => t + l.length / 2, 0), 0);
const countRanks = (d) => d.abilities.reduce((s, a) => s + a.ranks.length, 0);
let old = null;
try {
  old = JSON.parse(execFileSync('git', ['show', 'HEAD:tools/data.json'], {
    cwd: path.dirname(HERE), encoding: 'utf8', maxBuffer: 64 * 1024 * 1024, stdio: ['ignore', 'pipe', 'ignore'],
  }));
} catch {
  console.log('Hinweis: kein Stand von tools/data.json in Git – Fähigkeiten nicht verglichen.');
}
const famName = (id) => families[id]?.de ?? families[id]?.en ?? `Familie ${id}`;
if (old) {
  const nameOfAbility = (a) => (a.de || a.en) + (a.kind === 'trait' ? ` ${a.speed} s` : '');
  const describe = (a) => `${nameOfAbility(a)}${a.de && a.en ? ` / ${a.en}` : ''} – ${a.kind}, ${a.source}, `
    + `Ränge ${a.ranks.map((r) => `${r.rank}:${r.id}`).join(' ')}, Familien ${a.families.length ? a.families.join(' ') : '–'}, `
    + `Lehrtiere ${a.teach.length}`;
  const oldByRank = new Map(old.abilities.flatMap((a) => a.ranks.map((r) => [r.id, a])));
  const matched = new Set();
  const added = [], moved = [], newRanks = [], newFams = [];
  for (const a of abilities) {
    const was = a.ranks.map((r) => oldByRank.get(r.id)).find(Boolean);
    if (!was) { added.push(a); continue; }
    matched.add(was);
    if (was.source !== a.source) moved.push(`${describe(a)} (vorher ${was.source})`);
    const had = new Set(was.ranks.map((r) => r.id));
    for (const f of a.families) {
      if (was.families.includes(f)) continue;
      newFams.push(`${nameOfAbility(a)}: ${famName(f)} (${famProof.get(famKey(a, f)) ?? 'eigene Erhebung'})`);
    }
    for (const r of a.ranks) if (!had.has(r.id)) newRanks.push(`${nameOfAbility(a)} Rang ${r.rank} (${r.id})`);
  }
  const gone = old.abilities.filter((a) => !matched.has(a));
  const change = (label, before, after) => `${label} ${before} → ${after}${after !== before ? ` (${after > before ? '+' : ''}${after - before})` : ''}`;
  console.log('Gegenüber dem Stand in Git: ' + [
    change('Fähigkeiten', old.abilities.length, abilities.length), change('Ränge', countRanks(old), countRanks(data)),
    change('Lehrtier-Paare', countPairs(old), countPairs(data)), change('Tiere', Object.keys(old.beasts).length, Object.keys(beasts).length),
    change('Fundorte', countPoints(old), countPoints(data)),
  ].join(', '));
  if (newRanks.length) console.log(`Neue Ränge (${newRanks.length}):\n  ` + newRanks.join('\n  '));
  // Neue Familien vorhandener Fähigkeiten (#328). Kein Abbruch; committet wird erst nach Rückfrage beim Maintainer.
  if (newFams.length) console.log(`Neue Familien gegenüber Git, mit dem Maintainer besprechen (${newFams.length}):\n  ` + newFams.join('\n  '));
  // Geänderte Werte vorhandener Ränge (#213): TP und Pet-Stufe gegenüber HEAD, auch ein weggefallener Wert. Ersetzt den
  // Vergleich von Hand nach jedem Import (1.3.0: Beißen R2 4 → 5 TP, #210). Ein Wert, der neu dazukommt, wird nur
  // gezählt. Kein Abbruch: Echte neue Daten sollen durchgehen.
  const oldRank = new Map(old.abilities.flatMap((a) => a.ranks.map((r) => [r.id, r])));
  const valueChanges = [];
  let valuesAdded = 0;
  for (const a of abilities) {
    for (const r of a.ranks) {
      const o = oldRank.get(r.id);
      if (!o) continue;
      for (const [key, label] of [['tp', 'TP'], ['level', 'Pet-Stufe']]) {
        const before = o[key] ?? null, after = r[key] ?? null;
        if (before === after) continue;
        if (before === null) { valuesAdded++; continue; }
        valueChanges.push(`${nameOfAbility(a)} R${r.rank} (${r.id}): ${label} ${before} → ${after ?? '–'}`);
      }
    }
  }
  if (valueChanges.length) console.log(`Geänderte Werte vorhandener Ränge (${valueChanges.length}):\n  ` + valueChanges.join('\n  '));
  if (valuesAdded) console.log(`Neu belegte Werte vorhandener Ränge (TP oder Pet-Stufe): ${valuesAdded}`);
  const stop = [
    ...added.map((a) => `neu: ${describe(a)}`),
    ...gone.map((a) => `weggefallen: ${describe(a)}`),
    ...moved.map((s) => `Herkunft gewechselt: ${s}`),
  ];
  if (stop.length) {
    const confirmed = process.argv.includes('--neue-faehigkeiten');
    const text = `${stop.length} ${stop.length === 1 ? 'Änderung' : 'Änderungen'} an den Fähigkeiten:\n  ` + stop.join('\n  ');
    if (!confirmed) {
      console.error(`Abbruch – ${text}\nErst prüfen (etwa Jägerzauber, falsche Tierausbilder-Angaben), dann mit --neue-faehigkeiten bestätigen.`);
      process.exit(1);
    }
    console.log(`Bestätigt (--neue-faehigkeiten) – ${text}`);
  }

  // Grenzfälle (#285, oben): Abbruch nur bei Zonen, die gegenüber HEAD neu sind
  const newBorder = borderCases.filter((c) => !(old.coords[c.npc] && old.coords[c.npc][c.z]));
  if (newBorder.length) {
    const text = `${newBorder.length} neue ${newBorder.length === 1 ? 'Zone' : 'Zonen'} mit wenigen Fundorten neben `
      + `einer Zone mit vielen (Grenzfall?):\n  ` + newBorder.map((c) => c.text).join('\n  ');
    if (!process.argv.includes('--neue-zonen')) {
      console.error(`Abbruch – ${text}\nAuf der Karte prüfen: falsch → Eintrag mit Grund grenze in nicht-zaehmbar.json, `
        + `richtig → mit --neue-zonen bestätigen.`);
      process.exit(1);
    }
    console.log(`Bestätigt (--neue-zonen) – ${text}`);
  }
}

// Unter der Schwelle (#323): Abbruch, bis der Maintainer über jedes Tier entschieden hat. Bewusst ohne Schalter, damit
// jede Entscheidung mit Datum in den Daten steht und die Action denselben Stand baut.
if (belowOpen.length) {
  console.error(`Abbruch – ${belowOpen.length} ${belowOpen.length === 1 ? 'Tier' : 'Tiere'} mit Nachweis unter ${FOREIGN_SURE} Meldern ohne Entscheidung:\n  `
    + belowOpen.map((x) => `${belowText(x)}; ${old ? (old.beasts[x.id] ? 'schon in den Stammdaten' : 'neu') : 'Stand unbekannt'}`).join('\n  ')
    + '\nMit dem Maintainer entscheiden und in tools/eigene/unter-schwelle.json eintragen: '
    + '"<NPC-ID>": { "name", "aufnehmen": true oder false, "quelle", "datum" }');
  process.exit(1);
}

fs.writeFileSync(OUT, JSON.stringify(data, null, 1) + '\n');

const pairs = countPairs(data);
const points = countPoints(data);
console.log(`Fertig: ${abilities.length} Fähigkeiten, ${spellRank.size} Ränge, ${pairs} Lehrtier-Paare, `
  + `${Object.keys(beasts).length} Tiere, ${Object.keys(families).length} Familien, ${points} Fundorte → ${path.relative(path.dirname(HERE), OUT)}`);
if (tooFew) console.log(`${tooFew} Lehrtier-Paare von weniger als ${FOREIGN_UNSURE} fremden Meldern nicht übernommen (warten auf weitere Melder).`);
if (unknownSpells) console.log(`${unknownSpells} beobachtete Zauber-IDs gehören zu keiner erhobenen Fähigkeit (erst die Fähigkeiten erheben).`);
if (warnings.length) console.log(`Hinweise (${warnings.length}):\n  ` + warnings.join('\n  '));
if (borderCases.length || borderBlocks.length) {
  console.log(`Grenzfälle zur Durchsicht vor dem Import (${borderCases.length} verdächtig, ${borderBlocks.length} gesperrt; `
    + `Zonen als uiMapID, dahinter die Zahl der Fundorte):\n  ` + [...borderCases.map((c) => c.text), ...borderBlocks].join('\n  '));
}
const review = (title, list) => { if (list.length) console.log(`${title} (${list.length}):\n  ` + list.join('\n  ')); };
review(`Wartende Familien – von weniger als ${FOREIGN_SURE} Meldern gezeigt oder nur über einen Absender`,
  waitingFams.sort((x, y) => y.reps - x.reps).map((x) => `${label(x.a)}: ${famName(x.fam)} (${x.reps} Melder)`));
{
  const all = [...deviations.values()];
  const shown = all.filter((e) => e.own || e.reps.size >= FOREIGN_SURE).sort((x, y) => y.reps.size - x.reps.size);
  review('Abweichende Lesungen zur Durchsicht – andere TP oder Pet-Stufe als in den Daten', shown.map((e) =>
    `${label(e.a)} R${e.r.rank} (${e.r.id}): ${e.kind} ${e.value} statt ${e.expected}, `
    + `${[...e.fams].map(([fam, x]) => `${famName(fam)} (${[x.own && 'eigene Lesung', x.reps.size && `${x.reps.size} Melder`].filter(Boolean).join(', ')})`).sort().join(', ')}; `
    + (e.first === e.last ? e.first : `${e.first} bis ${e.last}`)));
  if (all.length > shown.length) console.log(`${all.length - shown.length} weitere abweichende Angaben von weniger als ${FOREIGN_SURE} Meldern.`);
}
review(`Verdächtige zur Durchsicht – ab ${SUSPECT_SEEN} Spielern gesehen, nie gezähmt`, suspects.map((x) => x.text));
review('Vielleicht geändert – nach Wildtierkunde nicht zähmbar', changed);
review('Gesperrt, aber zähmbar', unblock);
review(`Unter der Schwelle zur Durchsicht – Nachweis von weniger als ${FOREIGN_SURE} Meldern oder Nein ohne Zähmung, Entscheidung in unter-schwelle.json`,
  below.map(belowText));
review('Entscheidung in unter-schwelle.json erledigt (belegt oder ohne jeden Nachweis), Eintrag löschen',
  belowDone.map((id) => `${belowIn[id].name || beastName(id)} (${id})`));
