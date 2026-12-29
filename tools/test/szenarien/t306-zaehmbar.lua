-- #306: „Zähmbar“ und „Nicht zähmbar“ nach Wildtierkunde merken und teilen, auch bei Tieren, die schon in den Stammdaten
-- stehen. Gelesen über die Client-Texte TAMEABLE und NOT_TAMEABLE, nur bei Tieren ohne Besitzer. Ein nicht zähmbares
-- Tier wird nicht studiert. In der Antwort auf einen Gruß gehen Widersprüche und Offenes vor, Bestätigungen bekommen
-- höchstens zwei der fünf Plätze.
-- Aus den Stammdaten: Riesiger Waldschreiter (2323) ist gezähmt; Grinsender Hund (11871) ist auf seiner Karte gesperrt.
local SURE, BLOCKED, NEW, OPEN = 2323, 11871, 990301, 990302
NS.Data.beasts[OPEN] = { de = "Offenes Tier", fam = 12, min = 30, max = 30, cls = 0, open = true, zones = {} }
TAMEABLE, NOT_TAMEABLE = "Zähmbar", "Nicht zähmbar"

SENT = {}
C_ChatInfo.SendAddonMessage = function(_, msg, kind, target)
  SENT[#SENT + 1] = { msg = msg, kind = kind, target = target }
  if kind == "YELL" then return 4 end
  return 0
end
function IsInGuild() return true end
function GetGuildInfo() return "Feierabendhelden" end

local source = "player"   -- wen der Client als Wirker der Aura nennt
local lines, guid, n, isPlayer, controlled, attack, owner = {}, nil, 0, false, false, true, false
C_TooltipInfo = { GetUnit = function(unit) if unit == "target" then return { lines = lines } end end }
function UnitIsPlayer() return isPlayer end
function UnitCreatureFamily() return "Weitschreiter", 12 end
function UnitCreatureType() return "Wildtier", 1 end
function UnitPlayerControlled() return controlled end
function UnitIsCharmed() return false end
function UnitClassification() return "normal" end
function UnitName() return "Testtier" end
function UnitLevel() return 30 end
function UnitGUID(u) return u == "target" and guid or nil end
function UnitCanAttack() return attack end
NS.HasOwner = function() return owner end
C_UnitAuras = { GetAuraDataByIndex = function(unit, i, filter)
  -- bei einem freundlichen Tier steht die Aura womöglich unter den hilfreichen
  if unit == "target" and filter == (attack and "HARMFUL" or "HELPFUL") and i == 1 then return { spellId = 1462, sourceUnit = source } end
end }

ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = {}, seenIn = {} }
Login({ ui = { share = true } })
NS.CellHere = function() return 1439, "MN" end
local function run(k) for _ = 1, k or 300 do RunTimers() end end
run()
SENT = {}

local function tip(...)
  lines = {}
  for i, t in ipairs({ ... }) do lines[i] = { leftText = t, type = 0 } end
end
local function lore(npc)
  n = n + 1
  guid = ("Creature-0-0-0-0-%d-%010d"):format(npc, n)
  PRINTED = {}
  FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 1462)
