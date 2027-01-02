-- #349: Alle drei Zeichen am Pet-Rahmen gehen aus, sobald die Ausbildung offen war; wieder an nur mit einem höheren Rang oder
-- wenn aus „fehlt dir“ „lernbar“ wurde, und mit jedem Aufstieg. Ausbilden selbst schaltet nichts wieder ein.
-- lädt: UI/PetXP.lua UI/SpellBook.lua
local D = NS.Data
PetFrame, PetFrameManaBar = CreateFrame(), CreateFrame()
local PET, free, num = { [900001] = true }, 100, 11
function UnitExists(unit) return unit == "pet" end
function UnitLevel(unit) return unit == "pet" and 40 or 60 end
function UnitCreatureFamily() return "Testfamilie", 1 end
function IsSpellKnown(id) return PET[id] == true end
function GetPetExperience() return 10, 100 end
C_PetInfo = { GetPetTrainingPoints = function() return free, 0 end }
C_StableInfo = { GetActivePetList = function() return { { petNumber = num } } end }
local function login(seen) ForeverHunterPetsCharDB = { learnSeen = seen }; Login({}) end
login({ { pet = "n11", ids = { [910001] = true } } })   -- gespeichert vor diesem Update: Beta 1 war neu und ist gesehen
for i = #D.abilities, 1, -1 do D.abilities[i] = nil end
local function ability(base, name)
  local a = { en = name, de = name, kind = "all", source = "tame", families = {}, teach = {}, ranks = {} }
  for i, lvl in ipairs({ 1, 20, 30, 40 }) do a.ranks[i] = { id = base + i, rank = i, level = lvl, tp = i * 10 } end
  D.abilities[#D.abilities + 1] = a
end
ability(900000, "Alpha"); ability(910000, "Beta")
NS.char.trainingRead = { [1] = true }
local function sign(known)
  if known then
    NS.char.known = {}
    for _, id in ipairs(known) do NS.char.known[id] = "t" end
  end
  NS.UpdateUpgrades()
  return NS.UpgradeSummary()
end
local function seen() NS.NoteLearnSeen(); ok(NS.UpgradeSummary() == nil, "geöffnet: kein Zeichen") end

-- ---- alte Daten gelten weiter ----
ok(sign({ 900001, 910001 }) == "lacking", "Beta schon vor dem Update gesehen: kein Plus, nur Blau")
ok(#NS.LearnList() == 2, "in Banner und Reiter steht weiter beides")
seen()

-- ---- aus „fehlt dir“ wird „lernbar“ ----
ok(sign({ 900001, 900002, 910001 }) == "ok", "den fehlenden Rang gelernt: grüner Pfeil")
seen()
ok(#NS.UpgradeList() == 1 and NS.UpgradeOfSpell(900001).state == "ok", "Tooltip des Pets und Zauberbuch behalten die Zeile")

-- ---- höherer und niedrigerer Rang ----
ok(sign({ 900001, 900002, 900003, 910001 }) == "ok", "Rang 3 dazu: neu")
seen()
free = 15
ok(sign() == nil and NS.UpgradeOfSpell(900001).r.rank == 2, "weniger Punkte, nur noch Rang 2: nicht neu")
free = 100
ok(sign() == nil, "Punkte zurück: auch nicht")

-- ---- nur das Neue bekommt sein Zeichen ----
ok(sign({ 900001, 900002, 900003, 910001, 910002 }) == "new" and NS.NewCount() == 1, "Beta 2 gelernt: nur das Plus, Grün ist gesehen")
seen()

-- ---- Ausbilden bei offenem Fenster ----
local open = true
ClassTrainerFrame = { IsShown = function() return open end }
function GetNumTrainerServices() return 1 end
function GetTrainerServiceInfo() return "Alpha", "used", "icon", 1, "Rang 1" end
function NS.BeastTrainingOpen() return open end
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 5149)
CLOCK = CLOCK + 300   -- das Fenster steht schon lange offen
PET = { [900003] = true }
FireEvent("SPELLS_CHANGED")
open = false; CLOCK = CLOCK + 1   -- gleich danach geschlossen
ok(sign() == nil and NS.UpgradeOfSpell(900003).state == "lacking", "Rang 3 beigebracht, Rang 4 fehlt: kein Pfeil direkt danach")
CLOCK = CLOCK + 300
FireEvent("SPELLS_CHANGED")
ok(sign({ 900001, 900002, 900003, 900004, 910001, 910002 }) == "ok", "später Rang 4 gelernt: grüner Pfeil")
seen()
-- Tierausbilder: dasselbe Fenster, zählt nicht
ClassTrainerFrame.IsShown = function() return true end
FireEvent("SPELLS_CHANGED")
ok(sign({ 900001, 900002, 900003, 900004, 910001, 910002, 910003 }) == "new", "beim Tierausbilder Gelerntes: Plus")
seen()

-- ---- Aufstieg und anderes Pet ----
NS.ForgetLearnSeen()
ok(NS.UpgradeSummary() == "ok" and NS.NewCount() == 1, "Aufstieg: alles wieder da, Grün vor Plus")
seen()
num = 12
ok(sign() == "ok", "anderes Pet: eigene Zeichen")
num = 11
ok(sign() == nil, "zurück: weiter aus")
NS.ForgetLearnSeen()
NS.db.ui.higherRanks = false
ok(sign() == nil, "Einstellung aus: kein Zeichen")
