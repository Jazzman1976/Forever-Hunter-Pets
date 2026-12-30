# Quellen

Woher die Daten des Addons stammen, wie sie belegt sind, was sie nicht können und wie es um die Rechte steht.

## Grundsatz

In die Daten kommt nur, was **im Spiel selbst erhoben** wurde, und das Addon nutzt dazu, was **der Client zur Laufzeit liefert** (entschieden am 15.10.2026). Daten von fremden Seiten und aus fremden Addons kommen nie ins Repo und nie ins Addon. Jede Angabe in `tools/eigene/` hat einen Beleg, und `tools/build-data.mjs` bricht ab, wenn einer fehlt.

Was niemand gefunden hat, steht nicht in den Daten. Das Addon zeigt solche Lücken als Aufgabe: „unentdeckt“ bei einem Rang ohne Lehrtier, „Fundort unbekannt“ bei einem Tier ohne Fundort, „Unbekanntes Tier (#ID)“ bei einem Tier ohne Namen.

## Vom Client zur Laufzeit

Namen und Beschreibungen der Fähigkeiten (`C_Spell`), Icons, Zonennamen (`C_Map.GetMapInfo`), Kartenbilder und erkundete Gebiete, 3D-Modelle (`SetCreature`) und Tooltips. Nichts davon liegt im Repo.

## Die Sammelwege

| Weg | Auslöser | Liefert | Modul | Datei in `tools/eigene/` |
| --- | --- | --- | --- | --- |
| **Erhebung** | Fenster „Wildtierausbildung“ oder Tierausbilder öffnen; Pet rufen | Fähigkeiten, Ränge, Zauber-IDs (aus dem Tooltip der Zeile), Pet-Stufe, angezeigte TP, Familien je Fähigkeit; vom Tierausbilder Jägerstufe und Preis; das Zauberbuch der Pets | `Core/Survey.lua` | `erhebung.json` |
| **Sichtung** | Wildtier mit Familie (kein Dämon, #80, kein Begleiter eines NPCs, #90) anvisieren, mit der Maus berühren oder mit Namensplakette sehen, bis etwa 28 m | NPC-ID, Name in Client-Sprache, Stufe, Einstufung, Familie und Familienname, Angriffstempo | `Core/Sightings.lua` | `sichtungen.json` |
| **Zähmen** | „Wildtier zähmen“ gelingt | Zauber-IDs und Angriffstempo, die das Tier mitbrachte; Stufe | `Core/Observe.lua` | `beobachtungen.json` |
| **Fremde Ränge** | eine fremde Zähmung zeigt einen Zauber, den keine Fähigkeit kennt (#103) | Name und Rang des Zaubers vom eigenen Client | `Core/ForeignRanks.lua` | `fremde-raenge.json` |
| **Fundort** | Sichtung oder Zähmbeginn, Tier in etwa 10 m | Zelle eines Rasters von 2 % der Karte (50 × 50) an der Position des Spielers | `Core/Places.lua` | `zellen.json` |
| **Befund** | von Hand, nach Beobachtung im Spiel | ein Lehrtier bestätigt oder widerlegt, mit Quelle und Datum | – | `korrekturen.json` |
| **Fundort von Hand** | von Hand, im Spiel gesehen | Punkte in Prozent der Karte, mit Quelle und Datum | – | `fundorte.json` |

Dazu kommen von Hand `tiere.json`, `familien.json` und `faehigkeiten.json` (für Angaben, die keine Erhebung liefert, etwa das Angriffstempo); auch dort braucht jeder Eintrag einen `beleg`. `eigene-melder.json` hält die Kürzel der eigenen Charaktere.

`tools/import-observations.mjs` holt alles aus den SavedVariables, `tools/build-data.mjs` leitet daraus die Daten ab. Die Regeln dafür:

- **Fähigkeiten:** Ränge gleichen Namens bilden eine Fähigkeit. Bietet der Tierausbilder einen Rang an, lernt man sie dort, und jede Familie kann sie; sonst lernt man sie von Tieren, und sie gilt nur für die Familien, in deren Wildtierausbildung oder Zauberbuch sie stand: bei eigenen Lesungen und Zähmungen sofort, bei fremden ab 3 Meldern über zwei Absender, Lesungen und Zähmungen zusammengezählt (#327, #328). Was nicht gesehen wurde, wird nicht angenommen.
- **Angriffstempo:** Ein abweichendes Tempo ist eine passive Fähigkeit im Zauberbuch des Pets, mit eigener Zauber-ID und Namen („Schnellerer Angriff III“, „Langsamerer Angriff II“); normales Tempo (2,0 s) hat keine (im Spiel geprüft am 16.10.2026). **Es zählt nur das Zauberbuch einer Zähmung** (#189): Lehrtiere sind die Tiere, die den Zauber beim Zähmen mitbrachten; fehlt er im Zauberbuch, hat das Tier ihn nicht. Gemessene Werte (`UnitAttackSpeed`) aus Zähmungen und Sichtungen werden nicht ausgewertet, weil Buffs des Jägers unsichtbar auf das Pet wirken (siehe [api-befunde.md](api-befunde.md#angriffstempo-probe-16102026)). Welches Tempo ein Zauber bedeutet, steht in seiner Beschreibung („Erhöht das Angriffstempo um 25%.“ → 2,0 s ÷ 1,25 = 1,6 s). Der Generator nimmt den häufigsten gemessenen Wert der Zähmungen mit dem Zauber, ein Eintrag von Hand in `faehigkeiten.json` geht vor. Jedes neue Tempo bestätigt der Maintainer beim Import einzeln (siehe [entwicklung.md](entwicklung.md)). Platzhalter „Angriffstempo“ mit Ersatz-ID gibt es seit #189 nicht mehr.
- **Zauber aus dem Zauberbuch**, die in keiner Liste stehen, kommen dazu, ohne Pet-Stufe und TP: Das Pet kann sie, der Jäger noch nicht.
- **Fremde Ränge** (#103): Zeigt eine fremde Zähmung einen Zauber, den keine Fähigkeit kennt, nennt der eigene Client Name und Rang dazu (`C_Spell`, Laufzeitdaten; übertragen wird dafür nichts). Der Import legt sie in `fremde-raenge.json` ab. Ab 3 fremden Meldern über 2 Absender (oder mit einem eigenen) wird daraus ein Rang einer Fähigkeit gleichen Namens, ohne Pet-Stufe und TP; ein Name, den keine Fähigkeit trägt, wird eine neue Fähigkeit und muss beim Import bestätigt werden (#37, Prüfung auf Jägerzauber). Im Spiel erscheinen nur neue Ränge bekannter Fähigkeiten.
- **TP:** Die Wildtierausbildung zeigt beim aktuellen Rang des Pets 0, bei höheren den Preis abzüglich dessen, bei niedrigeren den vollen Preis. Daraus wird der Preis zurückgerechnet; was sich noch nicht rechnen lässt, bleibt leer. Zeigen Familien verschiedene Preise (Spurt R1: Wolf, Katze und Eber 15, Krebs, Bär und Gorilla 0), ist der höchste der Normalpreis (#328); die Ausnahmen je Familie stehen von Hand in `kosten-je-familie.json` (#333).
- **Je Familie** gilt die zuletzt gelesene vollständige Wildtierausbildung. Sie ersetzt die vorige, damit eine falsche Liste (etwa beim Pet-Wechsel) nicht stehen bleibt.
- **Tiere:** aus eigenen Sichtungen sofort, aus fremden ab 3 Meldern; ebenso die Stufe aus Zähmungen (#103). Der Name: der eigene, sonst ein fremder, den selbst genug Melder nennen (#47); abweichende Namen meldet der Generator.
- **Fundorte:** Zellen werden als Punkt in der Zellmitte ausgeliefert: eigene sofort, fremde ab 3 Meldern (je Melder gespeichert seit #2). Im Spiel gilt dieselbe Schwelle, gezählt je Tier und Karte (#103); ältere fremde Zellen ohne Melder zählen dabei nicht mit.

Das Teilen im Spiel (`Core/Comm.lua`) bringt die Erhebungen anderer Spieler mit; sie stehen in deren SavedVariables und kommen über den Import in die eigenen Daten, wenn sie die Regeln unten erfüllen.

## Belegung der Lehrtiere

| Stufe | Bedeutung | im Addon |
| --- | --- | --- |
| **belegt** | ein eigener Charakter hat es beim Zähmen gesehen, ein Befund „bestätigt“ liegt vor, oder 3 verschiedene andere Spieler haben es gesehen | immer gezeigt |
| **unsicher** | bisher von 2 anderen Charakteren gemeldet (weniger als 3); gilt im Spiel für jede Datenart (#136), in den Stammdaten nur für Paare; was nur einer meldet, wird weder ausgeliefert noch gezeigt (#103) | auf Wunsch, mit „?“ |
| **unbelegt** | nur geschätzt, noch nicht gesehen (Idee „Lehrtiere schätzen“, bisher gibt es keine) | auf Wunsch, mit „!“; der Schalter erscheint erst, wenn es Schätzungen gibt |
| **widerlegt** | eine Zähmung zeigte den Rang nicht, obwohl die Stufe reichte und kein höherer Rang da war; eine Zähmung mit einem Zauber, den keine Fähigkeit kennt, widerlegt nichts (#114), ein Rang ohne Pet-Stufe wird nie widerlegt (#103) | nie gezeigt, nicht ausgeliefert |

Eigene Zähmungen gelten als bewiesen, gesehen wie nicht gesehen, und gehen allem Fremden vor. Unter Fremden geht gesehen vor widerlegt. „3 verschiedene andere Spieler“ heißt seit #15: 3 verschiedene Melder, die zusammen über mindestens zwei verschiedene Absender kamen (`tools/eigene/melder-wege.json`); ein einzelner Absender genügt nie. Das gilt ebenso für Tiere aus Sichtungen, für fremde Fundort-Zellen und fremde Ränge – eine Regel für alles (#103). Die Zahlen stehen oben in `tools/build-data.mjs` (`FOREIGN_SURE`, `FOREIGN_UNSURE`) und gleich in `Core/Init.lua`. Melder ohne vermerkte Herkunft zählen wie bisher. Die Regel stützt sich darauf, dass die Fähigkeiten eines Tiers an seiner NPC-ID hängen und nur der Rang an der Stufe. Widersprechen sich Zähmungen derselben NPC-ID, meldet der Generator das – dann wackelt diese Annahme. Gemeldet wird ab der Pet-Stufe des Rangs oder ab der niedrigsten Stufe, auf der das Tier ihn schon gezeigt hat, je nachdem, was kleiner ist (#311). Unter der Pet-Stufe bleibt es bei der Meldung, das Paar entfällt dort nie von selbst; ob es widerlegt ist, entscheidet der Maintainer mit einem Befund in `korrekturen.json`.

## Grenzen der Daten

- **Nur, was jemand gesehen hat.** Ein Rang, den kein Spieler gelernt oder gezähmt hat, fehlt; ebenso Tiere, die niemand angevisiert hat.
- **Namen in der Sprache, in der sie erhoben wurden.** Ein deutscher Client liefert deutsche Namen; englische kommen erst, wenn jemand mit englischem Client sammelt. Fähigkeits- und Zonennamen nennt der Client ohnehin in seiner Sprache.
- **Fundorte sind „hier ungefähr“.** Der Client nennt nur die Position des Spielers. Gezählt wird nur aus etwa 10 m Nähe, und das Raster rundet auf etwa 60–100 m. Wandernde Tiere ergeben eine Kette von Zellen. An einer Zonengrenze kann deshalb ein Tier aus der Nachbarzone in der eigenen Zone landen. Das verhindern die Sperrliste mit `karten` und die Prüfung auf Grenzfälle in `build-data.mjs` (#285).
- **TP** fehlen, solange kein Pet die Fähigkeit in der Wildtierausbildung zeigte, das den Rang darunter noch nicht hatte.
- **Pet-Stufen** der Ränge, die nur der Tierausbilder anbietet und die der Jäger noch nicht kennt, fehlen; bekannt ist dann nur die Jägerstufe.
- **Wildtierkunde** zeigt in Forever die Fähigkeiten eines Tiers nicht (an Blizzard gemeldet) und taugt deshalb nicht zum Sammeln von Fähigkeiten. Gesammelt wird daraus, ob ein Tier zähmbar ist (#306), dazu Ernährung und Spezialisierung der Familie (#292).

## Rechte und Lizenz

Die MIT-Lizenz gilt für den Code und für die selbst erhobenen Daten (`tools/eigene/`, `Data/Data.lua`). Namen, Texte, Icons, Karten und Modelle gehören Blizzard Entertainment; das Addon holt sie zur Laufzeit vom Client. Die Aufstellung steht in [NOTICE.md](../../NOTICE.md).

Regeln, die daraus folgen:

- **Nichts aus fremden Addons**, weder Code noch Datentabellen, und keine Daten von fremden Seiten – auch nicht als Ausgangspunkt. Lieber eine Lösung, die nur nutzt, was der Client zur Laufzeit liefert, auch wenn sie weniger bequem ist.
- **Jede neue Quelle** – nur mit ausdrücklicher schriftlicher Erlaubnis ihres Rechteinhabers – wird hier und in NOTICE.md eingetragen, bevor ihre Daten hineinkommen.
- Wer Rechte an einem Inhalt hat und ihn entfernt haben möchte, meldet sich über ein Issue im Repository.
