-- #349: „Wildtierausbildung mit dieser Familie geöffnet“ (Core/Known.lua): nur eine vollständige Lesung zählt, auch eine
-- leere; je Familie und Jäger gemerkt; der Tierausbilder zählt nicht.
local rows, filters, npc, famId = {}, { available = true, unavailable = true, used = true }, false, 1
local toggles = false   -- lässt das Addon den Filter umschalten?
local function visible()
  local out = {}
  for _, r in ipairs(rows) do if filters[r.status] then out[#out + 1] = r end end
  return out
end
function GetTrainerServiceTypeFilter(kind) return filters[kind] end
local function setFilter(kind, on) filters[kind] = on and true or false end
function GetNumTrainerServices() return #visible() end
function GetTrainerServiceInfo(i) local r = visible()[i]; if r then return r.name, r.status, "icon", 1, "Rang 1" end end
function GetTrainerServiceCost() return 0 end
C_TooltipInfo = { GetTrainerService = function(i) local r = visible()[i]; return r and { id = r.id } end }
function UnitExists(u) if u == "npc" then return npc end return u == "pet" end
function UnitCreatureFamily() return "Familie", famId end
local combat = false
function InCombatLockdown() return combat end
Login({})
local function bite(status) return { { name = "Beißen", id = 17253, status = status or "available" } } end
-- Wildtierausbildung (mit Zauber) oder Tierausbilder (mit NPC)
local function open(list, fam, atNpc)
  rows, famId, npc = list, fam, atNpc or false
  CLOCK = CLOCK + 60
  FireEvent("TRAINER_SHOW")
  if not atNpc then FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 5149) end
  CLOCK = CLOCK + 2
  for _ = 1, 4 do RunTimers() end
end

ok(not NS.TrainingRead(1), "am Anfang: nie offen")
open({ { name = "Knurren", id = 2649, status = "available" } }, 1, true)
ok(not NS.TrainingRead(1), "Tierausbilder zählt nicht")
local calls = 0
NS.OnKnownChanged(function() calls = calls + 1 end)
open(bite(), 1)
ok(NS.TrainingRead(1) and NS.char.known[17253], "Wildtierausbildung geöffnet: gelesen")
ok(not NS.TrainingRead(2), "nur für diese Familie")
calls = 0
open(bite(), 2)
ok(NS.TrainingRead(2) and calls == 1, "andere Familie ohne neuen Rang: gemerkt, Anzeigen ziehen nach")
open(bite(), 2)
ok(calls == 1, "schon gemerkt: nichts Neues")

-- Filter: ohne Umschalten unvollständig, mit Umschalten vollständig
filters.used = false
open({ bite()[1], { name = "Knurren", id = 2649, status = "used" } }, 3)
ok(not NS.TrainingRead(3), "ein Filter aus und nicht umschaltbar: zählt nicht")
SetTrainerServiceTypeFilter = setFilter
open({ bite()[1], { name = "Knurren", id = 2649, status = "used" } }, 3)
ok(NS.TrainingRead(3) and filters.used == false, "kurz eingeblendet: zählt, Filter steht wieder wie vorher")
filters.used = true

-- leere Liste
open({}, 4)
ok(NS.TrainingRead(4), "leere Wildtierausbildung: zählt")
open({}, 5, true)
ok(not NS.TrainingRead(5), "leere Liste bei einem NPC: zählt nicht")
local real = GetNumTrainerServices
SECRETS[4711] = true
GetNumTrainerServices = function() return 4711 end
open({}, 6)
ok(not NS.TrainingRead(6), "Anzahl geheim: zählt nicht")
GetNumTrainerServices = real
combat = true
open({}, 6)
ok(not NS.TrainingRead(6), "im Kampf: zählt nicht")
combat = false
ok(ForeverHunterPetsCharDB.trainingRead[4] == true, "je Jäger gespeichert")
