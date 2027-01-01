-- #347: Zeile im Begleiterfenster: Punkte und Zahl der lernbaren Fähigkeiten, nur Punkte, nichts ohne Pet, Punkte oder
-- Wildtierausbildung; hängt nicht an der EP-Leiste; Klick öffnet „Ausbildung“; unabhängig von den Einstellungen.
-- lädt: UI/Widgets.lua UI/PetWindow.lua
local D = NS.Data
GameFontHighlightSmall = {}
PaperDollPetLevelInfo, PetPaperDollFrameExpBar = CreateFrame(), CreateFrame()
local parents, real = {}, CreateFrame
CreateFrame = function(kind, n, parent, ...)
  local f = real(kind, n, parent, ...)
  parents[f] = parent
  return f
end
local PET, total, training = { [900001] = true }, 100, true
function UnitExists(unit) return unit == "pet" and next(PET) ~= nil end
function UnitLevel(unit) return unit == "pet" and 20 or 60 end
function UnitCreatureFamily() return "Katze", 2 end
function IsSpellKnown(id) return PET[id] == true end
function IsPlayerSpell(id) return id ~= 5149 or training end
C_PetInfo = { GetPetTrainingPoints = function() return total, 0 end }
Login({})
for i = #D.abilities, 1, -1 do D.abilities[i] = nil end
for i, n in ipairs({ "Alpha", "Beta" }) do
  D.abilities[i] = { en = n, de = n, kind = "all", source = "tame", families = {}, teach = {}, ranks = {
    { id = 890001 + i * 10000, rank = 1, level = 1, tp = 10 }, { id = 890002 + i * 10000, rank = 2, level = 20, tp = 20 } } }
end
local line = NS.PetWindowLine
ok(line ~= nil, "Zeile angelegt")
local top = parents[parents[line]]
ok(top == PaperDollPetLevelInfo, "hängt an der Seite des Pets, nicht an der EP-Leiste")
local function text() NS.UpdateUpgrades(); return line.shown and (line.text.text:gsub("|cff40ff40", ""):gsub("|r", "")) or nil end
local function is(got, want, msg) ok(got == want, msg .. ": " .. tostring(got)) end
NS.char.known = { [900001] = "t", [900002] = "t", [910001] = "t" }
is(text(), "Ausbildungspunkte: 100 · 2 Fähigkeiten lernbar", "neu und höherer Rang zusammen")
NS.char.known[900002] = nil
is(text(), "Ausbildungspunkte: 100 · 1 Fähigkeit lernbar", "Einzahl")
NS.db.ui.higherRanks, NS.db.ui.petAlert = false, false
is(text(), "Ausbildungspunkte: 100 · 1 Fähigkeit lernbar", "gilt auch mit ausgeschalteten Hinweisen")
total = -15
is(text(), "Ausbildungspunkte: 0", "nichts lernbar: nur die Punkte, 0 statt -15")
training = false
is(text(), nil, "ohne Wildtierausbildung keine Zeile")
training, total = true, nil
is(text(), nil, "ohne Auskunft über die Punkte keine Zeile")
total = 100
local pet = PET
PET = {}
is(text(), nil, "ohne Pet keine Zeile")
PET = pet
is(text(), "Ausbildungspunkte: 100 · 1 Fähigkeit lernbar", "Pet wieder da")
local opened
NS.OpenView = function(key) opened = key end
line.scripts.OnClick(line)
ok(opened == "training" and #ERRORS == 0, "Klick öffnet „Ausbildung“, keine Fehler")
