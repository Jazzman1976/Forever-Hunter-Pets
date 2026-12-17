# Entwicklung

Einrichten, prüfen, Ablauf. Für alle, die am Addon oder an den Skripten mitarbeiten.

## Was man braucht

- **Node 18 oder neuer** – nur für die Skripte in `tools/`. Sie haben keine Abhängigkeiten. Nur die Prüfung ohne Spiel in `tools/test/` braucht zwei npm-Pakete (siehe dort).
- **Einen WoW-Forever-Client**, um das Addon zu testen.

Lua muss nicht installiert sein (siehe „Prüfen ohne Spiel“).

## Aufbau des Repos

Die Wurzel des Repos ist der Addon-Ordner.

| Ordner | Inhalt |
| --- | --- |
| Wurzel: `Core/`, `UI/`, `Locales/`, `Data/`, `Forever-Hunter-Pets.toc` | das Addon |
| `tools/` | Skripte: Beobachtungen importieren, Daten und `Data.lua` bauen |
| `tools/eigene/` | die selbst erhobenen Daten, jede Angabe mit Beleg |
| `tools/test/` | Prüfung ohne Spiel: nachgebildete WoW-API, Szenarien, ein Befehl |
| `docs/guide/` | Anleitung für Spieler (englisch) |
| `docs/konzept/` | Konzept, Entscheidungen, Arbeitsweise |
| `docs/technik/` | technische Dokumentation: Addon, Datenformat, Quellen, API-Befunde, Entwicklung |

Der Datenfluss:

```
tools/eigene/*.json  ──>  tools/build-data.mjs  ──>  tools/data.json  ──>  tools/build-addon.mjs  ──>  Data/Data.lua
```

`tools/data.json` und `Data.lua` sind generiert und werden nicht von Hand bearbeitet. `.pkgmeta` nimmt `tools/` und `docs/` aus dem CurseForge-Paket.

## Addon in den Client hängen

Der Ordner im Client muss wie die TOC heißen: `Forever-Hunter-Pets`. Wer nur spielt, klont das Repo direkt dorthin und aktualisiert mit `git pull`:

```
cd "<World of Warcraft>\_forever_\Interface\AddOns"
git clone <Repo-URL> Forever-Hunter-Pets
```

Zum Entwickeln das Repo verknüpfen – dann wirkt jede Änderung nach `/reload`. Unter Windows als Junction (braucht keine Administratorrechte):

```
mklink /J "<World of Warcraft>\_forever_\Interface\AddOns\Forever-Hunter-Pets" "<Repo>"
```

Die gespeicherten Daten des Addons liegen nach `/reload` oder Logout hier:

```
<World of Warcraft>\_forever_\WTF\Account\<Account>\SavedVariables\Forever-Hunter-Pets.lua
```

Bis 0.5.0 hieß der Ordner `ForeverHunterPets`. Wer von dort kommt, benennt die Dateien `ForeverHunterPets.lua` (im Konto und je Charakter) einmal in `Forever-Hunter-Pets.lua` um. Die Variablen darin heißen weiter `ForeverHunterPetsDB`.

