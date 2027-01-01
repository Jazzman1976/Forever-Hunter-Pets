-- #347: Meldung beim Aufstieg des Pets: neue Stufe oder Treuestufe, beides zugleich nur einmal, nur Blaues mit anderem
-- Titel, nichts zu zeigen; nicht beim Einloggen, Rufen und Wechseln; im Kampf aufgeschoben; Treue sinkt; Pet ohne Namen;
-- ohne Wildtierausbildung; Einstellung; Testbefehl.
-- lädt: UI/Widgets.lua UI/LearnAlert.lua UI/Main.lua
local D = NS.Data
GameFontHighlightSmall, GameFontNormalLarge = {}, {}
local PET, level, total, spent, guid, name, combat, training = { [900001] = true }, 20, 30, 0, "Pet-A", "Bruno", false, true
function UnitExists(unit) return unit == "pet" and next(PET) ~= nil end
function UnitLevel(unit) return unit == "pet" and level or 60 end
function UnitName(unit) return unit == "pet" and name or "Jäger" end
function UnitGUID(unit) if unit == "pet" then return guid end return "Player-1" end
function UnitCreatureFamily() return "Testfamilie", 1 end
function IsSpellKnown(id) return PET[id] == true end
function IsPlayerSpell(id) return id ~= 5149 or training end
function InCombatLockdown() return combat end
C_PetInfo = { GetPetTrainingPoints = function() return total, spent end }
local alerts, systems = {}, 0
AlertFrame = { AddQueuedAlertFrameSubSystem = function(_, template, fn)
  assert(template == "ForeverHunterPetsLearnAlertTemplate")
  systems = systems + 1
  local f = CreateFrame()   -- der Client verwendet denselben Rahmen wieder
  f.SetHeight = function(self, h) self.h = h end
  return { AddAlert = function(_, a) if fn(f, a) then alerts[#alerts + 1] = f end end }
end }
local function ability(base, n)
  local a = { en = n, de = n, kind = "all", source = "tame", families = {}, teach = {}, ranks = {} }
  for i, lvl in ipairs({ 1, 20, 40 }) do a.ranks[i] = { id = base + i, rank = i, level = lvl, tp = i * 10 } end
  D.abilities[#D.abilities + 1] = a
end
ability(900000, "Alpha"); ability(910000, "Beta"); ability(920000, "Gamma")

local function reset() alerts = {}; for i = #PRINTED, 1, -1 do PRINTED[i] = nil end end
local function run() for _ = 1, 4 do RunTimers() end end
local function change(event, unit) reset(); FireEvent(event, unit); run() end
local function chat() return table.concat(PRINTED, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
local function icons() return alerts[1] and alerts[1].icons.used end

Login({})
NS.char.known = { [900001] = "t", [900002] = "t", [910001] = "t" }   -- Alpha 2 lernbar, Beta neu
FireEvent("PLAYER_ENTERING_WORLD"); run()
ok(#alerts == 0 and systems == 0, "Einloggen: kein Banner, nichts angelegt")
change("UNIT_PET_TRAINING_POINTS")
ok(#alerts == 0 and #PRINTED == 0, "unverändert: nichts")

-- ---- Treue ----
total = 50
change("UNIT_PET_TRAINING_POINTS")
ok(#alerts == 1 and alerts[1].head.text == "Neue Treuestufe", "mehr Punkte bei gleicher Stufe: Neue Treuestufe")
ok(alerts[1].name.text == "Bruno kann etwas lernen" and alerts[1].duration == 8, "Titel: " .. tostring(alerts[1].name.text))
ok(icons() == 2 and alerts[1].h == 104, "zwei Symbole in einer Reihe, Höhe " .. tostring(alerts[1].h))
ok(chat():find("Neu lernbar: Beta. Höherer Rang: Alpha.", 1, true), "Chatzeile: " .. chat())
ok(chat():find("Bruno", 1, true) and not chat():find("Fehlt dir noch", 1, true), "Spruch mit Namen, leerer Teil fehlt")
spent = 20
change("UNIT_PET_TRAINING_POINTS")
ok(#alerts == 0, "Punkte ausgegeben: nichts")
total = 30
change("UNIT_PET_TRAINING_POINTS")
ok(#alerts == 0, "Treue sinkt: nichts")
total = 50
change("UNIT_PET_TRAINING_POINTS")
ok(#alerts == 1, "und steigt wieder: Meldung")

-- ---- Stufe ----
level = 21
change("UNIT_LEVEL", "pet")
ok(#alerts == 1 and alerts[1].head.text == "Neue Stufe: 21", "neue Stufe: " .. tostring(alerts[1] and alerts[1].head.text))
level, total = 22, 72
reset(); FireEvent("UNIT_LEVEL", "pet"); FireEvent("UNIT_PET_TRAINING_POINTS"); run()
ok(#alerts == 1 and alerts[1].head.text == "Neue Stufe: 22", "Stufe und Punkte zugleich: ein Banner, Neue Stufe")
change("UNIT_LEVEL", "player")
ok(#alerts == 0, "Stufe des Jägers: nichts")

-- ---- Sprüche wechseln ----
local seen, kinds = {}, 0
for i = 1, 3 do
  total = total + 1
  change("UNIT_PET_TRAINING_POINTS")
  local line = chat():match("^[^\n]*")
  if not seen[line] then seen[line] = true; kinds = kinds + 1 end
end
ok(kinds == 3, "drei Aufstiege, drei verschiedene Sprüche")

-- ---- im Kampf ----
combat, level = true, 23
change("UNIT_LEVEL", "pet")
ok(#alerts == 0 and #PRINTED == 0, "im Kampf nichts")
combat = false
change("PLAYER_REGEN_ENABLED")
ok(#alerts == 1 and alerts[1].head.text == "Neue Stufe: 23", "nach dem Kampf nachgeholt")

-- ---- Rufen und Wechseln ----
guid, level, total = "Pet-B", 40, 200
change("UNIT_PET", "player")
ok(#alerts == 0, "anderes Pet mit höherer Stufe: nichts")
reset(); guid, total = "Pet-C", 0
FireEvent("UNIT_PET", "player"); RunTimers()
total = 200; run()
change("UNIT_PET_TRAINING_POINTS")
ok(#alerts == 0, "Punkte kommen kurz nach dem Rufen nach: nichts")
local pet = PET
PET = {}; change("UNIT_PET", "player")
PET, total = pet, 250; change("UNIT_PET", "player")
ok(#alerts == 0, "weggeschickt und wieder gerufen: nichts")
guid, total = nil, 260; change("UNIT_PET_TRAINING_POINTS")
ok(#alerts == 0, "Kennung unlesbar: nichts")
guid = "Pet-C"

-- ---- nur Blaues, nichts ----
NS.char.known = { [900001] = "t" }
total = 270; change("UNIT_PET_TRAINING_POINTS")
ok(#alerts == 1 and alerts[1].name.text == "Bruno könnte mehr lernen", "nur blaue Pfeile: anderer Titel")
ok(chat():find("\nFehlt dir noch: Alpha.$"), "Chatzeile nur mit dem Fehlenden: " .. chat())
PET = { [900003] = true }
total = 280; change("UNIT_PET_TRAINING_POINTS")
ok(#alerts == 0 and #PRINTED == 0, "nichts zu zeigen: keine Meldung")
PET = pet

-- ---- Name, Wildtierausbildung, Einstellung ----
NS.char.known = { [900001] = "t", [910001] = "t" }
for _, n in ipairs({ "Testfamilie", "" }) do
  name, total = n, total + 10; change("UNIT_PET_TRAINING_POINTS")
  ok(#alerts == 1 and alerts[1].name.text == "Dein Pet kann etwas lernen", "ohne eigenen Namen („" .. n .. "“): Dein Pet")
end
name, training, total = "Bruno", false, total + 10
change("UNIT_PET_TRAINING_POINTS")
ok(#alerts == 0 and #PRINTED == 0, "ohne Wildtierausbildung: nichts")
SlashCmdList.FOREVERHUNTERPETS("lernen")
ok(#alerts == 0 and chat():find("Wildtierausbildung", 1, true), "Testbefehl sagt, warum nichts kommt")
training = true
NS.db.ui.petAlert = false
total = total + 10; change("UNIT_PET_TRAINING_POINTS")
ok(#alerts == 0 and #PRINTED == 0, "Einstellung aus: weder Banner noch Chatzeile")
reset(); SlashCmdList.FOREVERHUNTERPETS("lernen"); SlashCmdList.FOREVERHUNTERPETS("learn")
ok(#alerts == 2 and #PRINTED == 2, "Testbefehl zeigt es trotzdem")
NS.db.ui.petAlert, NS.db.ui.higherRanks = true, false
total = total + 10; change("UNIT_PET_TRAINING_POINTS")
ok(#alerts == 1, "Zeichen ausgeschaltet: die Meldung hat ihre eigene Einstellung")

-- ---- viele Symbole, Klicks ----
for i = 1, 11 do ability(940000 + i * 100, "Viele" .. i); NS.char.known[940001 + i * 100] = "t" end
total = total + 10; change("UNIT_PET_TRAINING_POINTS")
ok(icons() == 13 and alerts[1].h == 146, "13 Symbole in zwei Reihen, Höhe " .. tostring(alerts[1].h))
local opened
NS.OpenView = function(key) opened = key end
local right
AlertFrame_OnClick = function(_, button) right = button == "RightButton"; return right end
alerts[1].scripts.OnClick(alerts[1], "RightButton")
ok(right and not opened, "Rechtsklick schließt nur")
alerts[1].icons.items[1].scripts.OnClick(alerts[1].icons.items[1], "LeftButton")
ok(opened == "training", "Linksklick, auch auf ein Symbol, öffnet „Ausbildung“")
ok(systems == 1 and #ERRORS == 0, "eine Warteschlange, keine Fehler: " .. tostring(ERRORS[1]))
