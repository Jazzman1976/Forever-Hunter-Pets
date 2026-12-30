-- lädt: UI/PetXP.lua
-- #340: Pfeil am Stufenkreis des Pet-Rahmens: grün vor blau, weg nach dem Beibringen und mit Einstellung aus,
-- unverändert im Kampf.
local D = NS.Data
PetFrame, PetFrameManaBar = CreateFrame(), CreateFrame()
local PET, free, combat = {}, 100, false
function UnitExists(unit) return unit == "pet" and next(PET) ~= nil end
function UnitLevel(unit) return unit == "pet" and 40 or 60 end
function UnitCreatureFamily() return "Testfamilie", 1 end
function IsSpellKnown(id) return PET[id] == true end
function GetPetExperience() return 10, 100 end
function InCombatLockdown() return combat end
C_PetInfo = { GetPetTrainingPoints = function() return free, 0 end }

Login({})
local function ability(base, name)
  local a = { en = name, de = name, kind = "all", source = "tame", families = {}, teach = {}, ranks = {} }
  for i, lvl in ipairs({ 1, 20, 40 }) do a.ranks[i] = { id = base + i, rank = i, level = lvl, tp = i * 10 } end
  D.abilities[#D.abilities + 1] = a
end
ability(900000, "Alpha"); ability(910000, "Beta")
PET = { [900001] = true, [910001] = true }
local _, badge = NS.PetXPFrames()
-- Bild und Farbe des Pfeils mitschreiben
local gray, tint
badge.arrow.SetDesaturated = function(_, on) gray = on end
badge.arrow.SetVertexColor = function(_, r, g, b) tint = { r, g, b } end
local function set(known)
  NS.char.known = {}
  for _, id in ipairs(known) do NS.char.known[id] = "t" end
  NS.UpdateUpgrades()
end

set({ 900001, 910001 })
ok(badge.shown and badge.arrow.shown and gray == true and tint[3] == 1 and tint[1] < 0.5, "Ränge fehlen: blauer Pfeil")
ok(badge.arrow.glow.shown, "blau: aufhellende Schicht darüber")
set({ 900001, 910001, 910002 })
ok(badge.arrow.shown and gray == false and tint[1] == 1, "einer lernbar, einer fehlt: grün geht vor")
ok(not badge.arrow.glow.shown, "grün: ohne aufhellende Schicht")
combat = true
set({ 900001, 910001 })
ok(gray == false, "im Kampf: Pfeil unverändert")
combat = false
set({ 900001, 900002, 900003, 910001, 910002, 910003 })
ok(gray == false and badge.arrow.shown, "alles bekannt: grün")
PET = { [900003] = true, [910003] = true }
NS.UpdateUpgrades()
ok(badge.shown and not badge.arrow.shown, "beigebracht: kein Pfeil, Kreis bleibt")
ok(not badge.arrow.glow.shown, "kein Pfeil: auch keine Schicht")
PET = { [900001] = true }
free = 0
NS.UpdateUpgrades()
ok(not badge.arrow.shown, "zu wenig TP: kein Pfeil")
set({ 900001 })
ok(not badge.arrow.shown and not badge.arrow.glow.shown, "Rang fehlt, zu wenig TP: auch kein blauer Pfeil")
free = 100
NS.db.ui.higherRanks = false
NS.UpdateUpgrades()
ok(badge.shown and not badge.arrow.shown, "Einstellung aus: kein Pfeil, Kreis bleibt")
NS.db.ui.higherRanks = true
NS.db.ui.petFrameLevel = false
NS.UpdateUpgrades()
ok(not badge.shown, "Kreis ausgeschaltet: auch kein Pfeil")