end
local function stored(npc)
  local out = {}
  for _, s in ipairs(NS.db.tameable or {}) do if s:find("^" .. npc .. ";") then out[#out + 1] = s end end
  return out
end
local function sentB1(kind)
  local out = {}
  for _, s in ipairs(SENT) do if s.msg:sub(1, 3) == "B1;" and (not kind or s.kind == kind) then out[#out + 1] = s.msg end end
  return out
end
local function log() return NS.db.shareLog[#NS.db.shareLog] end

-- 1. Tier der Stammdaten, „Zähmbar“ mit Farbcodes: studiert wie bisher, gemerkt und geteilt
tip("Riesiger Waldschreiter", "Stufe 30", "|cff00ff00Zähmbar|r", "|cffffd100Ernährung:|r Fleisch")
lore(SURE)
run()
ok(NS.Studied(SURE), "zähmbar: studiert wie bisher")
ok(NS.db.famInfo and NS.db.famInfo[12].diet == "Meat", "die Ernährung wird weiter gelesen")
ok(#stored(SURE) == 1 and stored(SURE)[1] == ("%d;1;%d;%s"):format(SURE, NOW, NS.MyRep()), "bekanntes Tier gemerkt: " .. tostring(stored(SURE)[1]))
ok(#sentB1("GUILD") == 1 and sentB1("GUILD")[1] == "B1;" .. stored(SURE)[1], "und an die Gilde gesendet")
ok(NS.TameableClass(NS.ParseTameable(stored(SURE)[1])) == "sure", "gilt als Bestätigung")

-- 2. Noch einmal: erst nach 30 Tagen erneuert, bei anderer Antwort sofort
lore(SURE)
run()
ok(#sentB1() == 1, "dieselbe Antwort kurz danach: nichts")
local t0 = NOW
NOW = t0 + 31 * 86400
lore(SURE)
run()
ok(#sentB1() == 2 and #stored(SURE) == 1 and stored(SURE)[1]:find(";" .. NOW .. ";", 1, true), "nach 31 Tagen: erneuert und gesendet")
tip("Riesiger Waldschreiter", "|cffff2020Nicht zähmbar|r")
lore(SURE)
run()
ok(#sentB1() == 3 and #stored(SURE) == 1 and stored(SURE)[1]:find("^" .. SURE .. ";0;"), "andere Antwort: sofort erneuert")
ok(NS.TameableClass(NS.ParseTameable(stored(SURE)[1])) == "dev", "„nicht zähmbar“ zu einem Tier der Stammdaten: Widerspruch")

-- 3. Unbekanntes Tier, nicht zähmbar: gemerkt, nicht studiert, kein „Zähme es!“
lore(NEW)
run()
ok(#stored(NEW) == 1 and stored(NEW)[1]:find("^" .. NEW .. ";0;"), "nicht zähmbar gemerkt")
ok(not NS.Studied(NEW) and #PRINTED == 0, "nicht zähmbar: nicht studiert, keine Meldung")
ok(NS.TameableClass({ npc = NEW, yes = false }) == "open" and NS.TameableClass({ npc = OPEN, yes = true }) == "open", "unbekannt und offen: offen")

-- 4. Gesperrtes Tier: gemerkt, nie studiert
tip("Grinsender Hund", "Zähmbar")
NS.CellHere = function() return 1454, "MN" end
lore(BLOCKED)
run()
NS.CellHere = function() return 1439, "MN" end
ok(#stored(BLOCKED) == 1 and not NS.Studied(BLOCKED), "gesperrtes Tier: gemerkt, nicht studiert")
ok(NS.TameableClass({ npc = BLOCKED, yes = true }) == "dev" and NS.TameableClass({ npc = BLOCKED, yes = false }) == "sure",
  "gesperrt: „zähmbar“ ist der Widerspruch, „nicht zähmbar“ die Bestätigung")

-- 5. Nicht angreifbar (Reittier): gemerkt, nicht studiert
attack = false
tip("Reittier", "Nicht zähmbar")
lore(990303)
ok(#stored(990303) == 1 and not NS.Studied(990303), "nicht angreifbar, Aura unter den hilfreichen: gemerkt, nicht studiert")
attack = true

-- In der Gruppe: der Client nennt den Wirker womöglich als Gruppenmitglied; Wildtierkunde eines anderen zählt nicht
function UnitIsUnit(a, b) return a == b or (a == "raid3" and b == "player") end
tip("Gruppentier", "Zähmbar")
source = "party1"; lore(990309); run()
ok(#stored(990309) == 0 and not NS.Studied(990309), "Wildtierkunde eines anderen Jägers: nichts")
source = "raid3"; lore(990309); run()
ok(#stored(990309) == 1 and NS.Studied(990309), "eigene, als Gruppenmitglied genannt: gemerkt und studiert")
source = "player"

-- 6. Spieler, Pets und Tiere mit Besitzer zählen nie
tip("Fremdes Tier", "Zähmbar")
isPlayer = true; lore(990304); isPlayer = false
controlled = true; lore(990304); controlled = false
owner = true; lore(990304); owner = false
run()
ok(#stored(990304) == 0 and not NS.Studied(990304), "Druide, Pet und Begleiter eines NPCs: nichts gemerkt")

-- 7. Zeile fehlt noch: wird nachgeholt; ganz ohne Zeile, ohne Client-Text und im Kampf nichts
tip("Spätes Tier")
lore(990305)
ok(#stored(990305) == 0, "ohne Zeile nichts gemerkt")
tip("Spätes Tier", "Zähmbar")
run()
ok(#stored(990305) == 1, "Zeile kurz danach: nachgeholt")
tip("Zähmbar", "Stufe 30")
lore(990306); run()
ok(#stored(990306) == 0, "der Name in der ersten Zeile zählt nicht")
tip("Tier", "Lässt sich Nicht zähmbar machen", "Zähmbar?")
lore(990306); run()
ok(#stored(990306) == 0, "nur die ganze Zeile zählt")
TAMEABLE = nil
tip("Tier", "Zähmbar")
lore(990306); run()
ok(#stored(990306) == 0, "ohne den Text des Clients nichts gemerkt, kein Fehler")
TAMEABLE, NOT_TAMEABLE = "Apprivoisable", "Non apprivoisable"
tip("Bête", "Non apprivoisable")
lore(990307); run()
ok(#stored(990307) == 1 and stored(990307)[1]:find("^990307;0;"), "andere Client-Sprache")
TAMEABLE, NOT_TAMEABLE = "Zähmbar", "Nicht zähmbar"

-- 8. Empfang
local function receive(body, sender)
  FireEvent("CHAT_MSG_ADDON", "FHPets", "B1;" .. body, "WHISPER", sender or "Fremder Spieler")
end
local function dropped(why) return log().dropped["B1 " .. why] or 0 end
local T = NOW - 100
receive(("%d;1;%d;a1b2c3d4"):format(SURE, T))
ok(log().new.B1 == 1 and #stored(SURE) == 2, "fremde Angabe gespeichert")
ok(NS.db.via and NS.db.via["a1b2c3d4"] ~= nil and NS.ForeignTameableReps()["a1b2c3d4"], "Herkunft vermerkt, Melder bekannt")
receive(("%d;1;%d;a1b2c3d4"):format(SURE, T))
receive(("%d;0;%d;a1b2c3d4"):format(SURE, T - 50))
ok(dropped("schon bekannt") == 2 and #stored(SURE) == 2, "dieselbe und eine ältere: schon bekannt")
receive(("%d;0;%d;a1b2c3d4;neues Feld"):format(SURE, T + 50))
ok(#stored(SURE) == 2 and stored(SURE)[2] == ("%d;0;%d;a1b2c3d4"):format(SURE, T + 50), "eine neuere ersetzt sie, Felder am Ende werden übergangen")
receive(("%d;1;%d;%s"):format(SURE, T, NS.MyRep()))
ok(dropped("eigene") == 1, "eigene zurückgeschickt: verworfen")
receive(("%d;2;%d;a1b2c3d4"):format(SURE, T))
receive("unsinn")
ok(dropped("unlesbar") == 2, "falsche Antwort und Unsinn: unlesbar")
receive(("%d;1;%d;a1b2"):format(SURE, T))
ok(dropped("Melder") == 1, "falsches Kürzel")
receive(("%d;1;%d;a1b2c3d4"):format(SURE, NOW + 3 * 86400))
receive(("%d;1;%d;a1b2c3d4"):format(SURE, 1000))
ok(dropped("Zeit unplausibel") == 2, "Zukunft und Vorzeit: unplausibel")
receive(("0;1;%d;a1b2c3d4"):format(T))
ok(dropped("Stufe oder NPC") == 1, "NPC 0")
ok(not NS.Studied(990350) and NS.BeastFamily(990350) == nil, "eine fremde Angabe ändert im Spiel nichts")

-- 9. Antwort auf einen Gruß: höchstens fünf, Widerspruch, offen, höchstens zwei Bestätigungen; nichts vom Grüßenden,
-- nichts, was drei Spieler in den letzten 30 Tagen schon gleich gemeldet haben, und nichts zweimal (#236)
local ids = {}
for id, b in pairs(NS.Data.beasts) do if not b.open and id ~= SURE and not NS.BlockedSighting(id) then ids[#ids + 1] = id end end
table.sort(ids)
local my = NS.MyRep()
local greeter = "Gruss Jaeger"
local theirs = NS.ReporterHash("Gruss-Jaeger")
local function talk()
  SENT = {}
  Login({ ui = { share = true }, tameable = NS.db.tameable, partners = NS.db.partners, myReps = NS.db.myReps })
  run()
  SENT = {}
  FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.9.0;5", "WHISPER", greeter)
  run()
  return sentB1("WHISPER")
end
NS.db.tameable = {
  ("%d;1;%d;%s"):format(ids[1], T, my), ("%d;1;%d;%s"):format(ids[2], T - 10, my), ("%d;1;%d;%s"):format(ids[3], T - 20, my),
  ("%d;1;%d;%s"):format(OPEN, T, "b1b2c3d4"),
  ("%d;0;%d;%s"):format(ids[4], T, "b1b2c3d4"),
  ("%d;0;%d;%s"):format(ids[5], T, theirs),
}
local r = talk()
ok(#r == 4, "ein Widerspruch, ein offenes und zwei Bestätigungen: " .. #r)
ok(r[1] and r[1]:find("^B1;" .. ids[4] .. ";0;") and r[2]:find("^B1;" .. OPEN .. ";1;"), "zuerst der Widerspruch, dann das offene, auch von anderen")
ok(r[3] and r[3]:find("^B1;" .. ids[1] .. ";") and r[4]:find("^B1;" .. ids[2] .. ";"), "dann die zwei neuesten Bestätigungen")
r = talk()
ok(#r == 1 and r[1]:find("^B1;" .. ids[3] .. ";"), "zweites Gespräch: nur, was er noch nicht hat")

NS.db.partners = {}
NS.db.tameable = {}
for i = 1, 7 do NS.db.tameable[i] = ("%d;0;%d;%s"):format(ids[i], T - i, my) end
ok(#talk() == 5, "nie mehr als fünf")

NS.db.partners = {}
NS.db.tameable = {}
for i, rep in ipairs({ "b1b2c3d4", "c1b2c3d4", "d1b2c3d4" }) do
  NS.db.tameable[#NS.db.tameable + 1] = ("%d;1;%d;%s"):format(ids[1], T - i, rep)                  -- drei frische
  NS.db.tameable[#NS.db.tameable + 1] = ("%d;1;%d;%s"):format(ids[2], T - 40 * 86400 - i, rep)     -- drei alte
  NS.db.tameable[#NS.db.tameable + 1] = ("%d;0;%d;%s"):format(ids[3], T - i, rep)                  -- Widerspruch
end
local seen = {}
for _, e in ipairs(NS.TameableToShare(theirs)) do seen[e.o.npc] = (seen[e.o.npc] or 0) + 1 end
ok(not seen[ids[1]], "drei Spieler in den letzten 30 Tagen: wird nicht mehr geschickt")
ok(seen[ids[2]] == 3, "drei alte Meldungen halten eine Bestätigung nicht auf")
ok(seen[ids[3]] == 3, "Widersprüche gehen immer mit")

-- 10. Voll: zuerst fallen die ältesten fremden Bestätigungen, eigene und Widersprüche bleiben
local full = { ("%d;1;%d;%s"):format(ids[1], T - 9000, my), ("%d;0;%d;%s"):format(ids[2], T - 9000, "b1b2c3d4") }
for i = 3, 2000 do full[i] = ("%d;1;%d;%08x"):format(ids[1], T - 5000 + i, i) end
NS.db.tameable = full
receive(("%d;1;%d;e1b2c3d4"):format(ids[4], T), "Voller Spieler")
local left = {}
for _, s in ipairs(NS.db.tameable) do left[s] = true end
ok(#NS.db.tameable == 1901 and left[("%d;1;%d;e1b2c3d4"):format(ids[4], T)], "voll: hundert fallen weg, die neue kommt hinein")
ok(left[("%d;1;%d;%s"):format(ids[1], T - 9000, my)] and left[("%d;0;%d;b1b2c3d4"):format(ids[2], T - 9000)], "eigene und Widerspruch bleiben, obwohl sie älter sind")
ok(not left[("%d;1;%d;%08x"):format(ids[1], T - 5000 + 3, 3)] and left[("%d;1;%d;%08x"):format(ids[1], T - 5000 + 2000, 2000)], "die ältesten Bestätigungen fallen zuerst")

-- 11. Teilen aus: gemerkt, nichts gesendet; /fhp teilen nennt die Art
NS.db.tameable = {}
NS.db.ui.share = false
SENT = {}
tip("Tier", "Zähmbar")
lore(990308); run()
ok(#stored(990308) == 1 and #SENT == 0, "Teilen aus: gemerkt, nichts gesendet")
NS.db.ui.share = true
PRINTED = {}
NS.ShareStatus()
local named = false
for _, p in ipairs(PRINTED) do if p:find("Wildtierkunde %d") then named = true end end
ok(named, "/fhp teilen zählt Wildtierkunde mit")