`/fhp start` zeigt den Startdialog noch einmal, auch wenn der Charakter schon gewählt hat (seit #63 ein Befehl für Spieler, in Hilfe und Anleitung); Schließen ändert dann nichts, eine Wahl setzt den Modus. Ganz zurück auf „noch nicht gewählt“: `/run ForeverHunterPetsCharDB.modeChosen = nil`, danach `/fhp`.

**Entwicklerbefehle** (#63): Sie stehen weder in der Hilfe noch in der Anleitung, die nur die Befehle für Spieler nennen (`/fhp`, `gebiet`, `suchen`, `teilen`, `modus`, `start`, `tour`). Ihre Ausgaben bleiben deutsch.

| Befehl | Wirkung |
| --- | --- |
| `/fhp erhebung` · `survey` | Stand der Erhebung: Wildtierausbildung, Tierausbilder, Zauberbuch der Pets; Familien, die auf ein zweites gleiches Öffnen warten |
| `/fhp zonen` · `zones` | Gebiete, für die das Addon keine Karte hat |
| `/fhp teilen test` · `share test` | Selbsttest des Teilens, Protokoll nach `ForeverHunterPetsDB.probe` |
| `/fhp api` | API-Probe, Protokoll nach `ForeverHunterPetsDB.probe` |
| `/fhp karte` · `map` | Karten-Probe |
| `/fhp zaehmen` · `zähmen` · `tame` | Zähm-Probe |
| `/fhp besitzer` · `owner` | Besitzer-Probe |

`/fhp api` schreibt ein API-Protokoll dorthin (`ForeverHunterPetsDB.probe`). So kommt Spielausgabe in eine Datei, ohne dass jemand Chatzeilen abtippt. Das Protokoll (auch das des Selbsttests `/fhp teilen test`) trägt einen Zeitpunkt (`probeAt`) und wird beim Laden gelöscht, wenn es älter als ein Tag ist (#68); es enthält keine Spielernamen, nur Kürzel. Den Verlauf des Teilens über die letzten 30 Sitzungen (#160) liest man in derselben Datei unter `ForeverHunterPetsDB.shareLog`, Felder in [addon-technik.md](addon-technik.md) unter „Sichtbar“. Er zeigt nach einem Release, ob neue Wege ankommen: empfangene Rückgrüße (`backRecv`), geflüsterte Grüße (`whisperGreets`), Grüße im Kanal (`chanListed`, `chanGreeted`, `chanAnswered`) und welche Versionen die anderen haben (`versions`).

## Prüfen ohne Spiel

Der Aufbau liegt in `tools/test/` (seit #55). Einmal vorher im Ordner `tools/test` `npm install` aufrufen. Das holt zwei Pakete nach `tools/test/node_modules/` (nicht im Repo):

- **`luaparse`** (Lua 5.1) prüft die Syntax.
- **`fengari`** führt das Addon gegen eine nachgebildete WoW-API aus (`tools/test/mock.lua`).

Dann prüft ein Befehl alles:

```
node tools/test/run.mjs              # Syntax aller Lua-Dateien, dann alle Szenarien
node tools/test/run.mjs t114 t105    # nur Szenarien, deren Dateiname so beginnt (Syntax immer)
```

- **Syntax:** alle `.lua` in `Core/`, `UI/`, `Locales/` und `Data/`.
- **Szenarien:** jede Datei in `tools/test/szenarien/` läuft in einem frischen Lua. Geladen werden der Mock und die Dateien der TOC aus `Core/`, `Locales/` und `Data/`; `UI/` wird nur auf Syntax geprüft. Braucht ein Szenario eine UI-Datei, nennt es sie in einer Zeile `-- lädt: UI/Datei.lua` (#120); sie wird nach den anderen geladen. Der Mock merkt sich dafür bei Frames `shown` (Show/Hide), `value` (SetValue) und `text` (SetText); `Create…` liefert wieder einen Frame. Nachgebildet sind nur Methoden (großer Anfangsbuchstabe); eigene Felder des Addons an einem Frame sind wie im Spiel `nil` (#131). Ein Szenario kann einzelne Methoden an einem Frame selbst setzen, etwa ein `PlayerModel` mit dem Verhalten des Clients (`t131-modell.lua`). Geheime Werte stellt ein Szenario über `SECRETS[wert] = true` her.
- Ein Szenario schlägt fehl, wenn eine Prüfung `ok(bedingung, text)` nicht hält oder das Addon über `ns.SafeCall` einen Fehler meldet.
- Am Ende steht „x Szenarien, y Prüfungen, alles ok“. Der Rückgabewert ist sonst 1.

**Ein Szenario schreiben:** `Login(db)` setzt `ForeverHunterPetsDB` und löst `ADDON_LOADED` und `PLAYER_LOGIN` aus. `NS` ist die Namenstabelle des Addons (`ns`). Ereignisse kommen über `FireEvent(name, …)`, etwa `CHAT_MSG_ADDON` für eine geteilte Nachricht. Uhr und Zeit stellt das Szenario selbst: `CLOCK` für `GetTime()`, `NOW` für `time()`. Timer (`C_Timer.After`) laufen erst mit `RunTimers()`. Was das Addon in den Chat schreibt, steht in `PRINTED`. Fehlt dem Mock eine Funktion, kommt sie in `mock.lua`, so knapp wie möglich. Der Dateiname beginnt mit `t<Issue-Nr>`.

**Grenzen:**
- fengari rechnet mit 32-Bit-Ganzzahlen. Rechnungen über 2^31 (etwa das Melder-Kürzel mit `("%08x"):format(h)`) melden dort Fehler, die es im Client nicht gibt. Der Mock rechnet `%08x` deshalb über die beiden Hälften.
- `luaparse` übersieht ungültige Escapes wie `"Interface\Icons"`, die findet erst fengari.
- Aussehen und echte Client-Aufrufe zeigt nur der Test im Spiel.

**Automatisch auf GitHub** (#268): Die Action `.github/workflows/test.yml` („Prüfung“) läuft bei jedem Push auf `feature/**` und `release/**`, bei jedem PR nach `develop` und `main` und von Hand (Actions → Prüfung → *Run workflow*). Der Push-Auslöser ist Absicht: PRs entstehen erst nach dem Test im Spiel, ein Fehler soll vorher auffallen. Zwei Schritte:
1. **Syntax und Szenarien:** `npm ci` in `tools/test`, dann `node tools/test/run.mjs`.
2. **Daten passen zum Stand:** `build-data.mjs` und `build-addon.mjs` neu, danach darf sich an `tools/data.json` und `Data/Data.lua` nichts ändern außer `generatedAt` (`git diff -I generatedAt`). Rot heißt: Neubau vergessen oder eine der Dateien von Hand geändert. Bricht schon `build-data.mjs` ab, fehlt ein Beleg oder die Fähigkeiten haben sich gegenüber dem Stand des Commits geändert, ohne dass `tools/data.json` neu gebaut wurde.

Der zweite Schritt läuft auch, wenn der erste rot ist. Die Action hat nur lesende Rechte und keine Secrets; `actions/checkout` ist wie in `release.yml` auf den Commit-SHA gepinnt und wird mit ihr zusammen erneuert. Ein roter Lauf wird am PR nur angezeigt, er sperrt den Merge nicht; ob er das soll, ist vertagt (17.12.2026).

## Daten bauen

```
node tools/import-observations.mjs <WoW-Ordner>   # Erhebung, Sichtungen, Zähmungen, Fundort-Zellen und eigene Kürzel nach tools/eigene/
node tools/build-data.mjs      # tools/data.json; bricht ab, wenn einer Angabe der Beleg fehlt oder sich Fähigkeiten ändern
node tools/build-addon.mjs     # erzeugt Data/Data.lua
```

**Salz für fremde Kürzel (#48):** Der Import rechnet fremde Kürzel mit dem Salz aus `.ignore/melder-salz.txt` neu und rundet die Zeit fremder Einträge auf den Tag (Format in [datenformat.md](datenformat.md)). **Die Datei sichern:** Mit einem neuen Salz bekommen dieselben Melder neue Kürzel und zählen doppelt, Daten könnten zu früh als belegt gelten. Fehlt die Datei (frischer Klon, Worktree, anderer Rechner), bricht der Import ab, bevor er etwas schreibt (#108): erst die Datei aus der Sicherung zurücklegen. Bis 0.12.0-beta legte er still ein neues Salz an. Nur wenn das Salz wirklich verloren ist, legt `--neues-salz` (vor dem Pfad) ein neues an; die bekannten fremden Melder zählen danach doppelt. Wer sonst importiert, braucht dieselbe Datei (privat weitergeben, nie ins Repo).

**Vergleich mit dem Stand in Git (#37):** `build-data.mjs` vergleicht das Ergebnis mit `tools/data.json` in `HEAD` (nicht mit der Datei auf der Platte, sonst meldete ein zweiter Lauf nichts mehr) und gibt eine Übersicht alt → neu aus: Fähigkeiten, Ränge, Lehrtier-Paare, Tiere, Fundorte, dazu neue Ränge bekannter Fähigkeiten. Kommt eine Fähigkeit dazu, fällt eine weg oder wechselt eine die Herkunft (von Tieren ↔ beim Tierausbilder), bricht es ab, ohne `tools/data.json` zu schreiben, und listet sie mit Rängen, Familien und Zahl der Lehrtiere auf. Erst prüfen – so sahen die Jägerzauber aus #34 aus: von Tieren, mit Familien, aber ohne ein einziges Lehrtier –, dann mit `node tools/build-data.mjs --neue-faehigkeiten` bestätigen. Fähigkeiten gelten als dieselben, wenn sie einen Rang (Zauber-ID) teilen.

**Geänderte Werte (#213):** Für jeden Rang, den es in `HEAD` und jetzt gibt, vergleicht `build-data.mjs` außerdem TP und Pet-Stufe. Jede Änderung eines vorhandenen Werts steht einzeln im Block „Geänderte Werte vorhandener Ränge“, etwa `Beißen R2 (17255): TP 4 → 5`, auch ein Wert, der wegfällt (`… → –`). Werte, die neu dazukommen, werden nur gezählt („Neu belegte Werte vorhandener Ränge“). Abgebrochen wird nicht, denn echte neue Daten sollen durchgehen. So wäre der Fehler aus 1.3.0 (#210) sofort aufgefallen. Dazu gilt eine feste Regel: Kostet ein höherer Rang weniger TP als ein niedrigerer derselben Fähigkeit oder kommt er bei einer niedrigeren Pet-Stufe, gibt es einen Hinweis. Ein festes Muster über die Fähigkeiten hinweg gibt es nach den eigenen Daten nicht: Beißen und Klaue steigen gleichmäßig um 3 TP, Große Ausdauer (5/10/15/25) und Natürliche Rüstung (1/5/10/15) nicht. Regeln über Schritte würden deshalb dauerhaft warnen. Goldpreise gehören nicht dazu, sie kommen nicht ins Addon. Der Vergleich von Hand nach jedem Import entfällt damit; beim Release liest man die Übersicht des Imports und diesen Block im Release-Branch.

**Import bei jedem Release (Regel des Nutzers, 22.10.2026, #100):** Die Stammdaten wachsen nur durch einen Import. Er kommt bei jedem Release direkt in den Release-Branch, ohne eigenes Issue und ohne eigenen PR – der Release-PR nach `main` deckt ihn ab: im Spiel `/reload` oder Logout, Import, `build-data.mjs` (Übersicht alt → neu und neue Fähigkeiten im Release-Issue auflisten, neue Fähigkeiten vom Maintainer bestätigen lassen), `build-addon.mjs`, eigener Commit. Aufgenommen wird alles, was wir als gültig und sicher erkannt haben; Zweifelhaftes wird im Issue genannt und vorher geklärt. Bis 0.11.0-beta lief der Import als eigenes Issue vor dem Release-Branch (#39). **Stammdaten auch im Feature-Branch** (Regel des Nutzers, 21.11.2026, #225): Braucht ein Issue Stammdaten, etwa einen Eintrag in der Sperrliste, werden sie in seinem Feature-Branch in `tools/eigene/` geändert und mit `build-data.mjs` und `build-addon.mjs` gebaut. Am Diff von `data.json` und `Data.lua` wird geprüft, dass sich nur das Gewollte ändert. Der große Import bleibt kurz vor dem Release, weil dann am meisten gesammelt ist.

**Angriffstempo einzeln bestätigen (Regel des Nutzers, 13.11.2026, #189):** Jedes Angriffstempo, das neu oder geändert in die Stammdaten käme (Schnellerer/Langsamerer Angriff), wird nach `build-data.mjs` gegen Git aufgelistet, mit Tier, NPC-ID und Tempo. Der Maintainer recherchiert und bestätigt jedes einzeln; nur Bestätigtes kommt hinein. Grund: Buffs verfälschen das gemessene Tempo des Pets (`UnitAttackSpeed("pet")`). „Segen des Kriegshäuptlings“ (+15 %) wirkt unsichtbar aufs Pet; Zähmungen unter dem Buff speicherten 1,7 s statt 2,0 s, ohne Tempo-Zauber im Zauberbuch. Seit #189 kommen Tempo-Fähigkeiten nur aus dem Zauberbuch; ihr Tempo nimmt der Generator aber aus den gemessenen Werten (häufigster Wert, bei Abweichungen eine Warnung). Ein neuer Tempo-Zauber bekommt deshalb einen Eintrag von Hand in `tools/eigene/faehigkeiten.json` mit dem Tempo aus seiner Beschreibung („um 25%“ → 2,0 s ÷ 1,25 = 1,6 s), wie „Schnellerer Angriff II“.

`--ohne-tierausbilder` (vor dem Pfad) übernimmt aus den SavedVariables weder das Kennzeichen „Tierausbilder“ noch Jägerstufe und Goldpreis; was `erhebung.json` schon hat, bleibt. Nötig war das für Erhebungen bis Version 8, in denen das Addon die Wildtierausbildung manchmal als Tierausbilder erhob (#30: Pet-Stufen standen als Jägerstufe, TP als Preis da, und Beißen, Ducken, Sturmangriff und Gespinst hätten als „beim Tierausbilder, jede Familie“ alle Lehrtiere verloren). Seit #32 ordnet das Addon das Fenster richtig ein, bereinigt die SavedVariables beim Wechsel auf Version 9, und der Import liest ältere Erhebungen nicht mehr (seit #34 erst ab Version 10, weil Version 9 Jägerzauber enthalten kann); der Schalter bleibt als Vorsicht.

**Nur eigene SavedVariables (#104):** Der Import liest nur Dateien aus eigenen Kontoordnern; deren Namen stehen privat in `.ignore/eigene-konten.json`, neben dem Salz und wie dieses nicht im Repo (#62: ein Hash des Ordnernamens ließe sich zurückrechnen). Fehlt die Datei, legt der Import sie einmalig aus den Kontoordnern an, deren alter Hash (`konto:<Ordner>`) noch in `tools/eigene/eigene-melder.json` steht; Konto-Hashes eingetragener Ordner nimmt er bei jedem Lauf aus `eigene-melder.json`. Auf einem anderen Rechner die Datei aus der Sicherung dorthin legen. Liegt eine Datei unter einem anderen Kontoordner, bricht er ab, bevor er etwas schreibt: Die Spieler darin gälten sonst als eigene Melder, ihre Daten sofort als belegt und ungesalzen im Repo. Fremde Daten kommen über die Kanäle im Addon herein. Ein weiteres eigenes Konto (etwa eine zweite Installation) nimmt `--neues-konto` (vor dem Pfad) einmal auf; danach steht es in `.ignore/eigene-konten.json`. Das gilt auch, wenn der Client einen neuen Kontoordner anlegt: Seit dem Start von WoW Forever (Client `_forever_` statt `_classic_beta_`, 29.10.2026) heißt der Kontoordner anders, und der erste Import daraus braucht einmal `--neues-konto`. Die Daten aus der Beta liegen weiter im alten Ordner. Unbekannte Schalter brechen ebenfalls ab. Eine Zähmung ohne Kürzel (aus sehr frühen Versionen) ist unbrauchbar; ein Ersatzkürzel aus dem Kontoordner gibt es nicht mehr (#62).

**Goldpreise des Tierausbilders (#209):** Der Tierausbilder zeigt den Preis nach Ruf-Rabatt, und das Addon kann ihn nicht vom Grundpreis unterscheiden. Beim Import für 1.3.0 überschrieb so ein Charakter mit besserem Ruf 45 Preise mit Werten, die 10 % zu niedrig waren. Seitdem gilt beim Zusammenführen für `preis` der **höchste** gesehene Wert: Ein Rabatt senkt den Preis nur. Der Import meldet, bei wie vielen Rängen er einen niedrigeren Preis ignoriert hat. Senkt der Server einmal wirklich einen Preis, bleibt der alte stehen, bis man ihn in `tools/eigene/erhebung.json` von Hand berichtigt. Die Goldpreise stehen nur in den Rohdaten; `build-data.mjs` liest sie nicht, ins Addon kommen sie nicht.

**Lesungen der Wildtierausbildung (#139, #210):** Die Wildtierausbildung zeigt nur Ränge, die der Jäger kennt, und die TP relativ zum aktuellen Rang des Pets: beim aktuellen Rang 0, bei höheren den Aufpreis, bei niedrigeren den vollen Preis. `build-data.mjs` rechnet daraus die Preise zurück und braucht dafür Zeilen aus **derselben** Lesung. Deshalb legt der Import jede Liste aus den SavedVariables unverändert als eigene Lesung ab (`listen[Familie]` ist eine Liste von Lesungen), und `build-data.mjs` stellt die Gleichungen je Lesung auf. Eine Lesung kommt nicht doppelt hinein (gleiche Zeit oder genau gleiche Zeilen). Vorhandene Lesungen bleiben stehen (Regel aus #124). Der Import meldet, wie viele Lesungen neu und wie viele schon vorhanden waren.

**Nur bestätigte Lesungen (#111):** Seit #111 schreibt das Addon eine Liste erst nach `survey.lists`, wenn zwei Öffnungen nacheinander dieselbe Liste gezeigt haben (gelesen mit allen Filtern eingeblendet, Schutz vor einer Lesung, während sich das Fenster aufbaut). In den SavedVariables steht also keine einzelne, unbestätigte Lesung mehr, und der Import kann jede übernehmen.

**Fremde Lesungen (#111):** Stücke bestätigter Lesungen anderer Spieler (`ForeverHunterPetsDB.readings`) kommen nach `tools/eigene/erhebung-fremd.json`, gesalzen wie die anderen fremden Daten, eigene nicht. `build-data.mjs` rechnet daraus je Rang TP und Pet-Stufe wie bei den eigenen Lesungen, prüft wie das Addon (Fähigkeit der Familie, kein Widerspruch zu bekannten Werten) und übernimmt einen Wert ab 3 Meldern über zwei Absender, nur in einer Lücke. Jeder übernommene Wert steht einzeln unter „Werte aus fremden Lesungen“; widersprechen sich Melder, gibt es einen Hinweis, und es gilt der Wert mit den meisten Meldern (bei Gleichstand keiner). Dazu meldet #213 jeden neu belegten Wert.

Geschichte: Bis 1.0.0 gewann die jüngste Liste. Dadurch hätten beim Release 1.1.0-beta.1 belegte TP gefehlt oder wären überstimmt worden (Große Ausdauer R2 10 → 5 TP, Wutgeheul R1 ohne TP), denn eine spätere Liste kann kürzer sein, etwa bei einem frischen Jäger. Von #139 bis #210 wurden die Listen einer Familie deshalb zeilenweise zusammengeführt: Vorhandene Zeilen blieben, eine neue Liste ergänzte nur fehlende Zauber-IDs. Das mischte Lesungen. Beim Import für 1.3.0 stand Beißen R1 als gelernt aus der neuen Lesung neben Beißen R2 mit dem Aufpreis 4 aus einer alten Lesung, in der das Pet einen anderen Rang hatte; die Gleichung ergab R2 = 4 + 1 = 5 statt 4. Ein neuer Rang (der Jäger hat ihn erst später gelernt) wäre auf diese Weise gegenüber dem falschen aktuellen Rang gerechnet worden. Weil bei Widerspruch der größere Wert gilt, hätte eine spätere richtige Lesung einen solchen zu hohen Wert nie berichtigt. Bei der Umstellung wurde die zusammengeführte Liste jeder Familie zur ersten Lesung, gekennzeichnet mit `zusammengefuehrt: true` (nach 1.3.0 von Hand geprüft; `tools/data.json` blieb dabei gleich).

Zeigt schon die erste Lesung einer Familie nur den Aufpreis, ergibt das für einen Rang zwei Werte. Die Kosten eines Rangs hängen nicht von der Familie ab, deshalb nimmt `build-data.mjs` dann den größeren als vollen Preis; den Aufpreis rechnet das Addon zur Laufzeit selbst (`netCost` in `UI/Training.lua`). Den Hinweis „TP für Zauber … widersprechen sich“ gibt es nur, wenn sich der kleinere Wert nicht als Aufpreis erklären lässt, also wenn „voller Preis minus kleinerer Wert“ kein Preis eines niedrigeren Rangs derselben Fähigkeit ist. Dann stimmt an der Erhebung etwas nicht. Bis 1.0.0 galt der Wert, der zuerst errechnet wurde.

Die Skripte melden am Ende, was auffällt – `build-data.mjs` etwa Widersprüche zwischen Zähmungen derselben NPC-ID oder TP, die nicht zueinander passen. Ein Lauf ohne Änderung an Code oder Daten darf `tools/data.json` nur im Feld `generatedAt` verändern. `tools/lua-table.mjs` liest SavedVariables-Dateien und wird vom Import benutzt. Tabellen werden dabei zu Objekten ohne Prototyp (#74), damit ein Schlüssel `__proto__` in einer Datei nichts verändert.

## Paket bauen

```
node tools/package.mjs            # ZIP nach .pkgmeta in .ignore/dist/v<Version>.zip, Ordner Forever-Hunter-Pets/, Version aus dem TOC
```

Das Paket enthält alle von git verfolgten Dateien ohne das, was `.pkgmeta` ausnimmt, und ohne Punkt-Dateien – im Stand der Arbeitskopie. Es geht an Tester; 0.8.0 ging so von Hand zu CurseForge.

**Veröffentlichen** übernimmt seit 0.8.0 die GitHub Action `.github/workflows/release.yml` (BigWigs-Packager): Jedes gepushte Tag `v*` wird gepackt und nach CurseForge hochgeladen (Projekt-ID aus `## X-Curse-Project-ID` im TOC) und als GitHub-Release mit ZIP angelegt. Den Typ bestimmt der Tag-Name: Steht „beta“ irgendwo darin (Groß- und Kleinschreibung egal), wird es eine Beta, bei „alpha“ eine Alpha, sonst ein Release (geprüft am 06.11.2026 im Packager `BigWigsMods/packager@v2.6.1`, `release.sh` Z. 840–847, #130). Auf GitHub wird eine Beta eine Vorabversion (`prerelease`). Ein Release-Tag darf „alpha“ und „beta“ deshalb nirgends enthalten. Changelog ist `CHANGELOG.md` (englisch, `manual-changelog` in `.pkgmeta`), vor jedem Release oben um die neue Version ergänzen. Das CurseForge-API-Token liegt als Secret `CF_API_KEY` im Repo. Von Hand gestartet (Actions → Release → Run workflow) baut die Action nur probeweise, ohne Upload, und hängt das ZIP an den Lauf. **Gepinnte Actions** (#70): Die Schritte nutzen `actions/checkout`, `actions/upload-artifact` und `BigWigsMods/packager` mit dem Commit-SHA statt einem Tag, die Version steht als Kommentar dahinter (`@<SHA> # v7.0.1`). Ein Tag lässt sich verschieben; der Lauf beim Tag hat den CurseForge-Schlüssel und darf nur Code ausführen, der geprüft ist. Erneuern bewusst und einzeln: SHA des neuen Tags holen (`gh api repos/<owner>/<repo>/git/ref/tags/<tag>`; ist `object.type` „tag“, also ein annotiertes Tag, noch einmal `gh api repos/<owner>/<repo>/git/tags/<sha>` für den Commit), SHA und Kommentar ersetzen (`actions/checkout` steht auch in `test.yml`, beide gleich halten), dann einen Probelauf von Hand auf dem Branch starten (`gh workflow run release.yml --ref <branch>`), er muss grün sein.

**Name des ZIPs** (Regel des Nutzers, 18.10.2026, gilt für jedes Release): `v<version>.zip`, also wie das Tag, etwa `v1.1.0-beta.1.zip`; auf CurseForge heißt die Datei ebenso. Die Action setzt das mit `-n "{project-version}"`, `tools/package.mjs` genauso. Wichtig ist nur, dass CurseForge Beta und Spielversion richtig erkennt: Beta kommt aus dem Tag („beta“ im Namen), die Spielversion „Forever“ aus `## Interface` im TOC – nicht aus dem Dateinamen. Im ZIP liegt weiter der Ordner `Forever-Hunter-Pets/`, sonst lädt WoW das Addon nicht. Bis 0.9.0 hieß das ZIP `Forever-Hunter-Pets-v<version>-forever.zip`.

## Ablauf

- **Branches: GitFlow nach Atlassian.**
  - `develop` ist der Arbeitsstand. Direkt dorthin wird nichts committet (seit 17.10.2026, siehe „Issue, Branch, PR“). Ausgenommen sind MD-Dateien in `docs/` (siehe „Doku in `docs/`“).
  - `feature/<Nr>-<issue-titel-als-slug>` für jede Änderung: Der Branch geht von `develop` ab und kommt per Pull Request mit Merge-Commit (`--no-ff`) dorthin zurück; danach wird er lokal und auf origin gelöscht.
  - `release/<version>` (bei einer Beta etwa `release/1.1.0-beta.1`) geht von `develop` ab, bekommt die Versionsnummer, die Release Notes und nur noch Korrekturen aus dem Abschlusstest, und wird dann per PR **zuerst** nach `main` und danach zurück nach `develop` gemergt. Der Merge auf `main` bekommt das Tag. Einzelheiten unter „Release“.
  - `hotfix/<version>` geht von `main` ab und wird ebenfalls nach `main` und `develop` gemergt.
  - `main` enthält nur veröffentlichte Stände.
  - **Geschützt** (Ruleset „Protect develop and main“ auf GitHub, 17.10.2026): `develop` und `main` lassen sich nicht löschen und nicht per Force-Push überschreiben; Änderungen kommen nur per Pull Request mit einer Freigabe hinein. Ausgenommen ist die Rolle „Repository admin“ – der Maintainer pusht und mergt weiter direkt (GitHub meldet das als „Bypassed rule violations“).
  - **Release nach GitFlow** (Regel des Nutzers, 18.10.2026; PR erst nach dem Abschlusstest): Ein Release hat ein Issue. `release/<version>` (bei einer Beta mit Zusatz, etwa `release/1.1.0-beta.1`) geht von `develop` ab; erst dort werden die Version im TOC erhöht und die Release Notes in `CHANGELOG.md` (englisch, daraus macht die Action die Notizen für CurseForge und das GitHub-Release) geschrieben; mit ihnen die Punkte für das Fenster „Neue Version“ (`NEWS` in `UI/WhatsNew.lua`, höchstens fünf kurze, englisch mit Übersetzung in `Locales/deDE.lua`, nur bei Sichtbarem, nicht bei reinen Hotfixes; #242). Es folgen der Abschlusstest des Maintainers und gegebenenfalls kleine Korrekturen im Release-Branch. Ist der Test bestanden, kommt der Release-Branch **zuerst per PR nach `main`** (ausführlich, mit Zusammenfassung zur Abnahme und Verweisen auf alle Issues und PRs des Releases), danach per PR zurück nach `develop` (knapp: „Rückführung der Release-Änderungen nach `develop`, siehe PR #X“). Nach dem Merge in `main` bekommt der Merge-Commit das Tag `v<version>` – bei einer Beta mit Zusatz, etwa `v1.1.0-beta.1`; das Tag löst den Upload zu CurseForge und das GitHub-Release aus. Danach wird der Release-Branch gelöscht. Bis 0.8.0 lief ein Release ohne Release-Branch direkt von `develop` nach `main`.
    - **Immer ein eigener Branch** (Nutzer, 18.10.2026): Das Release liegt bis zum Abschluss auf `release/<version>`, damit auf `develop` parallel weiterentwickelt werden kann, während das Release gründlich getestet wird. Neue Features gehen in dieser Zeit ganz normal nach `develop`, nicht in den Release-Branch; dort landen nur die neuen Stammdaten und Korrekturen aus dem Abschlusstest. Da das Spiel über die Junction nur das Arbeitsverzeichnis sieht, liegt der Stand, der gerade getestet wird, im Arbeitsverzeichnis und die parallele Arbeit in einem Git-Worktree daneben (`git worktree add ../Forever-Hunter-Pets-<Nr> <branch>`).
    1. Issue „Release <version>“ mit Plan, Freigabe wie bei jedem Issue.
    2. `git switch -c release/<version> develop`; Version im TOC, Abschnitt in `CHANGELOG.md`, Stand in `CLAUDE.md` und `konzept.md`. **Datum des Releases** ist der Tag, an dem der Release-Branch angelegt wird, unabhängig von der Veröffentlichung (Regel des Nutzers, 18.10.2026).
    3. **Stammdaten und verworfene Nachrichten** (Regel des Nutzers, 22.10.2026, #100): Import im Release-Branch (siehe „Import bei jedem Release“), Übersicht alt → neu ins Release-Issue, die Zahlen in die Release Notes. Dazu werden die verworfenen Nachrichten (`ForeverHunterPetsDB.shareRejects`, je Nachricht eine Zeile mit der Zahl der Empfänge `n`, #107) durchgesehen: nach Grund ordnen und je Grund festhalten, ob es eine Lücke in unseren Daten ist, ein Fehler im Addon oder Altlast; das Ergebnis kommt als Kommentar ins Release-Issue. Neue Issues daraus nur nach Rückfrage.
    4. Probelauf der Action auf dem Release-Branch (Actions → Release → *Run workflow*, ohne Upload) und das ZIP daraus prüfen.
    5. Status *Testing*: Abschlusstest des Maintainers am lokalen Release-Branch, Schritt für Schritt im Issue – **nur, was im Release neu ist** (Version, Release Notes, neue Stammdaten, Korrekturen im Release-Branch, Paket); die einzelnen Issues sind schon getestet und werden nicht noch einmal geprüft. Korrekturen im Release-Branch.
    6. **Erst nach *Test passed*:** PR `release/<version>` → `main`, Status *In pull request*. Der PR listet alles auf, was im Release steckt, und verweist auf jedes Issue und jeden PR (Zusammenfassung zur Abnahme). Der Maintainer mergt.
    7. Tag `v<version>` auf den Merge-Commit in `main` und pushen – erst nach ausdrücklichem OK des Maintainers, denn das Tag veröffentlicht sofort.
    8. PR `release/<version>` → `develop`, knapp; der Maintainer mergt. Release-Branch löschen, Issue schließen.
  - **Beta und echtes Release** (Nutzer, 17.10.2026; seit 18.10.2026 überall mit Zusatz; ergänzt am 05.11.2026; Zählweise seit 06.11.2026, #130): Eine Beta trägt überall denselben Zusatz: Tag, Branch `release/…`, Version im TOC und Abschnitt im CHANGELOG. Ein echtes Release trägt keinen Zusatz. **Seit 1.0.0 werden Betas zur Zielversion nummeriert** (Vorabversionen nach SemVer): `1.1.0-beta.1` → `1.1.0-beta.2` → … → `1.1.0`. Die Zielversion steht von Anfang an fest, das echte Release heißt wie die Betas ohne Zusatz; so gibt es keine Lücken wie 1.1.0-beta, 1.2.0-beta, 1.3.0. Der Punkt vor der Nummer sorgt dafür, dass `beta.10` nach `beta.2` sortiert. Hotfixes von `main` bleiben bei der letzten Ziffer (`1.0.1`); 2.0.0 ist einer wirklich neuen Version des Addons vorbehalten, nicht einem Update. Bis 1.0.0 hießen Betas `<version>-beta`, etwa `0.9.0-beta`. Vor 1.0.0 war alles Beta; 1.0.0 (05.11.2026) ist das erste echte Release. **Auch danach erscheinen neue Versionen in der Regel zuerst wieder als Beta**, bis ein Stand das nächste echte Release ist (Nutzer, 05.11.2026: auf CurseForge nicht unüblich). Das ist eine Empfehlung, keine Pflicht (Nutzer, 11.11.2026): Ist etwas dringend, kann ein Release ohne Beta erscheinen, denn auf CurseForge laden die meisten aus dem Release-Kanal (erstmals 1.2.0, #159). Texte (CHANGELOG, Guide, Startdialog) dürfen deshalb nicht so klingen, als gäbe es keine Betas mehr. Der Zusatz steuert den Typ auf CurseForge, weil „beta“ darin steht (siehe „Veröffentlichen“). `v0.8.0` stammt von vor dieser Regel.
- **Issue, Branch, PR** (Regel des Nutzers, 17.10.2026):
  - **Ablauf eines Issues** (Regel des Nutzers, 17.10.2026), abgebildet in der Spalte *Status* des Projects:

    | Status | Bedeutung | Wer handelt |
    | --- | --- | --- |
    | Todo | noch nicht begonnen | – |
    | Approved | vom Maintainer freigegeben; der Umsetzungsplan wird geschrieben | Claude: Plan als Kommentar ins Issue |
    | Ready | Umsetzungsplan steht, wartet auf Freigabe | Maintainer: Plan freigeben oder ändern |
    | Ready for development | Plan freigegeben, die Arbeit kann beginnen | Claude: umsetzen |
    | In Progress | wird bearbeitet | Claude |
    | Test failed | Test im Spiel fehlgeschlagen; Befund steht im Issue | Claude: nachbessern oder Diagnose anfragen |
    | Testing | wartet auf den Test im Spiel oder wird getestet | Maintainer: testen, Ergebnis ins Issue |
    | Test passed | getestet, wartet auf den PR | Claude: Push, PR |
    | In pull request | PR offen, wartet auf Review und Merge | Maintainer: mergen |
    | Done | gemergt nach `develop` und geschlossen (automatisch über `Closes #<Nr>`) | Claude: aufräumen |

    Ohne Freigabe des Maintainers wird weder ein Plan geschrieben (*Approved*) noch umgesetzt (*Ready for development*). Der Umsetzungsplan steht als Kommentar im Issue: was sich ändert und wo, Bewertung nach Mehrwert, Komplexität und Risiko (bei Bugs auch Schwere, siehe [arbeitsweise.md](../konzept/arbeitsweise.md)), was geprüft wird und was der Maintainer testen soll. Es gibt nur einen gültigen Plan und je Testschritt nur einen gültigen Testauftrag: Ändert eine Entscheidung einen davon, wird der Kommentar bearbeitet (unten „Angepasst am …: was“) und die Änderung kurz kommentiert – was und warum, ohne Details; Ausnahmen wie ein neuer Plan oder Testauftrag sind erlaubt, wenn sie Sinn ergeben, aber nur nach Rückfrage (Regel des Nutzers, 21.10.2026). Den Status setzt, wer gerade handelt. Nur *Test passed* setzt immer der Maintainer selbst, Claude nur auf seine ausdrückliche Bitte (22.10.2026); auch ein vollständig abgehakter Testauftrag ist noch keine Abnahme. Soll der Maintainer (wieder) testen, kommt das Issue nach *Testing*, und der Kommentar beschreibt **Schritt für Schritt**, was er tun soll – vom `/reload` über jeden Klick bis zu dem, was er zurückmelden soll.
  - **Issue:** Jede Änderung hat ein GitHub-Issue. Gibt es keins, wird eins angelegt.
  - **Branch:** `feature/<Nr>-<issue-titel-als-slug>`, Titel klein, Wörter mit Bindestrich, etwa `feature/3-tiernamen-in-der-sprache-des-clients`, Umlaute als ae, oe, ue, ss. Gemeint ist das Muster „[Issue-Nummer] [Issue-Name]“; Git erlaubt in Branch-Namen weder Leerzeichen noch eckige Klammern.
  - **Commits:** `#<Nr> <Issue-Titel> => <was im Commit passiert ist>`, etwa `#3 Tiernamen in der Sprache des Clients => Namen aus der Sichtung vor den Daten`. Bei einem englischen Issue bleibt der Titel englisch, der Teil nach `=>` ist deutsch wie alle Commit-Meldungen.
  - **Pull Request:** Nach `develop` kommt nichts direkt, nur per PR, in der Sprache des Issues. Er erklärt genau, **was** geändert wurde, **warum** und **welche Folgen** es hat (Daten, Speicher, Verkehr im Kanal, Verhalten im Spiel, Doku), dazu, was wie geprüft ist. Der PR-Text beginnt mit `Closes #<Nr>`, auch bei einem deutschen PR (Regel des Nutzers, 20.10.2026): GitHub versteht nur englische Schlüsselwörter (`Closes`, `Fixes`, `Resolves`), „Schließt #47“ verknüpft nichts. Weil `develop` der Standard-Branch ist, schließt schon der Merge nach `develop` das Issue, und die Automatik des Projects setzt es auf *Done*. Release-PRs nach `main` tragen kein `Closes`. **Definition of Done:** Das Issue ist dokumentiert, lokal im Spiel getestet und nach `develop` gemergt. Gemergt wird erst nach dem Test im Spiel.
  - **Test im Spiel:** Was der Maintainer im Spiel prüfen soll, kommt als Kommentar ins Issue (Checkliste in der Sprache des Issues mit Schritten und erwartetem Ergebnis), sobald es bereitsteht. So ist es auch in der nächsten Sitzung auffindbar; das Ergebnis wird dort ebenfalls festgehalten.
  - **Bündel mit eigenem Parent-Issue** (Regel des Nutzers, 23.10.2026, #109; ergänzt am 07.11.2026 und 10.11.2026):
    - Vor jedem Umsetzungsschritt sehen wir ins Backlog, bestimmen die nächste Aufgabe und dazu die Issues, die direkt mit erledigt werden sollten, könnten oder müssen (gleiche Stelle, Voraussetzung, gleiches Thema).
    - Für so ein Bündel entsteht ein eigenes **Parent-Issue** mit dem Titel „Bündel: …“. Es fasst die Sub-Issues kurz zusammen, begründet das Bündel und nennt, was bewusst nicht dazugehört. Die Fach-Issues hängen als GitHub-Sub-Issues darunter und bleiben gleichrangig (REST `POST /repos/<owner>/<repo>/issues/<Parent>/sub_issues` mit der numerischen `id` des Sub-Issues als `sub_issue_id`).
    - Immer nur **ein** Bündel zur Zeit, ein Thema. Gebündelt wird nach Sinn: 4–5 Issues sind ein Richtwert, der überschritten werden darf, wenn es sinnvoll ist; werden es deutlich mehr, wird vorher nachgefragt (Maintainer, 10.11.2026, beim sechsten Sub-Issue von #148). Ein Parent gibt es nur ab zwei Issues; ein einzelnes Issue läuft wie bisher. Die Zustimmung des Maintainers zum Bündel gilt als Absprache für „mehrere Issues in einem Branch“.
    - **Ein Plan, ein Testauftrag, ein Status:** Umsetzungsplan und Testauftrag stehen nur im Parent, je Sub-Issue ein Abschnitt in der Reihenfolge der Abarbeitung; die Sub-Issues bekommen nur einen Verweis. Es bleibt bei genau einem gültigen Plan und einem gültigen Testauftrag (#91), jetzt je Bündel. Den Ablauf der Tabelle oben trägt das Parent; **die Sub-Issues ziehen im Project immer mit** (Maintainer, 07.11.2026): Wer den Status des Parents setzt, setzt ihn bei jedem Sub-Issue gleich, ohne Nachfrage. Ein Sub-Issue, das nachträglich ins Bündel kommt, geht seinen eigenen Weg (*Approved*, *Ready*, *Ready for development*, *In Progress* …), bis es den Stand des Parents erreicht hat; die übrigen bleiben, wo sie sind (Maintainer, 11.11.2026, #160). *Done* setzt der Merge über `Closes`.
    - **Branch, Commits, Test, PR:** Branch `feature/<Parent-Nr>-<slug>` von `develop`. Die Sub-Issues werden von oben nach unten abgearbeitet; **jeder Commit nennt das Sub-Issue**, an dem er arbeitet: `#<Sub-Nr> <Sub-Titel> => <was passiert ist>`. Nach jedem Sub-Issue wird ohne Spiel geprüft (Syntax, Logik, Probe-Import); im Spiel getestet wird **erst am Schluss, alles zusammen**. Ein Sub-Issue, das größer wird als gedacht oder blockiert, wird abgehängt und geht zurück ins Backlog. Ein PR mit `Closes #<Parent>` und `Closes #<Sub>` für jedes Sub-Issue; gemergt wird mit Merge-Commit (`--no-ff`), nie mit Squash oder Rebase-Merge, damit die Commits je Issue in der Historie bleiben.
  - **Epic für ein größeres Konzept** (Regel des Nutzers, 13.11.2026, #186): Entstehen aus einem freigegebenen Konzept viele Issues, hält ein Issue „Epic: …“ mit dem Label `epic` das Konzept fest und listet die Issues als Checkliste in der Reihenfolge der Umsetzung, dazu Folgethemen, die das Epic nicht offen halten.
    - Ein Epic bekommt **keinen eigenen Branch** und keinen Plan oder Testauftrag; es läuft nur mit. Umgesetzt wird in den einzelnen Issues, einzeln oder als Bündel wie oben, vorsichtig nacheinander.
    - Die Issues hängen als **GitHub-Sub-Issues** am Epic, von oben (zuerst) nach unten (zuletzt) in der Reihenfolge der Umsetzung, Folgethemen am Ende (Maintainer, 13.11.2026); jedes Issue verweist außerdem im Text auf das Epic. Weil ein Issue nur ein Parent haben kann, hängt ein Bündel als Ganzes am Epic: Sein Parent-Issue kommt an die Stelle seiner Issues, und die Issues wandern darunter (Sub-Issues lassen sich schachteln).
    - Geschlossen wird das Epic mit dem PR des letzten Issues der Checkliste: Dieser PR trägt zusätzlich `Closes #<Epic>`.
  - **Ausnahmen** sind erlaubt, wenn sie vorher abgesprochen sind: etwa kein Issue für eine Kleinigkeit, mehrere Issues in einem Branch (seit #109 als Bündel, siehe oben; vorher `feature/<Nr>-<Nr>-<slug>` und `#<Nr> #<Nr> …` in den Commits) oder ein Commit direkt auf `develop`. Die Regel soll Überblick und ein ruhiges Review jeder Änderung ermöglichen, nicht verbieten.
  - **Doku in `docs/`** (Regel des Nutzers, 12.11.2026, #168): MD-Dateien in `docs/` dürfen immer direkt auf `develop` bearbeitet, committet und gepusht werden, ohne eigenen Branch und PR. Sie haben keine Auswirkung auf das Produkt, weil `.pkgmeta` `docs/` aus dem Paket nimmt. Das gilt nur für `docs/`: `README.md`, `CHANGELOG.md` und die übrigen Dateien in der Wurzel laufen weiter über Branch und PR, solange nichts anderes abgesprochen ist.
- **Konzeptarbeit im privaten Entwurf** (Regel des Nutzers, 12.11.2026; erst am selben Tag in Discussions, #168, dann umgezogen, weil sich Konzepte dort schlecht ausarbeiten lassen): Ein Thema, das noch früh ist und viel Feinabstimmung braucht, wird als Entwurf in `.ignore/konzepte/<thema>-entwurf.md` ausgearbeitet, nicht im Issue; ein Issue ist ein Arbeitsauftrag. Der Entwurf liegt nur lokal und ist nicht im Repo; der Maintainer schreibt selbst darin.
  - Oben steht **„Stand: Entwurf, nichts entschieden“** und die Herkunft. Offene Fragen stehen unten, je Frage ein Abschnitt mit Platz für die Antwort. Was im Chat dazu besprochen wird, kommt in den Entwurf, wie sonst ins Issue.
  - **Ist etwas entschieden,** entstehen daraus Issues (bei vielen ein Epic, siehe oben; gebündelt wird erst vor dem jeweiligen Umsetzungsschritt), und die Entscheidung kommt mit Datum nach [konzept.md](../konzept/konzept.md) und [entscheidungen.md](../konzept/entscheidungen.md).
- **Discussions für die Meinung der Spieler** (Regel des Nutzers, 12.11.2026): Zu einem Entwurf kann es eine Discussion (Kategorie *Ideas*) geben, in der Spieler ihre Gedanken äußern. Ihr erster Beitrag sagt kurz und ohne Technik, worum es geht und wozu Rückmeldungen gesucht sind; konkrete Vorschläge und technische Einzelheiten stehen nur im Entwurf. Rückmeldungen aus der Discussion fließen in den Entwurf ein.
  - **Bedienung:** `gh` hat keine eigenen Befehle für Discussions; gelesen, angelegt, kommentiert und bearbeitet wird über `gh api graphql` (`createDiscussion`, `addDiscussionComment`, `updateDiscussion`, `updateDiscussionComment`). Ein Issue in eine Discussion umwandeln geht nur im Browser; sonst wird die Discussion neu angelegt und das Issue mit Verweis als *not planned* geschlossen und aus dem Project genommen (so bei #165 → #167).
- **Inkremente:** ein Schritt nach dem anderen, jeder im Spiel prüfbar. In `feature/…`-Branches wird jederzeit committet, auch vor dem Test im Spiel; Nachbesserungen nach dem Test kommen als weitere Commits dazu. PR und Merge folgen erst, wenn der Schritt im Spiel getestet ist. Nach `develop` und `main` wird nie direkt committet, nur per PR oder nach vorheriger Absprache (Regel des Nutzers, 21.10.2026); ausgenommen sind MD-Dateien in `docs/` auf `develop` (12.11.2026, #168).
- **Meilensteine, Vorhaben, Pläne und Änderungswünsche** stehen auf GitHub: Meilensteine als Milestones, Aufgaben als Issues mit Label (`bug`, `enhancement`, `documentation`, `accessibility`; falsche Daten sind aus Sicht der Spieler ein Fehler und bekommen `bug`, seit 21.10.2026), alles im öffentlichen Project „Forever Hunter Pets“. **Jedes Issue bekommt beim Anlegen auch den Issue-Typ** (Regel des Nutzers, 18.11.2026): *Bug* für Fehler und falsche Daten, *Feature* für Neues und Verbesserungen (auch Bündel und Epics), *Task* für Releases, Aufräumen im Code, Konzepte, Arbeitsregeln und reine Doku. `gh issue create` kennt keinen Typ; er wird danach per `gh api graphql` mit `updateIssueIssueType` gesetzt (IDs der Typen über `repository { issueTypes }`). Label und Typ sind zweierlei: Der Typ sagt, *was* ein Issue ist, und das Project kann danach gruppieren; Labels sind freie Schlagwörter. Alle Issues bis #210 wurden am 18.11.2026 nachgetragen. Vorlagen: *Bug report* (`bug`, Typ *Bug*, auch für falsche Daten) und *Feature wish* (`enhancement`, Typ *Feature*); sie setzen Label und Typ selbst (#211).
- **Moderation:** Fremde können Issues anlegen und kommentieren – gewollt für Fehler und Funde. Die Vorlagen (`.github/ISSUE_TEMPLATE/`) helfen nur, Pflichtfelder gibt es keine, Freitext bleibt erlaubt. Regeln in `CODE_OF_CONDUCT.md`. Bei Störungen: Kommentar ausblenden (*Hide*, Grund Spam/Missbrauch/Off-Topic), Gespräch sperren (*Lock conversation*), Person blockieren (Profil-Einstellungen → *Blocked users*, gilt für alle Repos), bei einer Welle zeitweise *Settings → Moderation → Interaction limits*. Dauerhaft wird nichts eingeschränkt. Das Wiki ist aus. Discussions sind seit 12.11.2026 an (für die Meinung der Spieler zu Entwürfen, siehe oben); dort gelten dieselben Werkzeuge zur Moderation. Das Project ist öffentlich, aber nur für den Maintainer bearbeitbar.
- **Version:** `## Version` in `Forever-Hunter-Pets.toc`. Auf `develop` und in Feature-Branches bleibt dort die Nummer des letzten Releases stehen; erhöht wird sie **erst im Branch `release/<version>`**, als Teil des Releases (bei einer Beta mit Zusatz, etwa `1.1.0-beta.1`). So entsteht keine Nummer, die nie veröffentlicht wird (0.4.0 wurde so übersprungen, entschieden am 14.10.2026).
  - **Schema:** Ein Release aus `develop` erhöht die mittlere Ziffer (0.5.0 → 0.6.0). Die letzte Ziffer bleibt Hotfixes vorbehalten: `hotfix/0.5.1` geht von `main` ab, bekommt die Nummer 0.5.1 und wird nach `main` (Tag `v0.5.1`) und zurück nach `develop` gemergt. Weil `develop` die Nummer nie vorab erhöht, gibt es dabei keinen Konflikt um die Versionszeile.
- **Sprache:** Doku, Konzepte, Kommentare und Commit-Meldungen deutsch; README, NOTICE, CONTRIBUTING, CODE_OF_CONDUCT, CHANGELOG, die Vorlagen in `.github/` und die Anleitung englisch.
  - **Sprache der Issues** (Regel des Nutzers, 17.10.2026): Issues, die wir selbst anlegen, sind deutsch und werden deutsch bearbeitet – Titel, Beschreibung, Kommentare, Testaufträge, Branch-Name, Commit-Titel und PR. Ein Issue, das jemand anderes in einer anderen Sprache anlegt, wird auf Englisch bearbeitet (Kommentare, PR). Mit dem Nutzer wird immer deutsch gesprochen, auch wenn das Issue englisch ist. Grund: Deutsch ist die Muttersprache des Maintainers; so wird besser gearbeitet. Die Vorlagen in `.github/` bleiben englisch, damit jeder melden kann.
  - **Sprache der Discussions** (Regel des Nutzers, 12.11.2026, #168): Eine Discussion wird in der Sprache weitergeführt, in der sie begonnen hat, wenn das Deutsch oder Englisch ist. Der Maintainer startet seine eigenen immer auf Deutsch. Eine Discussion, die in einer anderen Sprache beginnt, wird auf Englisch weitergeführt.
  - Oberflächentexte des Addons englisch als Schlüssel, deutsch in `Locales/deDE.lua`.

## Lizenz und Fremdinhalte

In die Daten kommt nur, was im Spiel selbst erhoben wurde oder was der Client zur Laufzeit liefert (entschieden am 15.10.2026, siehe [entscheidungen.md](../konzept/entscheidungen.md)). Daten von fremden Seiten und aus fremden Addons kommen nicht hinein. Jede Quelle wird in [NOTICE.md](../../NOTICE.md) genannt.
