-- #349: Banner und Chatzeile mit dem, was dem Jäger fehlt: blaue Pfeile für Fähigkeiten von Tieren, eine Zeile für den
-- Tierausbilder; auch wenn nur der etwas hat. Die drei Fälle der Skizze.
-- lädt: UI/Widgets.lua UI/LearnAlert.lua
local D = NS.Data
GameFontHighlightSmall, GameFontNormalLarge = {}, {}
local PET, level, total, loyal = { [930001] = true }, 10, 20, 1
function UnitExists(unit) return unit == "pet" end
function UnitLevel(unit) return unit == "pet" and level or 60 end
function UnitName() return "Bruno" end
function UnitGUID(unit) return unit == "pet" and "Pet-A" or "Player-1" end
function UnitCreatureFamily() return "Wolf", 1 end
function IsSpellKnown(id) return PET[id] == true end
C_PetInfo = { GetPetTrainingPoints = function() return total, 0 end, GetPetLoyalty = function() return "(Treuestufe " .. loyal .. ") x" end }
local alerts = {}
AlertFrame = { AddQueuedAlertFrameSubSystem = function(_, _, fn)
  local f = CreateFrame()
  f.SetHeight = function(self, h) self.h = h end
  return { AddAlert = function(_, a) if fn(f, a) then alerts[#alerts + 1] = f end end }
end }
Login({})
for i = #D.abilities, 1, -1 do D.abilities[i] = nil end
local function ability(base, name, source, ranks)
  local a = { en = name, de = name, kind = "general", source = source, families = {}, teach = {}, ranks = {} }
  for i, r in ipairs(ranks) do a.ranks[i] = { id = base + i, rank = i, level = r[1], tp = r[2] } end
  D.abilities[#D.abilities + 1] = a
end
ability(900000, "Ducken", "tame", { { 5, 8 } })
ability(910000, "Wutgeheul", "tame", { { 10, 10 } })
ability(920000, "Beißen", "tame", { { 1, 1 } })
ability(930000, "Knurren", "trainer", { { 1, 0 }, { 10, 0 } })
ability(940000, "Natürliche Rüstung", "trainer", { { 1, 1 } })
ability(950000, "Große Ausdauer", "trainer", { { 1, 5 } })
NS.char.trainingRead = { [1] = true }
local function run() for _ = 1, 4 do RunTimers() end end
FireEvent("PLAYER_ENTERING_WORLD"); run()
local function rise(known)
  NS.char.known = {}
  for _, id in ipairs(known) do NS.char.known[id] = "t" end
  alerts = {}; for i = #PRINTED, 1, -1 do PRINTED[i] = nil end
  loyal = loyal + 1
  FireEvent("UNIT_PET_TRAINING_POINTS"); run()
  return alerts[1]
end
local function plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function chat() return plain(table.concat(PRINTED, "\n")):match("\n(.*)$") end
local function names(f)
  local out = {}
  for i = 1, f.icons.used do out[i] = f.icons.items[i].u.name end
  return table.concat(out, ", ")
end

-- ---- erster Fall: alles auf einmal ----
local f = rise({ 920001, 930001, 930002 })
ok(f and f.name.text == "Bruno kann etwas lernen", "Titel: kann etwas lernen")
ok(names(f) == "Beißen, Knurren, Ducken, Wutgeheul", "vier Symbole: " .. names(f))
ok(f.icons.items[3].sign.shown and f.icons.items[3].sign.glow.shown, "Ducken trägt den blauen Pfeil")
ok(f.trainer.shown and plain(f.trainer.text) == "Beim Tierausbilder: Große Ausdauer, Natürliche Rüstung", "Zeile darunter: " .. plain(f.trainer.text))
ok(f.h == 54 + 42 + 4 + 8, "Höhe wächst mit der Zeile: " .. f.h)
ok(chat() == "Neu lernbar: Beißen. Höherer Rang: Knurren. Fehlt dir noch: Ducken, Wutgeheul. Beim Tierausbilder: Große Ausdauer, Natürliche Rüstung.", "Chat: " .. chat())
-- Tooltip auf dem Symbol
local tip = {}
GameTooltip = setmetatable({ SetText = function(_, t) tip[1] = t end, AddLine = function(_, t) tip[2] = t end }, { __index = function() return function() end end })
local paused
AlertFrame_PauseOutAnimation = function(x) paused = x end
AlertFrame_ResumeOutAnimation = function() paused = nil end
local b = f.icons.items[3]
b.scripts.OnEnter(b)
ok(tip[1] == "Ducken" and tip[2] == "Rang 1 fehlt dir" and paused == f, "Tooltip: Ducken, Rang 1 fehlt dir; das Banner bleibt stehen")
b.scripts.OnLeave(b)
ok(paused == nil, "Maus weg: es läuft weiter")

-- ---- nur Fehlendes ----
PET = { [930002] = true }
f = rise({ 930001, 930002 })
ok(f.name.text == "Bruno könnte mehr lernen" and names(f) == "Beißen, Ducken, Wutgeheul", "nur Fehlendes: anderer Titel, drei Symbole")

-- ---- nur der Tierausbilder ----
PET = { [930002] = true, [900001] = true, [910001] = true, [920001] = true }
f = rise({ 930001, 930002, 900001, 910001, 920001 })
ok(f and f.name.text == "Bruno könnte mehr lernen" and f.icons.used == 0, "nur der Tierausbilder: Banner ohne Symbole")
ok(f.trainer.shown and f.h == 92, "die Zeile rückt auf, Mindesthöhe: " .. f.h)
ok(chat() == "Beim Tierausbilder: Große Ausdauer, Natürliche Rüstung.", "Chat: " .. chat())
-- derselbe Rahmen wieder ohne Zeile
f = rise({ 930001, 930002, 900001, 910001, 920001, 940001, 950001 })
ok(f.trainer.shown == false and names(f) == "Große Ausdauer, Natürliche Rüstung", "dort gelernt: jetzt Symbole, keine Zeile")
-- mit dieser Familie nie geöffnet
NS.char.trainingRead = {}
ok(rise({ 930001 }) == nil, "Ausbildung nie geöffnet: nichts Fehlendes, kein Banner")
ok(#ERRORS == 0, "keine Fehler")
