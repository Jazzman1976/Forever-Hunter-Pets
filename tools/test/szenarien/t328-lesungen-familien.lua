-- #328: Lesungen der Wildtierausbildung mit neuer Familie oder anderen Werten als in den Daten werden geteilt statt
-- verworfen. Eine neue Familie gilt im Spiel: aus der eigenen Lesung und dem eigenen Zauberbuch sofort, aus fremden ab
-- 3 Meldern über zwei Absender, ab 2 unsicher mit „?“ und Schalter. TP und Pet-Stufe bleiben die der Daten.
-- lädt: UI/Widgets.lua UI/Abilities.lua UI/Training.lua
local D = NS.Data

SENT = {}
C_ChatInfo.SendAddonMessage = function(_, msg, kind, target)
  SENT[#SENT + 1] = { msg = msg, kind = kind, target = target }
  if kind == "YELL" then return 4 end
  return 0
end
function IsInGuild() return true end
function GetGuildInfo() return "Feierabendhelden" end
local function run() for _ = 1, 300 do RunTimers() end end
local function sentL1(kind, target)
  local out = {}
  for _, s in ipairs(SENT) do
    if s.msg:sub(1, 3) == "L1;" and (not kind or s.kind == kind) and (not target or s.target == target) then out[#out + 1] = s.msg end
  end
  return out
end

-- Testdaten, unabhängig vom Stand der Stammdaten (#264): Spurt R1 kostet 15 TP ab Pet-Stufe 30 und gehört Wolf und
-- Katze; Ducken R1 kostet 8 ab Stufe 5 und gehört dem Wolf. Beide sind vollständig bekannt, ohne Lücke.
local SPURT, DUCKEN = 23099, 1742
local spurt, ducken
for _, a in ipairs(D.abilities) do
  for _, r in ipairs(a.ranks) do
    if r.id == SPURT then spurt = a; r.tp, r.level = 15, 30 end
    if r.id == DUCKEN then ducken = a; r.tp, r.level = 8, 5 end
  end
end
ok(spurt and ducken, "Spurt und Ducken stehen in den Daten")

-- Die Familien der Daten hält das Addon beim Laden fest; der Bär (4), der Gorilla (9), der Krebs (8) und der Eber (5)
-- kommen mit einem späteren Import dazu. Deshalb hier zwei Familien, die Spurt sicher nicht lernen: erfundene IDs.
local NEU, NEU2, NEU3 = 901, 902, 903
ok(not NS.DataFamily(spurt, NEU) and NS.DataFamily(spurt, 1), "Familien aus den Stammdaten")

Login({ ui = { share = true } })
run()
local T = NOW - 100
local function names() return NS.FamilyNames(spurt) end

-- ---- Einordnen ----
local function class(fam, rows, petRank)
  local a, c, bad = NS.CheckReading(fam, rows, petRank)
  return a and c, bad
end
local function row(id, s, tp, lvl) return { id = id, s = s, tp = tp, lvl = lvl } end
ok(class(1, { row(SPURT, "a", 15, 30) }) == "known", "alles bekannt")
ok(class(1, { row(SPURT, "a", 0, 30) }) == "dev", "0 TP bei bekannter Familie: Abweichung")
local c, bad = class(1, { row(SPURT, "a", 15, 31) })
ok(c == "dev" and bad, "andere Pet-Stufe: Abweichung")
ok(class(NEU, { row(SPURT, "a", 15, 30) }) == "new", "neue Familie ohne Lücke: neu")
ok(class(NEU, { row(SPURT, "a", 0, 30) }) == "dev", "neue Familie mit 0 TP: Abweichung")
ok(class(1, { row(SPURT, "a", 0, 30) }, 1) == "known", "das eigene Pet brachte den Rang mit: 0 TP ist kein Preis")
ok(select(2, NS.CheckReading(1, { row(99999, "a", 0, 30) })) == "unbekannter Rang", "unbekannter Rang weiter verworfen")

-- ---- Senden ----
SENT = {}
NS.ReadingConfirmed(1, { at = T, rows = { [SPURT] = { status = "available", cost = 15, level = 30 } } })
run()
ok(#sentL1("GUILD") == 0 and #(NS.db.readings or {}) == 0, "Bekanntes wird nicht gesendet und nicht abgelegt")
NS.ReadingConfirmed(1, { at = T, rows = { [DUCKEN] = { status = "available", cost = 0, level = 5 } } })
run()
ok(#sentL1("GUILD") == 1, "eine Abweichung wird gesendet, auch ohne Lücke")
NS.ReadingConfirmed(NEU3, { at = T, rows = { [SPURT] = { status = "available", cost = 15, level = 30 } } })
run()
ok(#sentL1("GUILD") == 2, "eine neue Familie wird gesendet, auch ohne Lücke")
-- das aktive Pet (Wolf) brachte Ducken mit
function UnitExists(unit) return unit == "pet" end
function UnitCreatureFamily() return "Wolf", 1 end
function IsSpellKnown(id) return id == DUCKEN end
NS.ReadingConfirmed(1, { at = T + 5, rows = { [DUCKEN] = { status = "available", cost = 0, level = 5 } } })
run()
ok(#sentL1("GUILD") == 2, "mitgebrachter Rang mit 0 TP täuscht keine Abweichung vor")
function UnitExists() return false end
function IsSpellKnown() return false end

-- ---- Empfang und Schwelle ----
local function receive(body, sender)
  FireEvent("CHAT_MSG_ADDON", "FHPets", "L1;" .. body, "WHISPER", sender)
end
local function entries(fam)
  for _, e in ipairs(NS.AbilityEntries(fam)) do if e.a == spurt then return true end end
  return false
end
local refreshed = 0
NS.OnShowConfChanged(function() refreshed = refreshed + 1 end)
receive(("%d;%d:a:0:30;%d;a1000001"):format(NEU, SPURT, T), "Bote Eins")
run()
ok(refreshed > 0, "eine neue Familie zieht die Ansichten nach")
ok(NS.FamilyConf(spurt, NEU) == nil, "1 Melder: noch nichts")
receive(("%d;%d:a:0:30;%d;a1000002"):format(NEU, SPURT, T), "Bote Zwei")
ok(NS.FamilyConf(spurt, NEU) == NS.CONF_UNSURE, "2 Melder: unsicher")
ok(not NS.FamilyMay(spurt, NEU) and not entries(NEU), "ohne Schalter nicht gezeigt")
D.families[NEU] = { de = "Testbär", en = "Test Bear" }
ok(not names():find("Testbär", 1, true), "ohne Schalter nicht in „Lernbar für“")
NS.db.ui.showUncertain = true
ok(NS.FamilyMay(spurt, NEU) and entries(NEU), "mit Schalter im Familienfilter")
ok(names():find("Testbär?", 1, true), "mit Schalter und „?“ in „Lernbar für“: " .. names())
NS.db.ui.showUncertain = false
receive(("%d;%d:a:15:30;%d;a1000003"):format(NEU, SPURT, T), "Bote Zwei")
ok(NS.FamilyConf(spurt, NEU) == NS.CONF_SURE and entries(NEU), "3 Melder über zwei Absender: belegt")
ok(names():find("Testbär", 1, true) and not names():find("Testbär?", 1, true), "belegt ohne Zeichen")
ok(NS.RankById(SPURT).r.tp == 15 and NS.RankById(SPURT).r.level == 30, "TP und Pet-Stufe bleiben die der Daten")

for i = 1, 4 do receive(("%d;%d:a:15:30;%d;b100000%d"):format(NEU2, SPURT, T, i), "Bote Allein") end
ok(NS.FamilyConf(spurt, NEU2) == nil, "4 Melder über einen einzigen Absender: nichts")
for i = 1, 4 do receive(("904;%d:a:15:31;%d;c100000%d"):format(SPURT, T, i), "Bote " .. i) end
ok(NS.FamilyConf(spurt, 904) == nil, "abweichende Pet-Stufe belegt keine Familie")
ok(NS.FamilyConf(ducken, NEU) == nil, "eine andere Fähigkeit bleibt unberührt")

-- ---- Eigenes sofort ----
local s = NS.SurveyStore()
s.lists[905] = { at = 1798585386, rows = { [SPURT] = "available/0" } }
ok(NS.FamilyConf(spurt, 905) == NS.CONF_SURE, "eigene Wildtierausbildung: sofort belegt")
s.lists[906] = { at = 1794300000, rows = { [SPURT] = "available/0" } }
ok(NS.FamilyConf(spurt, 906) == nil, "Liste aus der Zeit vor den bestätigten Lesungen zählt nicht")
s.spells[SPURT] = { name = "Spurt", rank = 1, fam = { [907] = true } }
ok(NS.FamilyConf(spurt, 907) == NS.CONF_SURE, "eigenes Zauberbuch: sofort belegt")

-- Reiter „Ausbildung“ mit einem Pet der neuen Familie: Spurt ist nicht mehr „für fremde Familien“
NS.char.known = NS.char.known or {}
NS.IsKnown = function(r) return r.id == SPURT end
NS.CONTENT_W, NS.CONTENT_H = NS.CONTENT_W or 800, NS.CONTENT_H or 500
function UnitExists(unit) return unit == "pet" end
function UnitCreatureFamily() return "Testbär", NEU end
function UnitLevel() return 40 end
local view = NS.BuildTraining(CreateFrame("Frame"))
view:Render()
ok(view.selected and view.selected.a == spurt and view.selected.state == "ok", "„Ausbildung“: lernbar, Zustand "
  .. tostring(view.selected and view.selected.state))
function UnitCreatureFamily() return "Fremd", 908 end
view:Render()
ok(view.selected and view.selected.state == "no", "„Ausbildung“: ohne Beleg weiter für andere Familien")
function UnitExists() return false end

-- ---- Antwort auf einen Gruß ----
local list = NS.db.readings
for i = #list, 1, -1 do table.remove(list, i) end
for i = 1, 20 do list[#list + 1] = ("1;%d:a:0:5;%d;d10000%02d"):format(DUCKEN, T, i) end          -- Abweichungen
for i = 1, 20 do list[#list + 1] = ("%d;%d:a:8:5;%d;e10000%02d"):format(NEU, DUCKEN, T, i) end    -- neue Familie
for i = 1, 20 do list[#list + 1] = ("1;%d:a:8:5;%d;f10000%02d"):format(DUCKEN, T, i) end          -- bekannt
SENT = {}
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.11.0;5", "WHISPER", "Gruss Jaeger")
run()
local reply, dev, new, known = sentL1("WHISPER", "Gruss Jaeger"), 0, 0, 0
for i, m in ipairs(reply) do
  local rep = m:match("(%x)%x+$")
  if rep == "d" then dev = dev + 1; ok(i <= 3, "Abweichungen zuerst") elseif rep == "e" then new = new + 1 else known = known + 1 end
end
ok(#reply == 10 and dev == 3 and new == 7 and known == 0, ("Antwort: %d Stücke, %d Abweichungen, %d neue, %d bekannte")
  :format(#reply, dev, new, known))

-- ---- Voller Speicher: zuerst fällt Bekanntes ----
local MAX = 2000
for i = #list, 1, -1 do table.remove(list, i) end
list[1] = ("1;%d:a:0:5;%d;d2000000"):format(DUCKEN, T)   -- das älteste, aber eine Abweichung
for i = 1, MAX - 2 do list[#list + 1] = ("1;%d:a:8:5;%d;%08x"):format(DUCKEN, T, 0x30000000 + i) end
list[#list + 1] = ("1;%d:a:8:5;%d;%s"):format(DUCKEN, T, NS.MyRep())
local oldDev, oldKnown = list[1], list[2]
local function has(x) for _, y in ipairs(list) do if x == y then return true end end return false end
ok(#list == MAX and NS.ReceiveReading(("%d;%d:a:8:5;%d;e2000001"):format(NEU, DUCKEN, T)) == true, "voll: neues Stück angenommen")
ok(#list == MAX and has(oldDev) and not has(oldKnown), "das älteste bekannte fällt weg, die ältere Abweichung bleibt")
for i = #list, 1, -1 do table.remove(list, i) end
for i = 1, MAX do list[#list + 1] = ("1;%d:a:0:5;%d;%08x"):format(DUCKEN, T, 0x40000000 + i) end
local first = list[1]
ok(NS.ReceiveReading(("%d;%d:a:8:5;%d;e2000002"):format(NEU, DUCKEN, T)) == true and #list == MAX and not has(first),
  "nichts Bekanntes da: das älteste fremde fällt weg")
