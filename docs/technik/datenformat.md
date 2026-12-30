# Datenformat

Die Daten entstehen in drei Stufen:

```
tools/eigene/*.json  ──>  tools/build-data.mjs  ──>  tools/data.json  ──>  tools/build-addon.mjs  ──>  Data/Data.lua
```

`tools/eigene/` ist die einzige Datenquelle und wird gepflegt; `tools/data.json` und `Data/Data.lua` sind generiert und werden nicht von Hand bearbeitet. Woher die Angaben stammen, steht in [quellen.md](quellen.md).

## `tools/eigene/`

| Datei | Inhalt | woher |
| --- | --- | --- |
| `erhebung.json` | `raenge` (je Zauber-ID: Name je Sprache, Rang, Icon, `petStufe`, `jaegerStufe`, `preis` in Kupfer (der höchste gesehene, #209; nur Rohdaten, nicht im Addon), `wildtierausbildung`, `tierausbilder`, `datum`), `listen` (je Familien-ID eine Liste von Lesungen der Wildtierausbildung, nach Zeit sortiert, #210: `zeit`, `datum`, `zeilen` = Zauber-ID → „Status/angezeigte TP“; jede Lesung unverändert, nicht doppelt; `zusammengefuehrt: true` bei der ersten Lesung, wenn sie aus der Zeit von #139 bis #210 stammt und aus mehreren Lesungen zusammengeführt ist), `familien` (Name je Sprache), `zauberbuch` (je Zauber-ID: Name, Rang, passiv, Familien der Pets) | Import aus `ForeverHunterPetsDB.survey` |
| `sichtungen.json` | `[{ npc, stufe, einstufung, familie, sprache, name, zeit, melder, tempo? }]`, je Tier, Stufe, Sprache und Melder einer | Import aus `ForeverHunterPetsDB.sights` |
| `beobachtungen.json` | `[{ npc, stufe, zauber: [IDs], tempo, zeit, melder }]`, eine je Zähmung | Import aus `ForeverHunterPetsDB.obs` |
| `zellen.json` | `{ npc: { uiMapID: "xyxy…" } }`, eigene Fundort-Zellen, zwei Zeichen je Zelle (Spalte, Zeile im Raster 50 × 50, Alphabet `0–9 A–Z a–n`) | Import aus `ForeverHunterPetsDB.loc` |
| `zellen-fremd.json` | `{ npc: { uiMapID: { melder: "xyxy…" } } }`, Fundort-Zellen anderer Spieler je Melder, Format wie `zellen.json`; ausgeliefert wird eine Zelle ab 3 Meldern oder mit einem eigenen Kürzel (`FOREIGN_SURE` in `tools/build-data.mjs`) | Import aus `ForeverHunterPetsDB.locIn` (Einträge ohne Melder entfallen) |
| `erhebung-fremd.json` | `[{ familie, zeit, datum, melder, zeilen: { Zauber-ID: "Status/angezeigte TP" }, stufen: { Zauber-ID: Pet-Stufe } }]`, je Eintrag ein Stück einer bestätigten Lesung der Wildtierausbildung eines anderen Spielers: alle Ränge einer Fähigkeit aus einer Lesung (#111). Melder gesalzen, eigene Stücke nicht darin, dasselbe Stück nicht doppelt. Ein Wert (TP, Pet-Stufe) gilt ab 3 Meldern über zwei Absender, nur wo Stammdaten und Erhebung keinen haben (`tools/build-data.mjs`); bei den TP gilt der höchste solche Preis. Belegt auch Familien, zusammen mit den Zähmungen (#328) | Import aus `ForeverHunterPetsDB.readings` |
| `fremde-raenge.json` | `{ Zauber-ID: { name: { Sprache: Name }, rang, quelle, datum } }`, Name und Rang, die der eigene Client zu einem unbekannten Zauber aus fremden Zähmungen nannte (#103). Der Beleg sind die Zähmungen in `beobachtungen.json`: Ein Rang wird daraus ab 3 fremden Meldern über zwei Absender oder mit einem eigenen Melder – zu einer Fähigkeit gleichen Namens, die man von Tieren lernt, sonst als neue Fähigkeit (dann bricht der Generator ab, bis sie mit `--neue-faehigkeiten` bestätigt ist, #37). Ohne Pet-Stufe und TP, bis die Erhebung sie liefert; die Erhebung geht vor | Import aus `ForeverHunterPetsDB.spellNames` |
| `eigene-melder.json` | Kürzel der eigenen Charaktere (keine Konto-Hashes mehr, #62; die eigenen Kontoordner stehen privat in `.ignore/eigene-konten.json`) | Import aus `ForeverHunterPetsDB.myReps` |
| `instanzen.json` | `{ Instanz-ID: { typ: "party" \| "raid", quelle, datum } }`, Typ der Instanzen, die als eigene Zonen (1000000 + Instanz-ID) Fundorte haben (#231); der Name kommt vom Client und steht nicht darin. Freiwillig: Fehlt ein Eintrag, warnt `build-data.mjs` nur, die Zone kommt ohne Typ (ohne Aufschlag beim Aufwand) | Import aus `ForeverHunterPetsDB.instances`; vorhandene Einträge bleiben; die Datei entsteht erst mit der ersten Instanz |
| `namen.json` | `{ NPC-ID: { name: { Sprache: Name }, familie?, quelle, datum } }`, Namen, die der eigene Client zur NPC-ID eines selbst gezähmten Tiers nannte (#231, `C_TooltipInfo.GetHyperlink`), und die Familie des eigenen Pets nach dem Zähmen; `build-data.mjs` füllt damit nur Namen und Familien, die Stammdaten und Sichtungen offen lassen | Import aus `ForeverHunterPetsDB.names` und `ForeverHunterPetsDB.tameFams`; vorhandene Namen bleiben, neue Sprachen kommen dazu; die Datei entsteht erst mit dem ersten Namen |
| `melder-wege.json` | `{ melder: [absender, …] }`, über welche Absender ein fremdes Kürzel ankam, nur Kürzel (#15); über alle importierten Dateien vereinigt. Fremde Melder zählen nur, wenn sie zusammen über mindestens zwei Absender kamen; ein Melder ohne Eintrag trägt nichts bei. Fehlt die Datei, zählt kein fremder Melder (#60) | Import aus `ForeverHunterPetsDB.via` (je Melder `"abs1abs2…"`, höchstens 4 Absender, höchstens 5000 Melder); die Datei entsteht erst, wenn es etwas zu vermerken gibt |
| `aussehen.json` | `{ NPC-ID: { disp: [Skin-Nummern], quelle, datum } }`, die Skin-Nummern (`displayID`) eines Tiers aus `/fhp skins` (#289) oder aus dem Lesen im Reiter „Trophäen“ (#294, auch Tiere außerhalb der Stammdaten); neue Nummern kommen dazu, vorhandene bleiben. Freiwillig: Ein Tier ohne Eintrag steht in der Trophäenwand unter „Trophäe unbekannt“ | Import aus `ForeverHunterPetsDB.skins`; die Datei entsteht erst mit dem ersten Skin |
| `aussehen-gleich.json` | `{ Skin-Nummer: { wie: Haupt-Nummer, quelle, datum } }`, Skin-Nummern mit gleichem Aussehen (#185): Mehrere Nummern zeigen oft dasselbe Modell mit derselben Textur und unterscheiden sich nur in Größe oder Geräuschen; die API nennt die Textur nicht. Befund des Maintainers in der Trophäenwand (`/fhp skins edit`), der Standard für alle Spieler. `build-data.mjs` löst Ketten auf und lässt Schleifen und Nummern ohne Tier weg | Import aus `ForeverHunterPetsDB.skinSame`: Die eigene Gruppierung des Maintainers ersetzt die Datei ganz, unveränderte Einträge behalten ihr Datum; ohne eigene Gruppierung bleibt die Datei |
| `kamera.json` | `{ familien: { Familien-ID: { abstand, quelle, datum } }, skins: { Skin-Nummer: { abstand, quelle, datum } } }`, Kameraabstand des ruhenden Modells auf der Trophäenwand (#298, `SetCamDistanceScale`; kleiner = näher). Augenmaß des Maintainers im Editiermodus (`/fhp skins edit`), der Standard für alle Spieler. Der Wert einer Skin-Nummer gilt für die Kachel, deren Haupt-Nummer sie ist, und geht vor dem der Familie; ohne beides 1,6. `build-data.mjs` lässt Einträge ohne Beleg, außerhalb von 0,3 bis 3,0, zu unbekannten Familien und zu Nummern ohne Tier weg | Import aus `ForeverHunterPetsDB.camFam` und `camSkin`: Die eigenen Werte ergänzen die Datei Eintrag für Eintrag (anders als die Gruppierung), unveränderte Einträge behalten ihr Datum |
| `zaehmbar.json` | `[{ npc, zaehmbar: true\|false, zeit, melder }]`, was Wildtierkunde über die Zähmbarkeit zeigt (#306), je Tier und Melder die neueste Angabe, auch zu gesperrten Tieren. „Zähmbar“ gilt mit einer eigenen Angabe sofort, sonst ab 3 Meldern über zwei Absender. Als Nachweis im Sinn von #305 zählt es nicht | Import aus `ForeverHunterPetsDB.tameable`; die Datei entsteht erst mit der ersten Angabe |
| `korrekturen.json` | `[{ npc, name, ability, rank, zauber?, befund: bestätigt\|widerlegt, quelle, datum }]`; `zauber` ist die ID des Rangs und geht vor dem Namen | von Hand |
| `fundorte.json` | `[{ npc, name, map, punkte: [[x, y], …] in Prozent, quelle, datum }]` | von Hand |
| `nicht-zaehmbar.json` | `[{ npc, name?, karten?: [uiMapID], stufen?: { min, max }, grund, quelle, datum }]`, Sperrliste (#90): Tiere, die sich nicht zähmen lassen, etwa Begleiter von NPCs. Ein Eintrag gilt, wenn alle Felder, die er hat, zutreffen; ohne `karten` überall, ohne `stufen` auf jeder Stufe. `grund`: `besitzer` (Tooltip nennt einen Besitzer), `zähmen-scheitert` (Meldung beim Zähmen), `befund` (von Hand) oder `grenze` (lebt auf dieser Karte nicht, die Fundorte kamen über eine Zonengrenze; nur mit `karten`, #285) | von Hand und Import aus `ForeverHunterPetsDB.owned` (je Tier und Karte ein Beleg, Grund `besitzer`) |
| `familien-bestaetigt.json` | `[{ faehigkeit, rang, familie, quelle, datum }]`, Familien, die der Maintainer zu einer Fähigkeit bestätigt hat, obwohl Zähmungen und fremde Lesungen dafür noch nicht reichen (#327). `rang` ist die Zauber-ID eines Rangs, `faehigkeit` nur zum Lesen, `familie` die Familien-ID | von Hand, nach Bestätigung des Maintainers |
| `kosten-je-familie.json` | `[{ faehigkeit, rang, familie, tp, quelle, datum }]`, Ausnahmen vom Normalpreis eines Rangs (#333), etwa Spurt R1 beim Krebs für 0 TP. `rang` ist die Zauber-ID, `familie` die Familien-ID, `tp` liegt immer unter dem Normalpreis, `datum` ist der Tag, an dem der Preis zuletzt gesehen wurde: Nur neuere Lesungen widerlegen ihn. Ein Eintrag belegt zugleich die Familie | von Hand, nach Bestätigung des Maintainers |
| `unter-schwelle.json` | `{ NPC-ID: { name, aufnehmen: true\|false, quelle, datum } }`, Entscheidung des Maintainers zu Tieren, deren Nachweis noch keine 3 Melder hat (#323). `true`: kommt in die Stammdaten bzw. bleibt darin; `false`: bleibt draußen, mit seinen Lehrtier-Paaren, ist aber nicht gesperrt. `true` ist ab 3 Meldern erledigt, `false` erst, wenn das Tier dazu gezähmt wurde oder nach Wildtierkunde zähmbar ist (#327); `build-data.mjs` meldet erledigte Einträge | von Hand, nach Entscheidung des Maintainers |
| `faehigkeiten.json` | `[{ en?, de?, icon?, kind, source, speed?, families, ranks: [{ id, rank, level?, tp? }], beleg }]` für Angaben, die keine Erhebung liefert (etwa das Angriffstempo); geht vor der Erhebung | von Hand |
| `tiere.json` | `{ ID: { de?, en?, …, beleg } }`; gehen vor Sichtung und Erhebung | von Hand |
| `familien.json` | `{ ID: { de?, en?, …, beleg } }` von Hand; dazu `ernaehrung` (Liste fester Nahrungsarten wie `Meat`, `Fish`) und `spezialisierung` (`{ Sprache: Text }`) mit `quelle` und `datum` aus der Wildtierkunde (#292); gehen vor Sichtung und Erhebung | von Hand und Import aus `ForeverHunterPetsDB.famInfo` (unbekannte Nahrungsarten meldet der Import) |

**Fremde Einträge sind entschärft (#48):** In `sichtungen.json`, `beobachtungen.json`, `zellen-fremd.json`, `zaehmbar.json` und `melder-wege.json` ist jedes Kürzel, das nicht in `eigene-melder.json` steht, nicht das Kürzel aus dem Spiel, sondern dessen HMAC-SHA256 mit dem geheimen Salz aus `.ignore/melder-salz.txt` (die ersten 8 Hex-Zeichen, Format wie bisher). In `melder-wege.json` gilt das für Melder und Absender gleich. `zeit` ist bei fremden Sichtungen, Zähmungen und Angaben aus Wildtierkunde der Beginn des Tages (UTC). Fremde Zähmungen gelten beim Import nur als dieselbe, wenn der ganze Eintrag gleich ist; eigene wie bisher bei gleichem Tier und gleicher Sekunde.

**Keine Dämonen (#80):** Sichtungen mit einer Dämonen-Familie (15, 16, 17, 19, 23, wie `ns.DEMON_FAMILY` in `Core/Sightings.lua`) übernimmt der Import nicht und entfernt sie aus dem Bestand, dazu die Zellen dieser Tiere in `zellen.json` und `zellen-fremd.json` und die Familien in `erhebung.json`.

**Nur gesichtet reicht nicht (#305):** Ein Tier, das nur aus Sichtungen bekannt ist, kommt erst in `beasts`, wenn es dazu irgendeine Zähmung (`beobachtungen.json`) oder Fundort-Zelle (`zellen.json`, `zellen-fremd.json`) gibt. `build-data.mjs` nennt die weggelassenen Tiere bei jedem Lauf. Gesperrt wird nichts: Die Sichtungen bleiben im Bestand.

**Nachweis unter der Schwelle (#323):** Ein eigener Nachweis gilt sofort, ein fremder ab 3 Meldern über zwei Absender, gezählt je Karte bzw. über die Zähmungen, beides nicht zusammen. Liegt er darunter, entscheidet der Maintainer in `unter-schwelle.json`; ohne Entscheidung bricht `build-data.mjs` ab. Von Hand gepflegte Tiere (`tiere.json`) sind ausgenommen.

**Keine gesperrten Tiere (#90):** Was unter `nicht-zaehmbar.json` fällt, übernimmt der Import nicht und entfernt es aus dem Bestand: Zellen in `zellen.json` und `zellen-fremd.json` je gesperrter Karte, Sichtungen (sie kennen keine Karte) nur bei Einträgen ohne `karten`. `build-data.mjs` lässt dieselben Fundorte, Zellen und Sichtungen weg; ein gesperrtes Tier, dem danach kein Fundort und kein Lehrtier-Paar bleibt, fällt ganz aus `beasts` (von Hand Gepflegtes in `tiere.json` bleibt).

Ein Melder ist ein Kürzel aus acht Hexziffern, der djb2-Hash des vollen Charakternamens; Namen werden nirgends gespeichert.

## `tools/data.json`

```js
{ generatedAt, families, beasts, coords, abilities, nichtZaehmbar, instances, sameSkin }
```

`build-data.mjs` vergleicht jeden neuen Stand mit dem in Git und bricht bei neuen, weggefallenen oder umgezogenen Fähigkeiten ab, bis man sie mit `--neue-faehigkeiten` bestätigt (#37, [entwicklung.md](entwicklung.md#daten-bauen)). Ebenso bei einer neuen Zone mit wenigen Fundorten neben einer Zone mit vielen, bis sie mit `--neue-zonen` bestätigt oder gesperrt ist (#285).

| Feld | Inhalt |
| --- | --- |
| `families` | `{ ID: { de, en, icon, diet?, specDe?, specEn? } }`; `diet` die Nahrungsarten aus `familien.json` (#292) |
| `beasts` | `{ NPC-ID: { de, en, fam, min, max, cls, open?, disp? } }`; `open` ist `true`, solange das Tier weder gezähmt noch nach Wildtierkunde als zähmbar belegt ist (#306, geht im Addon beim Teilen vor); `disp` die Skin-Nummern aus `aussehen.json`, sortiert (#289); `cls` ist die Einstufung: 0 normal, 1 Elite, 2 Rar-Elite, 3 Boss, 4 Rar |
| `coords` | `{ NPC-ID: { uiMapID: [x, y, x, y, …] } }` in Promille der Karte |
| `instances` | `{ Instanz-ID: { typ } }` aus `instanzen.json` (#231) |
| `sameSkin` | `{ Skin-Nummer: Haupt-Nummer }` aus `aussehen-gleich.json`, Ketten aufgelöst (#185); auch für Nummern, deren Tier nicht in `beasts` steht, damit eine Gruppe nicht zerfällt (#305) |
| `camFam`, `camSkin` | `{ Familien-ID: Abstand }` und `{ Skin-Nummer: Abstand }` aus `kamera.json` (#298) |
| `nichtZaehmbar[]` | `{ npc, karten, stufen }` aus `nicht-zaehmbar.json`, ohne Name und Beleg; `null`, wo ein Feld fehlt |
| `abilities[]` | `{ en, de, icon, kind, source, speed, families, ranks: [{ id, rank, level, tp, tpFam? }], teach: [{ id, rank, conf }] }`; `tpFam` nur bei Kosten je Familie (#333): `{ Familien-ID: [TP, seit] }`, `seit` = Ende des Tages aus `datum` als Unix-Zeit; `tp` ist leer (`null`), solange kein Preis belegt ist – eine 0 nur aus einer einzigen Familie reicht nicht (#4) |

- `kind`: `general` (alle Familien), `family` (die in `families`), `trait` (Angriffstempo, `speed` in Sekunden): ein passiver Zauber ohne Rang aus dem Zauberbuch einer Zähmung; `speed` ist der häufigste gemessene Wert der Zähmungen mit ihm, ein Eintrag von Hand in `faehigkeiten.json` mit derselben Zauber-ID geht vor (Tempo aus der Zauberbeschreibung). Lehrtiere nur aus dem Zauberbuch, nie aus einem gemessenen Tempo (#189). Negative Ersatz-IDs für ein Tempo ohne gesehenen Zauber gab es bis #189.
- `source`: `tame` (von einem Tier abschauen), `trainer` (Tierausbilder), `unknown`.
- `icon`: Datei-ID aus dem Spiel (Zahl) oder ein Dateiname unter `Interface\Icons\`; das Addon fragt ohnehin zuerst den Client.
- `teach.conf`: Belegung, 1 belegt, 2 unsicher, 3 unbelegt (geschätzt). Widerlegte Paare stehen nicht drin. Siehe [quellen.md](quellen.md#belegung-der-lehrtiere).

## `Data/Data.lua`

Dieselben Daten als Lua-Tabelle `ns.Data`, kompakt:

- `zones = { [uiMapID] = { map = uiMapID } }`: jede Karte, auf der ein Fundort liegt. Den Namen nennt der Client. Instanzen (#231) stehen als `[1000000 + Instanz-ID] = { map = …, inst = 2 }` darin, `inst` 2 Dungeon, 3 Schlachtzug, nur mit Eintrag in `instanzen.json`.
- `beasts[npc]` trägt zusätzlich `zones = { uiMapID, … }`; Felder ohne Wert fehlen. `disp` ist eine Zahl bei einem Skin, sonst eine Liste (`ns.BeastSkins` liefert immer eine Liste, ergänzt um `ForeverHunterPetsDB.skins`).
- `sameSkin = { [Skin-Nummer] = Haupt-Nummer }`: gleiches Aussehen (#185). `ns.SkinMain` nimmt die eigene Gruppierung `ForeverHunterPetsDB.skinSame`, wenn es sie gibt, sonst diese Tabelle, nie beide gemischt.
- `camFam = { [Familien-ID] = Abstand }`, `camSkin = { [Skin-Nummer] = Abstand }`: Kameraabstand der Kacheln (#298). `ns.SkinCamDist(fam, main)` nimmt in dieser Reihenfolge den eigenen Wert der Kachel (`ForeverHunterPetsDB.camSkin`), `camSkin`, den eigenen Wert der Familie (`ForeverHunterPetsDB.camFam`), `camFam`, sonst 1,6. Die eigenen Werte ergänzen die Tabellen, sie ersetzen sie nicht.
- `coords[npc][uiMapID]` ist eine Zeichenkette mit sechs Ziffern je Punkt (x und y in Promille); das Addon packt sie erst aus, wenn eine Karte aufgeht.
- `teach = { { NPC-ID, Rang }, { NPC-ID, Rang, 2 } }`: das dritte Feld nur bei unsicher (2) oder unbelegt (3).
- `notTameable[npc]`: `true` (überall gesperrt) oder eine Liste von Bedingungen `{ maps = { [uiMapID] = true }, min, max }`, etwa `[3939] = { { maps = { [1413] = true } } }` (#90, `ns.Blocked` in `Core/Sightings.lua`).
