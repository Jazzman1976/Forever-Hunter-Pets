# Befunde zur Forever-API

Was der WoW-Forever-Client Addons erlaubt und was nicht – jeweils im Spiel geprüft (Build 1.60.1.70338, deDE, Oktober 2026). Gesammelt während der Entwicklung. Wie das Addon damit umgeht, beschreibt [addon-technik.md](addon-technik.md).

Der Client meldet `## Interface: 16001` und `WOW_PROJECT_ID == WOW_PROJECT_CAMELOT`. Es ist die moderne Engine: `C_Map`, `C_Spell`, `C_SpellBook`, `C_AddOns`, Addon-Compartment.

## Auslesen (API-Probe `/fhp api`)

- **Die Craft-API fehlt in Forever** (`GetNumCrafts`, `GetCraftInfo`, `CraftFrame`, Ereignisse `CRAFT_*`), ebenso `GetPetTrainingPoints`. Das alte Fenster „Wildtierausbildung“ ist so nicht auslesbar.
- **Pet-Zauberbuch geht:** `C_SpellBook.GetSpellBookItemInfo(i, 1)` liefert `spellID` und Rang; die IDs sind die Zauber-IDs der Pet-Ränge (Beißen Rang 3 = 17256). `IsSpellKnown(id, true)` sagt je Rang, ob das aktive Pet ihn kann. Ohne `true` und für nicht aktive Ränge kommt `false`.
- **Familie mit ID:** `UnitCreatureFamily("pet")` liefert Name und ID („Eber“, 5), die ID ist die Familien-ID, die auch die Daten nutzen.
- **Auch Dämonen haben eine Familie** (20.10.2026, #80): Teufelspirscher und Teufelstöter liefern 15 „Teufelsjäger“, der Leerwandlerdiener (Diener eines NPC) 16 „Leerwandler“. Zähmen bricht bei ihnen mit „Ungültiges Ziel“ ab, bevor der Zauber beginnt.
- **Kreaturtyp mit ID** (20.10.2026, #80): `UnitCreatureType(unit)` liefert Name und eine sprachunabhängige ID („Wildtier“, 1; „Dämon“, 3). `C_CreatureInfo.GetCreatureTypeInfo(1)` gibt `{ id = 1, name = "Wildtier" }`.
- **Karten gehen:** `C_Map.GetMapArtLayers` (1002 × 668, Kacheln 256) und `GetMapArtLayerTextures`; `C_Map.GetAreaInfo(12)` = „Wald von Elwynn“; uiMapID 1429 stimmt.
- `C_Spell.GetSpellDescription(id)` gab beim ersten Aufruf nichts zurück. Die Beschreibung aus den Daten bleibt Reserve.
- Registrierbar: `UNIT_PET`, `UNIT_PET_TRAINING_POINTS`, `PET_BAR_UPDATE`, `SPELLS_CHANGED`, `LEARNED_SPELL_IN_SKILL_LINE`, `TRAINER_SHOW`, `PET_STABLE_SHOW`.
- **Zweite Probe:** Beim Öffnen des Ausbildungsfensters feuert `TRAINER_SHOW`. Forever zeigt die Wildtierausbildung also vermutlich als Trainer-Fenster (`GetNumTrainerServices`, `GetTrainerServiceInfo`). Ausbildungspunkte liefert `C_PetInfo.GetPetTrainingPoints`. Weitere Kandidaten: `C_StableInfo.GetStablePetInfo`, `GetActivePetList`.
  - **Ausbildungspunkte kommen durch Treue und Stufe** (Maintainer, 01.01.2027, #347): So sagt es der Tooltip der Wildtierausbildung. Eine Katze der Stufe 37 mit Treuestufe 1 hatte gesamt 0 und verbraucht 15, also -15 frei; das Fenster zeigt dann 0. Ein Pet der Stufe 36 mit Treuestufe 6 („Bester Freund“) hatte gesamt 180 und verbraucht 130. Eine Windnatter der Stufe 18 hatte mit Treuestufe 1 gesamt 0, direkt nach dem Aufstieg auf Treuestufe 2 gesamt 18 (verbraucht 5). Alles passt zu Stufe × (Treuestufe - 1); die Treuestufen 3 bis 5 sind nicht gemessen. **Nach einer neuen Stufe kommen die Punkte verspätet:** Ein Raptor mit Treuestufe 2 stieg auf Stufe 14, der 14. Punkt kam erst nach dem nächsten getöteten Gegner. Steigende Punkte beweisen also keine neue Treuestufe. Das Begleiterfenster nennt die Punkte nicht.
- **Dritte Probe: das Ausbildungsfenster ist lesbar.** Es ist ein Trainer-Fenster ohne NPC (`UnitName("npc")` = nil, `IsTradeskillTrainer()` = false). `GetTrainerServiceInfo(i)` liefert Name, Status, Icon, Pet-Stufe und Rang („Beißen | used | 132278 | 16 | Rang 3“), `GetTrainerServiceCost(i)` die TP, `GetTrainerServiceDescription(i)` die Beschreibung. `C_PetInfo.GetPetTrainingPoints()` = gesamt | verbraucht (110 | 41).
  - Die Liste enthält die Ränge, die der Jäger kennt **und** die die Familie des aktiven Pets lernen kann (beim Eber 21 Einträge). `used` = hat das Pet schon („Bereits bekannt“), `available` = lernbar.
  - Direkt bei `TRAINER_SHOW` ist die Liste teils noch unfertig (Rang = nil, alles `available`); ein zweiter Durchlauf kurz danach stimmt.
  - Der Filter „Bereits bekannt“ ist im Spiel standardmäßig aus; dann fehlen die `used`-Einträge in der Liste.
  - Eine Spell-ID liefert die Trainer-Liste nicht (`GetTrainerServiceItemLink` = nil). Zuordnung über Name und Rang.
  - **Der Tooltip der Zeile schon** (Erhebung, 16.10.2026): `C_TooltipInfo.GetTrainerService(i).id` und `GameTooltip:SetTrainerService(i)` + `:GetSpell()` nennen beide die Zauber-ID des **Pet-Rangs**, gleich wie im Zauberbuch des Pets (Beißen 3 = 17256, Natürliche Rüstung 3 = 24550, Sturmangriff 3 = 26178) – in der Wildtierausbildung wie beim Tierausbilder.
  - **Tierausbilder in der Stadt** (Trainer-Fenster mit NPC): Er bietet Knurren, Große Ausdauer, Natürliche Rüstung und die fünf Widerstände an, alle Ränge bis 60. Die vierte Rückgabe ist dort die **Jägerstufe** (0 = schon gelernt), `GetTrainerServiceCost` der Preis in Kupfer. Direkt nach dem Öffnen fehlt auch hier der Rangtext; nach `TRAINER_UPDATE` ist er da.
  - **Fehler im Client** (vom Nutzer gesehen, 16.10.2026): Beim ersten Öffnen je Sitzung zeigt der Tierausbilder alle Ränge, als wäre keiner gelernt; erst ab dem zweiten Öffnen steht „Bereits gelernt“ dran. Die Erhebung nimmt vom Tierausbilder keinen Status und überschreibt die Jägerstufe nicht mit 0 – das erste Öffnen liefert so sogar die Stufen der schon gelernten Ränge.  - Beim Lernen kommt `CHAT_MSG_SYSTEM` „Euer Begleiter hat den neuen Zauber 'Knurren (Rang 3)' erlernt.“ und `SPELLS_CHANGED`.
  - **Gespinst Rang 1 und 2 kosten nichts** (im Spiel gesehen, 24.12.2026, Frage aus #4): In der Wildtierausbildung einer Spinne steht bei beiden Rängen keine TP-Zahl, genau wie bei Knurren; `GetTrainerServiceCost` liefert dafür 0. Bei Rang 2 war „Ausbilden“ mit 0 Ausbildungspunkten klickbar, bei Großer Ausdauer Rang 1 (5 TP) nicht. Ein mitgebrachter Rang erklärt die 0 nicht: Auch eine Spinne, die laut Zauberbuch nur Beißen 3 mitbrachte (569, 19.11.2026), zeigte Rang 1 mit 0. In den Daten bleibt der Preis vorerst leer, weil eine 0 zwei Familien braucht und Gespinst nur Spinnen lernen.
  - **Wildes Verwunden Rang 1 und Sehnenriss Rang 1 kosten ebenfalls nichts** (Maintainer, 01.01.2027): Bei einem Raptor mit 0 Ausbildungspunkten steht bei Wildes Verwunden keine TP-Zahl, wie bei Knurren. Sehnenriss ließ sich einer Hyäne mit 0 Punkten beibringen.
  - **Vermutung, nicht belegt:** Weitere Fähigkeiten, die nur eine Familie lernt, kosten ebenfalls nichts. Für alle gilt das nicht: Sturmangriff, Wutgeheul, Demoralisierendes Kreischen, Panzerschild, Schleichen und Tanz des Täuschers zeigen in den Lesungen Preise. Bisher nur mit 0 gelesen: Prankenhieb, Meins! und Staubwolke; ihre Zauber-IDs liegen wie die von Gespinst zwischen 1264494 und 1265904. Zerstückeln liegt auch dort, eine einzelne fremde Lesung zeigt aber 1 TP.
- **Ein Pet kann mehr als vier aktive Fähigkeiten haben** (Maintainer, 01.01.2027, #347): Ein Raptor mit Knurren 2, Wildes Verwunden 1, Beißen 1 und Klaue 1 lernte Ducken 1 als fünfte; im Zauberbuch stehen alle fünf. Die Grenze von vier aus Classic gilt hier also nicht. Ob es weiter oben eine gibt, ist nicht geprüft.
- **Folge für Inkrement 6:** Lernstand = alle Einträge des Ausbildungsfensters (jeder Status heißt: der Jäger kennt den Rang), gesammelt über die Zeit, weil das Fenster nur die Familie des aktiven Pets zeigt. Dazu `IsSpellKnown(id, true)` für das, was das aktive Pet kann – **das war falsch, siehe nächster Punkt.**
- **Das Pet kann einen Rang früher als der Jäger** (im Spiel beobachtet, 13.10.2026): Ein frisch gezähmtes Tier beherrscht seinen Rang sofort, `IsSpellKnown(id, true)` meldet ihn also. Der Jäger lernt ihn erst, nachdem das Tier ihn einige Male eingesetzt hat; dann kommt `CHAT_MSG_SYSTEM` „Ihr habt einen neuen Zauber erlernt: [Wildes Verwunden].“ mit Zauber-Link, und ab da steht der Rang in der Wildtierausbildung. `IsSpellKnown` ist deshalb seit 0.2.1 keine Quelle für den Lernstand mehr. Vor der Lernmeldung steht der Rang nicht in der Wildtierausbildung (im Spiel bestätigt, 13.10.2026, Beißen Rang 4).
- **Der Jäger lernt einen Rang auch weit unter dessen Pet-Stufe** (im Spiel beobachtet, 25.12.2026, #310): Ein auf Stufe 15 gezähmter Savannenpatriarch (3241) bringt Ducken 4 mit, das sich erst einem Pet ab Stufe 35 beibringen lässt. Die Lernmeldung kam trotzdem, und das Addon trug „Ducken (Rang 4)“ in den Lernstand ein. Die Pet-Stufe begrenzt also nur das Ausbilden, nicht das Lernen; was man schon erreichen kann, hängt allein von der Stufe des Tiers ab.
- **Die Lernmeldung trägt nicht die ID des Rangs** (im Spiel geprüft, 14.10.2026). Roh: `Ihr habt einen neuen Zauber erlernt: |cff71d5ff|Hspell:26185:0|h[Sturmangriff]|h|r.` – in den Daten ist Sturmangriff Rang 3 die 26178. Der Jäger lernt also einen eigenen Zauber mit eigener ID; der Rang steht weder im Text noch im Link. Die Meldung kommt als `CHAT_MSG_SYSTEM`, war im offenen Kampf lesbar (kein geheimer Wert) und passt auf `ERR_LEARN_SPELL_S` („Ihr habt einen neuen Zauber erlernt: %s.“). `LEARNED_SPELL_IN_SKILL_LINE` kam dabei nicht. Seit 0.2.1 ordnet das Addon über den Namen im Link und den Rang des aktiven Pets zu.
- **Manche Lernmeldungen tragen den Rang im Namen** (im Spiel gesehen, 10.11.2026, #152). Roh: `Ihr habt einen neuen Zauber erlernt: …|Hspell:1264745:0|h[Zwicken (Rang 1)]|h…` – in den Daten ist Zwicken Rang 1 die 1264735. Auch hier also die ID des Jägers, aber der Rang steht als „(Rang 1)“ im Namen. Ebenso beim Tierausbilder in der Stadt (Protokoll vom 12.11.2026): „[Große Ausdauer (Rang 1)]“ (4195), „[Natürliche Rüstung (Rang 3)]“ (24557). Ohne Rang kamen dagegen Sturmangriff, Beißen, Ducken, Klaue, Skorpidgift und Zerstückeln beim Abschauen (bis 13.11.2026). Wann der Client den Rang anhängt, ist offen; es hängt nicht daran, ob die Fähigkeit neu in Forever ist (Zwicken mit, Zerstückeln ohne). Seit #152 entscheidet die Zahl, wenn eine da ist.
- **Der Untertitel des Jägerzaubers nennt den Rang** (Probe des Maintainers per Makro, 27.12.2026): Nach `C_Spell.RequestLoadSpellData(id)` und 2 Sekunden Warten liefert `C_Spell.GetSpellSubtext` für 26185 (Sturmangriff) „Rang 3“ und für 1264745 (Zwicken) „Rang 1“, für den Pet-Rang 17256 (Beißen) zur Kontrolle „Rang 3“. Der Rang ließe sich also aus der ID im Link bestimmen, auch ohne Pet und ohne Zahl im Namen. Das Addon nutzt das nicht: In den Lernprotokollen des Maintainers (18. bis 26.12.2026) wurden alle 13 Meldungen zu Pet-Fähigkeiten ohne Rang im Namen über das aktive Pet erkannt.
- **Ungeprüft:** was die Meldung trägt, wenn man beim Tierausbilder in der Stadt lernt. Vermutlich ebenfalls eine jägerseitige ID; dann erkennt das Addon den Rang erst beim nächsten Öffnen der Wildtierausbildung.

## Angriffstempo (Probe, 16.10.2026)

- Ein abweichendes Tempo ist eine **passive Fähigkeit im Zauberbuch** des Pets, mit Namen und Zauber-ID: Halbwüchsiger Schneeleopard (1199, 1,5 s) → „Schnellerer Angriff III“ (1263102), Junger Waldbär (822, 2,5 s) → „Langsamerer Angriff II“ (1263113). Die römische Ziffer gehört zum Namen; Untertitel „Passiv“, kein Rang. Normales Tempo (2,0 s, Eisklauenbär 1196) hat keine.
- `UnitAttackSpeed(unit)` beim wilden Tier (angevisiert, außerhalb des Kampfs) liefert dasselbe Tempo wie nach dem Zähmen, in allen drei Fällen.
- **Buffs des Jägers verfälschen das gemessene Tempo des Pets** (13.11.2026, #189): Unter „Segen des Kriegshäuptlings“ (+15 % Angriffsgeschwindigkeit) liefert `UnitAttackSpeed("pet")` **1,739 s** statt 2,0 s. Das Pet trägt dabei **keine** Aura; der Buff des Charakters wirkt unsichtbar. Ohne Buff neu gezähmt: 2,0 s. Fremde Zähmungen zeigten auch 1,2 s ohne Tempo-Zauber, dort wirkte wohl mehr zusammen. Gemessene Werte taugen deshalb nicht für das angeborene Tempo; maßgeblich ist das Zauberbuch.
- **Die Beschreibung des Tempo-Zaubers nennt den Wert** (13.11.2026, #189): `C_Spell.GetSpellDescription(1263100)` („Schnellerer Angriff II“) ergibt „Erhöht das Angriffstempo um 25%.“, also 2,0 s ÷ 1,25 = 1,6 s. Bekannte Tempo-Zauber: I 1263099 (1,7 s), II 1263100 (1,6 s), III 1263102 (1,5 s), IV 1263104 (1,4 s), V 1263107 (1,3 s), Langsamerer Angriff II 1263113 (2,5 s).

## Kampf (Probe, 16.10.2026)

- Bei `PLAYER_REGEN_DISABLED` (Kampfbeginn) ist das Ziel noch lesbar, nicht geheim: GUID, NPC-ID, `UnitIsDead`, `CheckInteractDistance`. Drei Kämpfe gegen den Großen Fleischreißer (154) in Westfall.
- Bei `PLAYER_REGEN_ENABLED` (Kampfende) war das tote Tier nicht mehr im Ziel; daraus lässt sich nichts lesen.
- Folge: Ein Kampf bringt für das Entdecken nichts, was die Sichtung nicht schon liefert. Jäger beginnen meist aus der Ferne (kein Fundort), und ein vorher nahes Ziel hat die Sichtung schon erfasst. Kampf wird nicht eigens behandelt (Entscheidung des Nutzers).

## Spur und Fernsicht (Spur-Probe `/fhp spur`, 16.10.2026, Build 70425)

- **„Wildtiere aufspüren“** ist Zauber 1494 (Icon 132328, die Pfoten) und eine Aura des Spielers (`C_UnitAuras.GetPlayerAuraBySpellID(1494)`).
- **„Augen des Wildtiers“** ist Kanalzauber 1002, **„Adlerauge“** Kanalzauber 6197; `UnitChannelInfo("player")` nennt Name und ID an 8. Stelle. `UnitIsPossessed("pet")` und `IsPossessBarVisible()` sagen während des Kanals nichts.
- In beiden Fällen reicht die Maus weit: `UPDATE_MOUSEOVER_UNIT` mit Name und Familie auch für Tiere am anderen Ende. `CheckInteractDistance` misst dabei vom Jäger aus (alle `false`) – Fundorte entstehen also ohnehin nicht, das Addon sperrt sie trotzdem (`ns.Possessing`).
- `UnitPosition` liefert für fremde Einheiten und das Pet nichts.
- **Minikarte** (zweite Probe, 16.10.2026): Die Namen der Spur stehen im **GameTooltip mit dem Besitzer `UIParent`** (nicht `Minimap`), alle in Zeile 1, durch Zeilenumbrüche getrennt, gleiche Tiere auch doppelt („Großer Fleischreißer
Großer Fleischreißer“). Lesbar, kein geheimer Wert. Der Client tauscht den Text aus, ohne den Tooltip neu zu zeigen – `OnShow` reicht also nicht, man muss nachsehen, solange die Maus über der Minikarte ist. Dazwischen stehen auch Spieler, Pets und Knöpfe („Vergrößern“).
- **Minikarte, Nachtrag (Probe des Maintainers, 08.12.2026, #257):** Der Text ist inzwischen ein **geheimer Wert**, auch außerhalb des Kampfs und auch ohne Pfeil: `GameTooltipTextLeft1:GetText()` zeigt mit `print` den Namen („Sturzflieger“ in Mulgore), `issecretvalue` sagt `true`, jede Bearbeitung (`gsub`, `#`, `byte`) bricht still ab. Seit wann, ist unbekannt. Ein Pfeil vor dem Namen (▲ höher, ▼ tiefer, keiner: gleiche Ebene) zeigt wie sonst in WoW eine andere Ebene. Folge: Die Witterung ist entfernt (#261); eine eigene Beobachtung durch das Addon (#260) ist am 17.12.2026 verworfen; prüfen lässt es sich mit der Probe oben.
- **Namensplaketten aus der Ferne** (Maintainer, 08.12.2026): Während „Augen des Wildtiers“ zeigt der Client Namensplaketten, während „Adlerauge“ nicht – dort gibt es Fährten nur über Maus und Ziel.

## Ausbilden (Lehrprobe)

- **Öffnen geht:** Ein sicherer Knopf (`SecureActionButtonTemplate`, Typ `spell`, Zauber 5149 „Wildtierausbildung“) wirkt den Zauber, `TRAINER_SHOW` kommt, `ClassTrainerFrame` ist sichtbar.
- **Lehren ist gesperrt:** `BuyTrainerService(index)` löst `ADDON_ACTION_FORBIDDEN` aus, beim eigenen Klick wie im Ein-Klick-Ablauf. Es wurden keine Ausbildungspunkte verbraucht.
- **Schließen wirkt nicht:** `CloseTrainer()` wirft nichts, das Fenster bleibt offen.
- **Vormarkieren geht nicht:** `SelectTrainerService(Zeile)` ändert die Auswahl der API (`GetTrainerSelectionIndex`), das Fenster zeigt aber weiter sein eigenes Feld `ClassTrainerFrame.selectedService`. Setzt das Addon dieses Feld, markiert das Fenster zwar richtig, sein Knopf „Ausbilden“ ist danach aber gesperrt (`ADDON_ACTION_FORBIDDEN: BuyTrainerService()`).
- **Wildtierausbildung neben einem NPC** (#32, Proben im Spiel, 18.10.2026):
  - `UNIT_SPELLCAST_SUCCEEDED` (player, 5149) kommt **nach** `TRAINER_SHOW`, nicht davor. `UNIT_SPELLCAST_SENT` und `_START` kommen für 5149 nicht.
  - Die Wildtierausbildung schließt das Fenster von Händler, Jägerlehrer oder Tierausbilder; nur das Fenster des Stallmeisters bleibt daneben offen. Das `TRAINER_CLOSED` des alten Trainer-Fensters kommt erst nach dem `TRAINER_SHOW` der Wildtierausbildung.
  - Bis dahin ist `UnitExists("npc")` wahr. Ein NPC beim Öffnen sagt also nicht sicher, dass es der Tierausbilder ist.
- **Der Client unterscheidet beide Fenster selbst** (Probe des Maintainers per Makro, 27.12.2026): `C_Trainer.GetTrainerType()` liefert bei offener Wildtierausbildung 3 (`Enum.TrainerType.Pet`), beim Tierausbilder in der Stadt 0 (`General`). Die übrigen Werte heißen `TalentsObsolete` (1) und `Tradeskills` (2). Auch wenn die Wildtierausbildung bei offenem Fenster des Tierausbilders gewirkt wird (der Fall aus #32), kommt 3, per Makro nach dem Öffnen gelesen. Nicht gemessen: der Wert direkt bei `TRAINER_SHOW` und beim Jägerlehrer. Das Addon nutzt die Funktion nicht, es entscheidet über NPC, Zauber 5149 und die Liste (`Core/Known.lua`).
- **Tierausbilder-NPC:** Das Öffnen seines Fensters liefert dem Addon nichts. Was man dort lernt, kommt über die Systemnachricht mit Zauber-Link in den Lernstand.
- **„Überschall“ lässt sich zurzeit nicht lernen** (Befund des Maintainers, 29.12.2026): Fledermäuse bringen die Fähigkeit beim Zähmen mit, der Jäger lernt sie aber nicht von ihnen, anders als alle anderen. Sie steht deshalb nie in der Wildtierausbildung. Vermutlich ein Fehler im Spiel, der behoben wird. Das Addon behandelt sie weiter als lernbar und zeigt die Ränge als fehlend; beobachten, bewusst kein Issue.

## Zähmen (Zähm-Probe `/fhp zaehmen`, 14.10.2026, Build 70374)

Gezähmt wurde ein Großer Fleischreißer (NPC 154) auf Stufe 17.

- **Ablauf:**
  - `UNIT_SPELLCAST_CHANNEL_START` und gleichzeitig `UNIT_SPELLCAST_SUCCEEDED` (player, Zauber 1515) kommen gleich zu Beginn. Zu diesem Zeitpunkt ist das Ziel noch das Tier.
  - Nach 20 s folgt `UNIT_SPELLCAST_CHANNEL_STOP`, 0,1 s später **zweimal** `UNIT_PET` (player), dazu `SPELLS_CHANGED`.
  - Ob das Zähmen gelungen ist, sagt nur das neue Pet; der Stopp des Kanals sagt es nicht. Das Addon nimmt deshalb nur ein Pet, das höchstens 10 s nach dem Stopp kommt (#105).
  - **Abgebrochenes Zähmen** (Zähm-Probe am 05.11.2026, #105, #115): Bricht der Jäger das Zähmen durch Bewegen ab, kommt nur `UNIT_SPELLCAST_CHANNEL_STOP` (hier nach 12,2 s), ohne `UNIT_SPELLCAST_INTERRUPTED` oder `UNIT_SPELLCAST_FAILED`, und danach kein `UNIT_PET`. Dass so ein Abbruch nicht als Zähmung zählt, liegt also allein am Zeitfenster von 10 s nach dem Stopp. Ein gelungenes Zähmen am selben Tag: `CHANNEL_STOP` und `UNIT_PET` gleichzeitig, 20 s nach dem Beginn; das Tempo war beim ersten `UNIT_PET` noch geheim und kam 1 s später.
  - Nicht geprüft: welche Ereignisse ein Zähmen liefert, bei dem das Tier während des Kanals stirbt.
- **Die GUID des Pets trägt nicht die NPC-ID:** Sie lautet `Pet-0-…-165189-…`, auch beim Fleischreißer. Die NPC-ID muss deshalb beim Beginn des Zähmens aus der GUID des Ziels kommen (`Creature-…-154-…`).
- **Zauberbuch:**
  - Beim ersten `UNIT_PET` ist es noch leer: `C_SpellBook.HasPetSpells()` liefert `nil`, und `UnitAttackSpeed("pet")` ist geheim.
  - Beim zweiten `UNIT_PET` ist es vollständig. Fähigkeiten tragen `spellID` und `subName` („Rang 1“); Begleiterbefehle und -haltungen haben `spellID = nil`.
  - **Ausnahme: ein Zauber, den der Client in dieser Sitzung noch nicht gezeigt hat** (18.10.2026, #17, Blitzschlagatem 25008): `subName` ist leer, `C_Spell.GetSpellSubtext` liefert `nil`, `C_Spell.IsSpellDataCached` `false`. Nur ID und Name sind da. Nach `C_Spell.RequestLoadSpellData` kommen die Daten nach; nach `/reload` oder einem Tooltip sind sie im Cache.
  - `IsSpellKnown(id, true)` ist für den mitgebrachten Rang `true`. `ns.PetRanks()` stimmt damit überein.
  - Danach ändert sich nichts mehr (geprüft nach 1, 3 und 6 s).
- **Stufe und Tempo:** `UnitLevel("pet")` ist die Stufe des Tiers (17), `UnitAttackSpeed("pet")` liefert 2 (normal). `GetPetTrainingPoints` gibt es nicht.
- **Ergebnis:**
  - Der Fleischreißer brachte nur Demoralisierendes Kreischen 1 mit.
  - Beißen 3 und Klaue 3, die für dieses Tier vermutet worden waren, fehlten, obwohl Stufe 17 für beide reicht. Beide stehen als „widerlegt“ in `tools/korrekturen.json`.
  - Sturzflug 1 (Pet-Stufe 30) lässt sich auf Stufe 17 weder bestätigen noch widerlegen.

## Begleiter von NPCs (Besitzer-Probe `/fhp besitzer`, 21.10.2026, Build 70450, #90)

Geprüft am Wolf der Grimmhauer (NPC 3939, Begleiter des Jägers der Grimmhauer), an zwei wilden Tieren (Großer Ebenenschreiter, Savannenjägerin) und am Pet eines anderen Jägers.

- **Die Abfragen unterscheiden einen NPC-Begleiter nicht von einem wilden Tier:** `UnitPlayerControlled`, `UnitIsOtherPlayersPet` und `UnitIsCharmed` sind `false`, Kreaturtyp Wildtier, die GUID ist `Creature-…-3939-…` wie bei wilden Tieren.
- **Der Tooltip unterscheidet sie:** `C_TooltipInfo.GetUnit(unit)` liefert beim Begleiter eine Zeile vom Typ `Enum.TooltipDataLineType.UnitOwner` (16) mit „Begleiter von Jäger der Grimmhauer“. Wilde Tiere haben keine solche Zeile. Der Zeilentyp hängt nicht von der Sprache ab.
- **Auch bei Namensplaketten:** Die Zeile kommt für `nameplateN` genauso wie für Ziel und Maus. Der versteckte Tooltip (`SetUnit`) zeigt dieselben Zeilen, nur ohne Typ.
- **Vorlagen:** Der Text der Zeile folgt `UNITNAME_SUMMON_TITLE1` („Begleiter von %s“); `UNITNAME_TITLE_*` gibt es in Forever nicht. Der Zeilentyp reicht fast immer; Ausnahmen mit Typ 0 stehen unten („Besitzerzeile ohne Typ“) und kommen in die Sperrliste.
- **Pet eines Spielers:** GUID `Pet-…`, `UnitPlayerControlled` = `true`, dieselbe Zeile vom Typ 16. Es wird schon über `UnitPlayerControlled` ausgeschlossen.
- **Zähmen eines NPC-Begleiters:** `UI_ERROR_MESSAGE` mit der Fehler-ID **306** und „Kreatur wird bereits kontrolliert..“; keine Konstante in `_G` hat genau diesen Text, und `UNIT_SPELLCAST_FAILED` kommt dabei nicht. Das Ziel ist in dem Moment noch das Tier. Beim Pet eines Spielers kommt dagegen `UNIT_SPELLCAST_FAILED` (1515) und `UI_ERROR_MESSAGE` 57 „Ungültiges Ziel“ (`SPELL_FAILED_BAD_TARGETS`).
- **Besitzerzeile ohne Typ** (zweite Besitzer-Probe, 21.11.2026, Build 71037, #225): Raylann (NPC 256518, Katze, Karte 2521) ist ein Begleiter, der mit seinem Besitzer im Level steigt. Er hat eine Creature-GUID und den Kreaturtyp Wildtier. `UnitPlayerControlled`, `UnitIsOtherPlayersPet` und `UnitIsCharmed` sind `false`, die Reaktion ist freundlich (5), `UnitCanAttack` ist `false`.
  - Die Zeile „Begleiter von …“ kommt schon beim ersten Blick, aber mit dem **Typ 0** statt 16. Deshalb erkennt `ns.HasOwner` sie nicht, und das Tier kam bei drei Meldern als wildes Tier in die Daten.
  - In derselben Probe hat die Zeile beim Pet eines Spielers (`Pet-…`) wie erwartet den Typ 16.
  - Auch „Stufe 6“ kommt als Typ 0, obwohl es `UnitLevel` (47) gibt: Forever belegt die Zeilentypen nicht vollständig.
  - Zähmen scheitert mit `UI_ERROR_MESSAGE` 57 „Ungültiges Ziel“, wie beim Pet eines Spielers.
  - Behoben über die Sperrliste, ohne Codeänderung (Entscheidung des Maintainers). Eine Erkennung am Text der Vorlagen `UNITNAME_SUMMON_TITLE*` ist zurückgestellt, bis sich solche Fälle häufen.
- **Nicht angreifbare Tiere** (29.11.2026, #229): Reittiere beim Reitlehrer (NPC 267304, 267305, 267306, Karte 2521) haben eine Familie und kamen als wilde Tiere in die Daten; ihre Namen sind grün (freundlich). Ihr Wert von `UnitCanAttack` ist nicht ausgelesen; mit der Prüfung darauf und der Sperrliste bekommen sie im Spiel keine Zeilen mehr. Gemessen ist `UnitCanAttack` = `false` bei Raylann. Der Schattenwindkreischer (NPC 256108, #227) ist feindlich und ließ sich im Spiel ebenfalls nicht angreifen, ein Wert fehlt. Ein freundliches Tier, das sich zähmen lässt, ist nicht bekannt.

## Wildtierkunde (Probe des Maintainers per Makro, 16.12.2026, #183)

- **Keine Fähigkeiten, auch nicht verborgen:** Nach Wildtierkunde (1462) zeigt der Tooltip des Tiers „Zähmbar“, „Spezialisierung: …“ und „Ernährung: …“ (Zeilentyp 0), mehr nicht. `C_TooltipInfo.GetUnit("target")` liefert genau diese Zeilen, jede nur mit `leftColor`, `type` und `leftText` (die erste dazu `unitToken`), oben nur `dataInstanceID`, `type`, `guid` und `healthGUID`; keine `args`. Draußen ist alles lesbar. Als Datenquelle für Lehrtiere taugt Wildtierkunde damit nicht, auch nicht in Instanzen (dort sind Tooltip-Zeilen und NPC-ID ohnehin geheim, siehe [Instanzen](#instanzen-instanz-probe-25-und-30112026-addon-140-223)).
- **Aura am Ziel:** Wildtierkunde legt eine Aura auf das Tier: `C_UnitAuras.GetAuraDataByIndex("target", i, "HARMFUL")` mit `spellId` 1462, Name „Wildtierkunde“, `sourceUnit` „player“, draußen lesbar. Sie belegt, auf welches Tier man sie gewirkt hat. **Bei einem freundlichen Tier steht sie unter `"HELPFUL"`** statt unter `"HARMFUL"` (Maintainer, 25.12.2026, #306: Reittier beim Reitlehrer, NPC 267304; `sourceUnit` auch hier „player“). Wer nur unter den schädlichen Auren sucht, übersieht sie dort.
- **„Nicht zähmbar“** (Maintainer, 22.12.2026, #306): Bei einem Tier, das man nicht zähmen kann, steht an derselben Stelle in Rot „Nicht zähmbar“, die Zeile fehlt also nicht. Bei zähmbaren steht dort „Zähmbar“ in Grün. Geprüft an den sechs Reittieren der Weitschreiter (NPC 265760–265762 und 267304–267306, freundlich, Stufe 60 und 1; mit Spezialisierung und Ernährung) und an Himmelshüpfer und Flatterfliege (Wildtier, Stufe 8 und 9; ohne diese beiden Zeilen). Gegenprobe: Störrischer Windschreiter (Stufe 8), „Zähmbar“.
- **Auch verwandelte Druiden** (Maintainer, 23.12.2026, #306): Wildtierkunde wirkt auch auf einen Spieler, der als Druide in Tiergestalt ist. Sein Tooltip zeigt dann ebenfalls „Nicht zähmbar“ in Rot. Die Zeile allein belegt also nicht, dass das Ziel ein Tier der Spielwelt ist; Spieler vorher ausschließen (`UnitIsPlayer`, wie in `ns.WildBeast`).
- **„Zähmbar“ auch bei Tieren mit Besitzer** (Maintainer, 23.12.2026, #306), beim Pet eines anderen Jägers und beim Begleiter eines NPCs (Wolf der Grimmhauer, NPC 3939, Stufe 7): Der Tooltip nennt den Besitzer („Begleiter von …“) und trotzdem „Zähmbar“ in Grün, mit Spezialisierung und Ernährung. Zähmen lassen sich beide nicht. „Zähmbar“ sagt also nicht, dass man genau dieses Tier zähmen kann; bei einer Einheit mit Besitzer zählt die Zeile nicht.
- **Die Stufe des Jägers spielt keine Rolle** (Maintainer, 23.12.2026, #306): Ein wildes Tier über der eigenen Stufe (Skorpidjäger, NPC 5422, Stufe 41) zeigt „Zähmbar“ in Grün, mit Spezialisierung und Ernährung, genau wie eines auf oder unter der eigenen Stufe.
- **Konstanten für beide Texte** (Maintainer, 24.12.2026, #306): `TAMEABLE` („Zähmbar“) und `NOT_TAMEABLE` („Nicht zähmbar“), per Makro in `_G` gefunden, im deutschen Client. Damit lässt sich die Zeile in jeder Client-Sprache erkennen, ohne eigene Wörter.
- **„Zähmbar“** steht nur hier; der Tooltip zur NPC-ID nennt es nicht (siehe Instanzen, Tooltip zur NPC-ID).

## Addon-Nachrichten (Selbsttest `/fhp teilen test`, 14.10.2026 in der Beta, 10.11.2026 live)

- **Senden geht:** `C_ChatInfo.SendAddonMessage` liefert über Gilde, den eigenen Kanal (`JoinTemporaryChannel`) und Flüstern an sich selbst `0` (Erfolg). `RegisterAddonMessagePrefix` wirkt, und `IsAddonMessagePrefixRegistered` meldet `true`.
- **Eigene Nachrichten kommen zurück:** In der Beta über alle drei Wege fast sofort als `CHAT_MSG_ADDON`.
- **Live ist der eigene Kanal für Addon-Nachrichten gesperrt** (10.11.2026, Addon 1.1.0, #153): `SendAddonMessage(…, "CHANNEL", Nummer)` liefert weiter `0`, der Charakter ist im Kanal, aber der Server antwortet mit „[Nr. FHPetsNet] Dieser Vorgang ist in diesem Kanal nicht erlaubt.“, und nichts kommt zurück, auch bei anderen nicht. Sichtbar ist die Meldung nur, wenn der Kanal in einem Chatfenster steht. Gilde und Flüstern kommen weiter zurück. `0` heißt also nur: Der Client hat die Nachricht angenommen.
- **`YELL` geht nicht** (10.11.2026, #153): `SendAddonMessage(…, "YELL")` liefert `4` (nach `Enum.SendAddonMessageResult` vermutlich `InvalidChatType`), die Nachricht kommt nicht zurück. Andere Addons sehen `YELL` für Classic-Clients als Ersatz für den Kanal vor; der Forever-Client nimmt es nicht an. Es bleiben Gilde, Gruppe bzw. Schlachtzug und Flüstern; Klartext in einen Kanal (`SendChatMessage`) geht nur direkt bei einem Klick des Spielers, nicht aus einem Timer.
- **Meldung des Servers zum Kanal** (11.11.2026, Selbsttest mit #158): Beim Beitritt kommt `CHAT_MSG_CHANNEL_NOTICE` mit `YOU_CHANGED` (nach 0,3 s), auf die Addon-Nachricht im Kanal `NOT_ALLOWED_IN_CHANNEL` (nach 6,3 s) – das ist „Dieser Vorgang ist in diesem Kanal nicht erlaubt.“. Kommt das nicht mehr, ist der Kanal wieder offen.
- **Auch nicht bei einem Tastendruck** (10.11.2026, Probe zu #154/#158): Selbst getippt (`/run`, also mit Hardware-Ereignis) liefert `YELL` weiter `4`, und im eigenen Kanal kommt weiter „Dieser Vorgang ist in diesem Kanal nicht erlaubt.“ (Ergebnis `0`). Die Sperre für `SAY`/`YELL` und öffentliche Kanäle ohne Tastendruck, die seit 2019 für `SendChatMessage` gilt, erklärt das also nicht: Der Client nimmt `YELL` für Addon-Nachrichten gar nicht an, und der Server sperrt den Kanal.
- **Wer-Liste** (10.11.2026, Probe zu #154): `C_FriendList.SendWho('c-"Jäger"')` geht aus `/run` ohne Fehlermeldung; das Wer-Fenster öffnet sich. `GetNumWhoResults()` lieferte `50 50` (die Liste ist bei 50 gedeckelt). `GetWhoInfo(i)` liefert eine Tabelle mit `fullName` („Vorname Nachname“, mit Leerzeichen, auch mit Umlaut), `filename` (`HUNTER`, unabhängig von der Sprache), `classStr`, `raceStr`, `level`, `area`, `fullGuildName` und `gender`. Zwei Suchen kurz hintereinander bremst der Client mit „Ihr müsst 1 Sek. warten, bis Ihr /wer erneut verwenden könnt.“; direkt nach der Suche ist die Liste leer (`0 0`), die Ergebnisse kommen erst mit `WHO_LIST_UPDATE`.
- **Flüstern an Fremde:** `SendAddonMessage(…, "WHISPER", fullName)` an einen Jäger aus der Wer-Liste liefert `0`, ohne Systemmeldung – der Name aus der Liste taugt als Ziel. Ob ein Flüstern an die andere Fraktion abgelehnt wird, ist ungeprüft.
- **Namen in Forever: „Vorname Nachname“.** Als Absender steht `Grimmbart Hesingway`, mit Leerzeichen und ohne Realm. `UnitFullName("player")` liefert die beiden Teile getrennt (`Grimmbart`, `Hesingway`). Ein Vergleich mit „Name-Realm“ schlägt deshalb fehl. Das Addon vergleicht ohne Leerzeichen und Bindestriche, immer den vollen Namen. Geflüstert wird an genau den Namen, den der Client als Absender nennt. An `Grimmbart-Hesingway` kam das Flüstern ebenfalls an.

## Eigener Kanal als Treffpunkt (Kanal-Probe, 01. und 02.12.2026, #238)

Gemessen wurde mit einem Wegwerf-Addon, das nur lokal lag: zu zweit mit den eigenen Charakteren (Darnassus, Sturmwind, Brachland), allein mit zwei neuen Charakteren (Dun Morogh, Eisenschmiede). Beigetreten ist es mit `JoinTemporaryChannel`, wie das Addon es täte; es hat nie in den Kanal gesendet.

| Frage | Befund |
| --- | --- |
| Beitritt eines anderen | `CHAT_MSG_CHANNEL_JOIN` mit Name („Vorname Nachname“), GUID und Grundname des Kanals, **auch wenn der Kanal in keinem Chatfenster steht**; nichts geheim. Der eigene Beitritt kommt nicht als `CHANNEL_JOIN`, nur als `CHAT_MSG_CHANNEL_NOTICE` `YOU_CHANGED` (nach rund 0,2 s) |
| Anwesende | Beim eigenen Beitritt meldet der Client die Anwesenden als `CHANNEL_JOIN`, im selben Augenblick wie `YOU_CHANGED` (dreimal mit einem Anwesenden gemessen) |
| Austritt, `/reload`, Login | Austritt und Ausloggen kommen als `CHAT_MSG_CHANNEL_LEAVE` mit Name. `/reload` des anderen meldet nichts. Das Einloggen eines mit `/join` beigetretenen Spielers kommt von selbst als Beitritt, auf einer Flugreise erst nach der Landung |
| Name als Ziel | Flüstern an den gemeldeten Namen liefert `0` ohne „Spieler nicht gefunden“, an einen erfundenen Namen kommt die Meldung. Die Ankunft ist nicht gemessen |
| Besitzer | Verlässt der Besitzer den Kanal, wird ein Anwesender neuer Besitzer |
| Mitgliederliste | `ListChannelByName` geht bei Tastendruck und aus einem Timer, ohne Sperre; die Liste erscheint im Chat, auch bei verborgenem Kanal |
| Chatfenster | Ein Beitritt über `JoinTemporaryChannel` steht in keinem Chatfenster |
| Standardkanäle erkennen | `C_ChatInfo.GetChannelInfoFromIdentifier`: Standardkanäle haben `zoneChannelID` über 0 (*Allgemein* 1, *Handel* 2, *LokaleVerteidigung* 22, *Handel (lokal)* 46) und `channelType` 1. Ein eigener Kanal hat `zoneChannelID` 0, `channelType` 0 oder 3. `EnumerateServerChannels` nennt nur die Standardkanäle |
| Plätze außerhalb einer Stadt | *Handel* (2) und *Handel (lokal)* (4) fehlen, ihre Plätze bleiben aber reserviert (`GetChannelList` nennt sie als „aus“), **auch bei einem neuen Charakter, der noch nie in einer Stadt war**. In der Stadt kommen beide nach rund 1 bis 4 s zurück |
| Platz des eigenen Kanals | immer der erste freie hinter allen belegten und reservierten Plätzen; er hat nie den Platz eines Standardkanals genommen. Ein neuer Charakter hatte bis zum ersten Aus- und Einloggen zusätzlich einen reservierten Platz 5 (kein Kanal des Servers, Name nicht mitgeschrieben); der Kanal kam dann auf 6 |
| Intro | Während des Intros gibt es keine Plätze. Nach dem Ende (angesehen oder abgebrochen) sind alle in höchstens 1 s da und verschieben sich danach nicht mehr |
| Verschieben | `C_ChatInfo.SwapChatChannelsByChannelIndex` auf einen leeren Platz: ohne Fehler, ohne Wirkung |
| Haltbarkeit | Ein mit `JoinTemporaryChannel` betretener Kanal übersteht `/reload`, aber kein Aus- und Einloggen; der Platz kann sich beim neuen Beitritt ändern. Ein mit `/join` betretener Kanal übersteht beides |
| Passwort | Beitritt zu einem Kanal mit Passwort: `CHANNEL_PASSWORD_REQUEST` und `CHANNEL_NOTICE` `WRONG_PASSWORD`; **das Fenster `CHAT_CHANNEL_PASSWORD` geht immer auf**, auch mit einem mitgegebenen (falschen) Passwort. Der Kanal bekommt keinen Platz |

Nicht gemessen: ob bei vielen Anwesenden alle als Beitritt kommen, die Ankunft des Flüsterns, ein sehr voller Kanal.

### Voller Kanal (#249, 05.12.2026)

Nach Release 1.5.0, gemessen vom Maintainer im Betrieb (Verlauf `shareLog`) und mit einem Empfänger per `/run` ohne Addon-Code:

| Frage | Befund |
| --- | --- |
| Beitritte im vollen Kanal | Bei rund 75 bis 79 Mitgliedern kommt **kein** `CHAT_MSG_CHANNEL_JOIN`, `…_LEAVE` oder `…_NOTICE_USER` mehr, weder die Anwesenden beim eigenen Beitritt noch spätere Beitritte, über mehrere Minuten. Am Nachmittag (6 Anwesende) kamen sie noch, irgendwann zwischen etwa 16 und 20 Uhr hörten sie ganz auf. Ob der Server ab einer Größe schweigt oder jemand die Ansagen abgeschaltet hat, ist offen |
| Mitgliederliste | `/chatlist` (wie `ListChannelByName`) bringt die Liste als `CHAT_MSG_CHANNEL_LIST`, auch bei verborgenem Kanal; mal am Stück (75 Namen), mal in Teilen (74 und 5 Namen), vermutlich nach einer Grenze in Zeichen |
| Erste Anforderung | Das erste `/chatlist` brachte manchmal nichts, das zweite sofort die Liste |

Test von #249 (05.12.2026, Hauptcharakter, Addon liest die Liste selbst):

| Frage | Befund |
| --- | --- |
| Anforderung aus dem Addon | `ListChannelByName` 6 s nach dem Beitritt: die erste ohne Antwort, die zweite brachte die Liste (74 Namen in 2 Teilen) |
| Verbergen | Ein Filter auf `CHAT_MSG_CHANNEL_LIST` (`ChatFrame_AddMessageEventFilter`) hält die Liste aus dem Chat; `/chatlist` von Hand zeigt sie weiter |
| Namen in der Liste | durch Kommas getrennt, als Ziel fürs Flüstern brauchbar: 30 gegrüßt, 19 antworteten. Ob Besitzer oder Moderatoren ein Zeichen tragen, ist nicht gesehen; das Addon entfernt `*` und `@` vorsorglich |
| Flüstern in Menge | In 30 Minuten 661 Nachrichten gesendet und 766 empfangen, 19 Gespräche, keine Drosselung, keine Fehler |

## Karte und Einstellungen

- **Erkundete Gebiete:** `C_MapExplorationInfo.GetExploredMapTextures(uiMapID)` liefert die aufgedeckten Kartenteile – auch für Zonen, in denen der Charakter gerade nicht steht. Das Addon nutzt nur das; eine fremde Overlay-Tabelle, wie Karten-Aufdecker sie mitbringen, kommt aus Lizenzgründen nicht in Frage.
- **Einstellungsseite:** Die moderne `Settings`-API (`RegisterAddOnSetting` mit Variablentabelle) funktioniert im Forever-Client.
- **Keine Rahmen oder Funktionen der Einstellungsliste anfassen** (18.10.2026, #5): Die Liste verwendet ihre Rahmen für alle Seiten der Spieloptionen wieder. Seit 0.7.0 war das Logo eine Überschrift des Clients mit ersetztem `InitFrame` und `GetExtent`; damit richtete Code des Addons Rahmen ein, die sich alle Seiten teilen. Nachdem die Addon-Seite offen war, meldete der Client beim Scrollen auf *Kontakte* „Forever-Hunter-Pets wurde geblockt“ (Taint) – ohne vorheriges Öffnen der Addon-Seite nicht. Ein zusätzlicher `hooksecurefunc(frame, "Init", …)` und ein Kind-Rahmen mit `OnUpdate` änderten daran nichts. Sauberer Weg: eigene XML-Vorlage, die von der Vorlage des Clients erbt, und `Settings.CreateElementInitializer` – eigener Pool, kein Addon-Code beim Aufbau der Liste. Ob das reicht, zeigt der Test zu #5.
- **Zone → Karte:** Fehlt eine Zone in `ZONE_MAP`, findet das Addon die Karte über den Zonennamen (`C_Map.GetAreaInfo` gegen `C_Map.GetMapInfo`); `/fhp zones` listet, was übrig bleibt.

## Geheime Werte

In Kampf und Instanzen liefert die API „secret values“, die schon beim Vergleichen einen Fehler werfen. Nur `issecretvalue()` ist ein sicherer Test. Auslesen also nur außerhalb des Kampfs und durch `ns.clean()`.

## Instanzen (Instanz-Probe, 25. und 30.11.2026, Addon 1.4.0, #223)

Gemessen wurde mit einem Entwicklerbefehl, den es nur im Branch von #223 gab (nicht gemergt): zur Kontrolle in der offenen Welt und vor dem Portal der Höhlen des Wehklagens, dann in den Höhlen selbst (Instanz-ID 43), dort nur in einer Gruppe, mit und ohne Kampf. Die Messung wurde danach abgebrochen: Ein zweiter Dungeon, ein Schlachtzug und eine Instanz ohne Gruppe sind nicht gemessen.

| Wert | offene Welt | in der Instanz, auch ohne Kampf |
| --- | --- | --- |
| `UnitGUID` (NPC-ID), `UnitName`, `UnitCreatureFamily`, `UnitCreatureType` (Ziel, Maus, Namensplakette) | lesbar | **geheim** |
| Tooltip-Zeilen (`C_TooltipInfo.GetUnit`, versteckter Tooltip) | lesbar | **geheim**, alle; lesbar bleibt nur der Zeilentyp |
| `UnitLevel`, `UnitClassification`, `UnitIsPlayer`, `UnitPlayerControlled`, `UnitIsOtherPlayersPet`, `UnitIsBossMob`, `CheckInteractDistance` | lesbar | lesbar |
| `IsInInstance`, `GetInstanceInfo` (Name, Typ, Instanz-ID), Zonennamen, `InCombatLockdown` | lesbar | lesbar |
| `C_Map.GetBestMapForUnit`, Position | lesbar | fehlt (`UnitPosition` nennt nur die Instanz-ID) |
| Addon-Nachrichten: Flüstern an sich selbst, Gruppe | kommen an | kommen an (Gilde, Flüstern an andere, Schlachtzug nicht gemessen) |

- **Folge:** Ein Tier lässt sich in der Instanz weder an der NPC-ID noch am Namen erkennen. Ein geheimer Wert lässt sich nicht vergleichen und nicht nachschlagen.
- **Zähmen (aus dem Code, im Spiel nicht versucht):** `Core/Observe.lua` nimmt die NPC-ID beim Zauberbeginn aus der GUID des Ziels. Ist sie geheim, wird die Zähmung nicht aufgezeichnet.
- **Keine Dungeonkarten:** Unter den Karten-IDs 1–4000 hat keine den `mapType` 4 (30.11.2026).
- **Eingangsbereich vor dem Portal:** Er gilt als offene Welt auf der Kontinentkarte (1414, Kalimdor), alles ist lesbar.
- **Herkunft des Pets (Stall-Probe, 09.12.2026, #231):** `C_StableInfo.GetActivePetList()` nennt je aktivem Pet `creatureID`, und das ist die NPC-ID des gezähmten Tiers: In der offenen Welt kam für ein am 06.12.2026 gezähmtes und umbenanntes Pet 259388, dieselbe NPC-ID wie in der aufgezeichneten Zähmung (Nebelmähne, Bär, Stufe 13). Der Name des Pets taugt dafür nicht: Beim Zähmen heißt es nach seiner Familie, später wie umbenannt. **Auch in einer Instanz lesbar:** Im Flammenschlund (Orgrimmar) kam am selben Tag dieselbe Ausgabe, außerhalb des Kampfs. **Auch in einer Gruppe und im Kampf (12.12.2026):** Im Ragefireabgrund waren Liste und `creatureID` in einer Gruppe lesbar, außerhalb des Kampfs und mitten im Kampf (beide Male 3100, der Alte scheckige Eber, der als Pet dabei war). Nicht gemessen: ein Zähmen in der Instanz in einer Gruppe, also ob dort auch die Ereignisse des eigenen Zähmzaubers lesbar sind. **Gegenprobe (10.12.2026):** Bei 7 Zähmungen in der offenen Welt (6 Tierarten aus 4 Familien: Bär, Wolf, Spinne, Katze) war die `creatureID` des neuen Pets jedes Mal die NPC-ID vom Ziel. Die GUID des Pets (`UnitGUID("pet")`, `Pet-…`) taugt dafür nicht: Ihre ID war immer 165189. Den Skin nennt `displayID` (etwa 3809 → 820); dieselbe Tierart hatte bei zwei Zähmungen dieselbe.
- **Name einer Instanz von draußen (10.12.2026, #231):** `GetRealZoneText(<Instanz-ID>)` nennt den Namen einer Instanz auch in der offenen Welt, ohne dass man drin war: für 43 „Höhlen des Wehklagens“, für 389 „Ragefireabgrund“ (so steht es im deutschen Client, halb übersetzt). Ein Name in den Daten ist damit nicht nötig. Nicht gemessen: ein englischer Client, ein Schlachtzug. Den Typ (Dungeon, Schlachtzug) nennt nur `GetInstanceInfo()` in der Instanz.
- **Name eines Tiers zur NPC-ID (Probe des Maintainers, 10.12.2026, #231):** `C_TooltipInfo.GetHyperlink("unit:Creature-0-0-0-0-<NPC-ID>-0000000000")` liefert in der ersten Zeile (`lines[1].leftText`) den Namen, sobald der Client das Tier kennt: draußen lesbar (3637 „Deviatwächter“), in der Instanz geheim (`issecretvalue` = true; `print` zeigt ihn trotzdem, weil das Spiel geheime Werte selbst darstellt).
- **Beute in der Instanz (Probe des Maintainers, 10.12.2026, #231):** `GetLootSourceInfo(slot)` liefert im Beutefenster einer besiegten Kreatur in den Höhlen des Wehklagens die GUID der Leiche **lesbar**, mit NPC-ID (`Creature-0-…-43-…-3636-…`; die 43 ist die Instanz-ID). Ohne Beuteplatz gibt es keine GUID. Ob die Leiche ein Tier war, sagt sie nicht.
- **Tooltip zur NPC-ID draußen (Probe des Maintainers, 10.12.2026, #231):** `C_TooltipInfo.GetHyperlink("unit:Creature-0-0-0-0-3636-0000000000")` nennt in drei Zeilen Name („Deviatverheerer“), Stufe und Einstufung („Stufe ?? (Elite)“) und die Kreaturart („Wildtier“, in der Sprache des Clients). Eine Familie steht nicht darin; ob das Tier zähmbar ist, sagt der Tooltip also nicht.
- **Bild einer Instanz:** `C_LoadingScreen` und `GetLoadingScreenInfo` gibt es nicht. Den Instanzführer gibt es nur als leere Hülle: `EJ_GetNumTiers`, `EJ_GetInstanceByIndex` und `C_EncounterJournal` sind vorhanden, `EJ_GetNumTiers()` nennt aber 0 (10.12.2026, #231). Bilder aus dem Instanzführer gibt es also nicht. **Zone der Instanz:** Im Ragefireabgrund zeigt die Weltkarte nur Azeroth: `WorldMapFrame:GetMapID()` 947, `C_Map.GetBestMapForUnit("player")` nil, `C_Map.GetFallbackWorldMapID()` 947 (10.12.2026). Die Zone, in der eine Instanz liegt, nennt der Client drinnen nicht. **Dungeonkarten als Texturen:** Eine Karten-API für Dungeons gibt es nicht (`C_Map.GetMapInfo` und `GetMapArtLayers` für 213, 226, 279: nil), die alten Kartenkacheln liegen aber im Client: `Interface/WorldMap/Ragefire/Ragefire1_1` bis `_12` (4 × 3 Kacheln zu 256 Pixeln) zeigen die Karte des Flammenschlunds mit deutschem Titel „Der Flammenschlund“ (10.12.2026, #231). Ordnername und Zahl der Ebenen je Instanz nennt der Client nicht; sie müssen je Instanz im Spiel geprüft werden. Dafür taugt `GetFileIDFromPath(<Pfad>)`: Es nennt für `Interface/WorldMap/Ragefire/Ragefire1_1` die Datei-ID 449736 und für einen erfundenen Pfad nil, ohne etwas anzuzeigen (10.12.2026). So geprüft fanden sich 24 Kartenordner klassischer Dungeons und Schlachtzüge (Ordner und Ebenen in #231); keine fanden sich für Zul'Farrak, Zul'Gurub und die Ruinen von Ahn'Qiraj.

## Tooltip der Pet-Leiste und Menü des Pets (Test von #278, 18.12.2026)

- **Pet-Leiste ohne Tooltip-Rückmeldung:** Eine Zeile über `TooltipDataProcessor.AddTooltipPostCall` für die Typen
  *Spell* und *PetAction* kam im Tooltip eines Zaubers auf der Pet-Leiste nicht an. Ein Haken an `GameTooltip:SetPetAction`
  mit der Zauber-ID aus `GetPetActionInfo` (7. Wert) wirkt; die ID ist die des Pet-Rangs. Welchen Weg der Client genau
  nimmt, ist nicht gemessen (die Makros dazu stehen im Plan in #278).
- **Zauberbuch des Pets ebenso:** Auch dort kam keine Zeile an, weder über die Rückmeldung noch über einen Haken an
  `SetSpellBookItem`, der die ID aus dem Tooltip (`GetSpell`) holt. Nachgebessert mit der ID aus dem Platz
  (`C_SpellBook.GetSpellBookItemInfo(slot, bank).spellID`) und einem Haken an `SetSpellByID` – so wirkt es (Nachtest 3).
- **Menü des Pets:** `Menu.ModifyMenu("MENU_UNIT_PET", …)` gibt es, das Element „Freilassen“ findet sich über seinen
  Text (`PET_ABANDON` oder `ABANDON_PET`, welcher von beiden, ist nicht gemessen), und `SetTooltip` am Element wirkt. Den Text des Elements zu ändern (`MenuUtil.SetElementText`
  bzw. `text`) zeigt dagegen nichts; erst ein `AddInitializer`, der die Schrift der Zeile setzt, bringt das „!“.

## Zauberbuch als Fenster (Probe des Maintainers, 30.12.2026, #340)

- **Aufbau:** Der Tooltip einer Fähigkeit gehört zu `PlayerSpellsFrame.SpellBookFrame.PagedSpellsFrame.View1.<Eintrag>.Button`.
  Der Eintrag (ohne festen Namen) trägt den Platz im Zauberbuch als `slotIndex` (gesehen: 2 und 3); daraus wird mit
  `C_SpellBook.GetSpellBookItemInfo(slotIndex, bank)` die Zauber-ID.
- **Felder des Eintrags:** `spellBank` nennt das Buch (1 = Pet, passend zu `GetSpellBookItemInfo(i, 1)`), `spellBookItemInfo` ist eine
  Tabelle zum Zauber, `Name` und `SubName` sind eigene Elemente (nach dem Namen die Zeile mit dem Rang), dazu `RequiredLevel`,
  `TextContainer` und `Backplate`. Ein Haken an `GameTooltip:SetSpellBookItem` bekommt Platz und Buch (gesehen: 3 und 1).
- **Schutz:** `IsProtected()` ist bei `Button`, Eintrag, `View1` und `PagedSpellsFrame` `false`, bei `SpellBookFrame` und
  `PlayerSpellsFrame` `true`. Eigene Rahmen am Eintrag sind damit nach der Regel des Clients möglich; ob das Wirken aus dem
  Zauberbuch dabei ungestört bleibt, zeigt erst der Test im Spiel.
- **Grüner Pfeil:** Das Atlas-Bild `bags-greenarrow` ist im Client vorhanden.

## Pet-Rahmen (Test von #120, 07.11.2026)

- **`GetPetExperience()`** liefert in Forever aktuelle und nötige EP des Pets; `UnitLevel("pet")` die Stufe. Leiste und Stufe folgen im Spiel ohne `/reload` (EP beim Töten, Stufenaufstieg, Pet wegschicken und rufen) über `UNIT_PET_EXPERIENCE`, `UNIT_LEVEL`, `UNIT_PET` und `PET_UI_UPDATE`.
- **`PetFrameManaBar` ist breiter als das, was man sieht:** Der Rahmen reicht von 139,5 bis 216,5 (77 Einheiten), die sichtbare Füllung wie die Lebensleiste `PetFrameHealthBar` nur von 142,5 bis 212,5 (70). Wer etwas bündig unter die Leisten setzen will, rückt gegenüber `PetFrameManaBar` links 3 und rechts 4 Einheiten ein (gemessen mit `GetLeft`/`GetRight`, UI-Skalierung des Testers). `PetFrame.manabar` und `PetFrame.healthbar` sind dieselben Rahmen.
- **Farbe der EP-Leiste des Spielers** lässt sich nicht verlässlich lesen: Über `MainMenuExpBar:GetStatusBarColor()` kam kein brauchbares Blau an, die Leiste fiel auf Violett zurück. Das Addon nimmt deshalb eine feste Farbe: zuerst Blau, seit dem Abschlusstest von 1.1.0-beta.1 (#130) ein helleres Lila nach der EP-Leiste des Spielers ohne Erholung (0,76 / 0,2 / 0,73 statt 0,58 / 0 / 0,55), weil sich Blau zu wenig vom Hintergrund abhob und das Lila des Spiels zu dunkel war.
- **Randfarbe des Pet-Rahmens:** ein Goldton, etwa RGB 150/120/80, aus dem Screenshot gemessen.

## 3D-Modell auf der Kartenseite (#131, 07.11.2026)

- **`PlayerModel:SetCreature(npcId)` lädt nichts, wenn das Tier nicht im Kreaturen-Cache des Clients steht.** Der Cache liegt auf der Festplatte (`Cache/WDB/<Sprache>/creaturecache.wdb`, geschrieben beim Ausloggen) und bleibt über Neustarts erhalten. Ein Tier kommt hinein, sobald man es in der Welt sieht oder anvisiert oder einmal `SetCreature` dafür aufruft; danach lädt es sofort. Der Fehler zeigt sich deshalb nur beim ersten Mal je Tier und ist nicht konstant nachzustellen. Gezielt: Spiel beenden, `creaturecache.wdb` löschen.
- **`ClearModel` räumt das alte Modell nicht sichtbar weg**, und `GetModelFileID` nennt danach noch dessen Datei.
- **Weder `OnModelLoaded` noch `GetModelFileID` zeigen verlässlich, ob ein *neues* Modell geladen ist** (zwei Tests am 07.11.2026): Mit `OnModelLoaded` und der beim Wechsel gelesenen Datei-ID erschien weiter das Modell des vorigen Tiers; mit dem Vergleich gegen die Datei des zuletzt gezeigten Tiers blieben Tiere mit gleichem Aussehen (Großer und Kleiner Klippeneber) ohne Modell. Das Addon gibt deshalb jedem Tier einen eigenen `PlayerModel`-Rahmen; ein frischer Rahmen hat kein altes Modell, und `GetModelFileID` ≠ 0 heißt dort einfach „geladen“ (`UI/MapCanvas.lua`).

## Aussehen, ruhendes Modell und Ernährung (Probe des Maintainers per Makro, 19.12.2026, #185)

- **Die Skin-Nummer kommt über die NPC-ID:** `PlayerModel:SetCreature(npcId)` und danach `GetDisplayInfo()` liefern die `displayID`, nicht geheim. Gemessen: Junger Sumpflandkrokolisk 1035, Scheckiger Raptor (1020) 960, Ashenvalebär (3809) 820. Das ist dieselbe Nummer, die der Stall für einen gezähmten Ashenvalebären nennt (siehe Instanzen, Herkunft des Pets). Das klappt auch für ein Tier, das nicht in der Nähe ist: Ein frischer Rahmen zeigte den Bären nach ein paar Sekunden, der Client holt ihn also nach (Kreaturen-Cache, siehe [3D-Modell](#3d-modell-auf-der-kartenseite-131-07112026)).
- **Über das Ziel kommt sie nicht:** `SetUnit("target")` lädt dasselbe Modell (gleiche Modelldatei wie über `SetCreature`), aber `GetDisplayInfo()` liefert 0.
- **Nur aus einem frischen Rahmen lesen:** Lädt `SetCreature` in einem schon benutzten Rahmen nichts, weil der Client das Tier noch nicht kennt, bleiben Modell und `GetDisplayInfo()` des vorigen Tiers stehen, wie bei #131.
- **Ein Rahmen für viele Tiere geht, wenn sie im Cache stehen** (zwei Proben des Maintainers per Makro, 20.12.2026, #294): Ein Rahmen, nacheinander `SetCreature(3809)` und `SetCreature(1020)`, je 5 Sekunden warten, dann `GetDisplayInfo()`. Mit beiden Tieren im Kreaturen-Cache kam zweimal hintereinander `820`, `960`, und das Modell wechselte jedes Mal. Mit gelöschtem Cache kam im ersten Durchlauf `0`, `0` ohne Modell, im zweiten wieder `820`, `960` mit Modell: `SetCreature` allein bringt das Tier in den Cache, ohne dass es in der Nähe ist. Wer viele Tiere in einem Rahmen liest, setzt jedes also zweimal und zählt erst den zweiten Wert, und nur, wenn er nicht 0 ist. Ob ein vorher geladenes Modell bei einem unbekannten Tier stehen bleibt (#131) oder 0 kommt, zeigten die Proben nicht; der zweite Versuch deckt beides ab.
- **Stall:** `C_StableInfo.GetActivePetList()` ist ohne Stallmeister und ohne beschworenes Pet lesbar. Je Pet nennt sie unter anderem `specialization` („Standard“), `specID` (1493), `type` („Wildtier“), `familyName`, `displayID`, `creatureID`, `loyaltyLevel`/`loyaltyName`, `happinessLevel`, ein leeres `specAbilities` und `petAbilities` (Zauber-IDs). Eine Ernährung steht nicht darin.
- **Ernährung nur über Wildtierkunde:** `GetPetFoodTypes()` gibt es, aber es liefert bei beschworenem Pet nichts. Die Ernährung steht nur im Tooltip nach Wildtierkunde („Ernährung: Fleisch“), in der Sprache des Clients. Drei Raptoren zeigten dieselbe; laut Maintainer ist sie für alle Tiere einer Familie gleich. Die Spezialisierung war bei allen „Standard“; etwas anderes hat der Maintainer nie gesehen (vermutlich ein Rest aus dem Retail-Client).
- **Farbcodes in den Zeilen** (Befund des Maintainers, 20.12.2026): Die Bezeichnungen sind gelb gefärbt, `leftText` lautet also etwa `|cffffd100Ernährung:|r Fleisch`. Im Chat ausgegeben sieht man die Codes nicht; deshalb fiel es in der Probe vom 19.12. nicht auf, und bis dahin wurde nie eine Ernährung gespeichert. Dazu kommen je nach Tier Quest-Zeilen („Alchimistische Gefahren“, „Intakte Pirscherdrüse: 1/1“) und Zeilen anderer Addons. Das Addon entfernt Farb-, Bild- und Link-Codes, bevor es liest, und liest nur die zwei Zeilen mit Bezeichnung. Fehlen sie direkt nach der Aura, liest es kurz danach noch einmal.
- **Kopfbild:** `SetPortraitTextureFromCreatureDisplayID(Textur, displayID)` und `SetPortraitTexture(Textur, "target")` malen ein rundes Kopfbild wie im Zielrahmen. Es zeigt das Aussehen nicht immer vollständig, weil der Körper fehlt und der Kopf angeschnitten sein kann.
- **Ruhendes Modell:** `FreezeAnimation(0, 0, 0)` und `SetPaused(true)` gibt es; beide halten ein geladenes Modell an. `SetFacing(1.57)` zeigt das Tier von der Seite, `SetCamDistanceScale(1.6)` rückt die Kamera so weit weg, dass ein Bär ganz in 120 × 120 passt. Raptor und Krokolisk sind verschieden groß und lang, ein Abstand passt nicht für alle.
- **Sofort fertig zeigen:** Ein frischer Rahmen mit `SetAlpha(0)` und `SetDisplayInfo(displayID)`; in `OnModelLoaded` werden Drehung, Abstand und Anhalten gesetzt und erst dann wird er mit `SetAlpha(1)` eingeblendet. Bär, Raptor und Krokolisk erschienen so gleich fertig, ohne sichtbares Laden. In einem frischen Rahmen ist `OnModelLoaded` also brauchbar; unzuverlässig war es nur beim Wechsel in einem schon benutzten Rahmen (#131).
- **Jeder Modellrahmen kostet Grafikspeicher, auch versteckt** (Absturz beim Zusammenlegen, 19.12.2026): Mit einem eigenen `PlayerModel` je Kachel und Skin liefen beim Durchklicken aller Familien rund 2400 Render-Flächen mit 1,5 GB auf. Der Client brach mit „OutOfMemory: AllocDescriptors Failed“ ab (`Logs/gx.log`), schrieb die SavedVariables aber noch. WoW gibt Rahmen nie frei, deshalb nutzt seitdem jede Kachel einen Rahmen und wechselt darin die Skin-Nummer; eingeblendet wird erst, wenn `GetDisplayInfo()` die gewünschte Nummer nennt.

## Rahmen um das Porträt (Client-Oberfläche 1.60.1 und Probe des Maintainers per Makro, 22.12.2026, #300)

- **Den Rahmen je Einstufung legt `GetBossPortraitFrameData` in der Oberfläche des Clients fest:** Rar und Rar-Elite tragen beide `UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver-Winged`, Elite `…-Boss-Gold`, Boss `…-Boss-Gold-Winged`. Beide im Makro geprüften Drachen (silber und gold) gibt es in Forever, auch klein sind sie gut zu erkennen.
- **Lage:** Das Porträt misst 58 Einheiten, seine Mitte liegt 55 links und 48 unter der Ecke oben rechts des Zielrahmens. Der Drache hängt mit `TOPRIGHT` an dieser Ecke, versetzt um 8/-7 (silber), 0/1 (Elite) und 11/-4 (Boss). Er ist links offen und ragt rechts über das Porträt hinaus.
- **Größe:** `SetAtlas(name, true)` setzt die Maße des Clients; `W.BeastIcon` liest sie danach und verkleinert sie im Verhältnis zum Icon. Ohne den Atlas bleibt nur der einfache Rand.

## Meldungen des Spiels aus dem Addon (Client-Oberfläche 1.60.1 und Probe des Maintainers per Makro, 25.12.2026, #184)

- **Ein Addon kann das Erfolgsbanner und die Rezeptmeldung mit eigenem Inhalt zeigen:** `AlertFrame:AddQueuedAlertFrameSubSystem(Vorlage, Einrichten, 2, 6)` legt eine eigene Warteschlange an, `:AddAlert(…)` reiht eine Meldung ein. Die Vorlagen heißen `AchievementAlertFrameTemplate` (eckiges Symbol, Kopfzeile, Name, Punkte im Wappen) und `NewRecipeLearnedAlertFrameTemplate` (rundes Symbol, Kopfzeile, Name). Das Erfolgsbanner erscheint auch im Kampf, die Rezeptmeldung ist dort nicht probiert.
- **Vorher `AchievementFrame_LoadUI()` aufrufen:** Die Vorlage des Erfolgsbanners braucht `AchievementShield_OnLoad`, und das steht in einem Teil der Oberfläche, den der Client erst bei Bedarf lädt (nur im Code gelesen).
- **Platz:** unten in der Mitte über den Aktionsleisten, höchstens zwei zugleich, übereinander; bis zu sechs weitere warten.
- **Dauer:** 4 Sekunden, dann 1,5 Sekunden Ausblenden. `Rahmen.duration = Sekunden` in der Einrichten-Funktion ändert sie für die eine Meldung (dasselbe setzt `AlertFrame_SetDuration`). Mit 8 gemessen: nach 9,49 Sekunden weg, also 8 und das Ausblenden.
- **Name:** höchstens zwei Zeilen; „Meister aller Reviere von Kalimdor“ passt.
- **Punkte:** Die Erfolge des Spiels bringen in Forever Vermächtnispunkte, die man ausgeben kann; das Banner des Spiels zeigt sie nicht (ein Bildschirmfoto, dazu der Code). Eine eigene Zahl lässt sich ins Wappen schreiben.
- **Ton:** Die Vorlagen spielen selbst keinen. `PlaySound(73277, "Master")` (`SOUNDKIT.UI_WORLDQUEST_COMPLETE`) ist in Forever zu hören; 12891 bleibt stumm.
- **Einrichten-Funktion:** Gibt sie `false` zurück, wird die Meldung nicht gezeigt; ohne Rückgabe gilt sie als gelungen (nur im Code gelesen).
- **`AchievementFrame_LoadUI()` macht das Spielmenü nicht unsicher** (gemessen im Spiel, 27.12.2026): Nach dem Aufruf und einmal Öffnen des Spielmenüs meldet `issecurevariable(GameMenuFrame, "buttons")` weiter `true`; ebenso nach einer Änderung in den Optionen. Gemessen ist nur das Laden, nicht ein gezeigtes Banner.
- **Offen: zwei Fehler im Bearbeitungsmodus** (27.12.2026, einmalig, nach `/reload` nicht wieder aufgetreten): `CompactUnitFrame.lua:698: attempt to compare local 'oldR' (a secret number value, while execution tainted by 'Forever-Hunter-Pets')` beim Betreten über das Spielmenü und beim Schließen. Ursache unbekannt. Tritt es wieder auf, vor dem `/reload` `/run print(issecurevariable(GameMenuFrame,"buttons"))` eingeben: `false` heißt, das Spielmenü ist betroffen, der zweite Wert nennt das Addon. `taintLog 1` schrieb in Forever keine Datei.
- **Nicht geprüft:** ob der Aufruf andere Fenster des Clients stört (etwa das der Vermächtnisherausforderungen).

## Begleiterfenster und Treuestufe (Client-Oberfläche 1.60.1, nur im Code gelesen, 01.01.2027, #347)

- **Treuestufe:** `C_PetInfo.GetPetLoyalty()` liefert den Text, den das Begleiterfenster hinter Stufe und Familie setzt, oder nichts. Als Zahl steht sie je Pet in `C_StableInfo.GetActivePetList()` (`loyaltyLevel`).
  - Im Spiel gemessen (Maintainer, 01.01.2027): „(Treuestufe 1) Rebellisch“ und `loyaltyLevel` 1 bei einer frisch gezähmten Katze der Stufe 37.
  - **`loyaltyLevel` hinkt nach** (Maintainer, 01.01.2027): Direkt nach dem Aufstieg nannte `GetPetLoyalty()` schon „(Treuestufe 2) Widerspenstig“, und die Punkte waren gestiegen, `loyaltyLevel` stand noch auf 1. Wann der Wert nachzieht, ist nicht gemessen. Die GUID blieb beim Aufstieg gleich.
- **Nummer des Pets:** `petNumber` aus derselben Liste steht nicht in `UnitGUID("pet")` (dieselbe Messung). Die Liste nannte in allen drei Messungen nur das gerufene Pet, auch nach einem Tausch im Stall; ob je mehrere darin stehen, ist nicht belegt. Nach Wegschicken und Rufen war `petNumber` gleich, die GUID eine andere (zweite Messung am selben Tag).
- **Begleiterfenster:** Es ist eine Seite des Charakterfensters (`CharacterFrame`). `PaperDollPetLevelInfo` ist genau dann zu sehen, wenn die Seite des Pets offen ist. Die EP-Leiste `PetPaperDollFrameExpBar` (257 × 29) blendet der Client aus, wenn es keine EP mehr gibt; was dort dauerhaft stehen soll, darf also nicht ihr Kind sein.
- **Meldungen mit eigener Vorlage:** `AlertFrame:AddQueuedAlertFrameSubSystem` nimmt den Namen jeder Vorlage, die von `AlertFrameTemplate` erbt. Sie braucht die Animationen `animIn` und `waitAndAnimOut` (darin `animOut`); `glow` und `shine` sind freiwillig. Wie lange sie steht, sagt `duration` am Rahmen. Liegt die Maus auf einem Knopf im Banner, hat sie für den Client das Banner verlassen; der Knopf hält es mit `AlertFrame_PauseOutAnimation` und `AlertFrame_ResumeOutAnimation` selbst offen. Im Spiel bestätigt (Maintainer, 01.01.2027): Bei einer echten neuen Treuestufe erschien das Banner mit eigener Vorlage samt Symbolen und Chatzeile; das Offenhalten mit der Maus ist noch nicht geprüft.
