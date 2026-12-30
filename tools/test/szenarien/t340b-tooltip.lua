-- lädt: UI/Tooltip.lua
-- #340: Höherer Rang im Tooltip: am Zauber des Pets (Pet-Leiste, Zauberbuch) eine Zeile, auch neben der Warnung aus
-- #278 und nie doppelt; am eigenen Pet eine Liste ohne „zu wenig TP“. Kein Tier wird genannt.
local D, L = NS.Data, NS.L
local PET, free = {}, 100
function UnitExists(unit) return unit == "pet" and next(PET) ~= nil end
function UnitLevel(unit) return unit == "pet" and 40 or 60 end
function UnitCreatureFamily() return "Testfamilie", 1 end
function IsSpellKnown(id) return PET[id] == true end
function UnitGUID(unit) return unit == "pet" and "Pet-0-1-2-3-3099-01" or nil end
C_PetInfo = { GetPetTrainingPoints = function() return free, 0 end }

local posts = {}
TooltipDataProcessor = { AddTooltipPostCall = function(t, fn) posts[t] = fn end }
Enum = { TooltipDataType = { Spell = 1, Unit = 2, PetAction = 11 } }
local lines, colors = {}, {}
local function setLine(i, t) lines[i] = t; _G["GameTooltipTextLeft" .. i] = { GetText = function() return t end } end
GameTooltip = setmetatable({
  AddLine = function(_, t, r, g, b) setLine(#lines + 1, t); colors[#lines] = { r, g, b } end,
  NumLines = function() return #lines end,
  GetName = function() return "GameTooltip" end,
  SetPetAction = function() lines = {}; setLine(1, "Zauber") end,
  SetSpellBookItem = function() lines = {}; setLine(1, "Zauber") end,
  SetSpellByID = function() lines = {}; setLine(1, "Zauber") end,
}, { __index = function() return function() end end })
local slot
function GetPetActionInfo() return "Zauber", 1, false, false, true, false, slot end

Login({})
local function ability(base, name)
  local a = { en = name, de = name, kind = "all", source = "tame", families = {}, teach = {}, ranks = {} }
  for i, lvl in ipairs({ 1, 20, 40 }) do a.ranks[i] = { id = base + i, rank = i, level = lvl, tp = i * 10 } end
  D.abilities[#D.abilities + 1] = a
  return a
end
local A, B = ability(900000, "Alpha"), ability(910000, "Beta")
NS.db.ui.tooltipGapBefore = false
local function set(known, points)
  NS.char.known = {}
  for _, id in ipairs(known) do NS.char.known[id] = "t" end
  free = points or 100
  NS.UpdateUpgrades()
end
PET = { [900001] = true, [910001] = true }

-- Fähigkeit: Pet-Leiste und Zauberbuch
local function bar(id) slot = id; GameTooltip:SetPetAction(1); return lines end
set({ 900001, 900002, 900003 })
bar(900001)
ok(#lines == 2 and lines[2] == "Rang 3 lernbar", "Pet-Leiste: Rang 3 lernbar")
ok(colors[2][2] == 1 and colors[2][3] < 0.5, "lernbar: grün")
posts[11](GameTooltip, { id = 900001 })
ok(#lines == 2, "zweiter Weg: keine doppelte Zeile")
set({ 900001 })
bar(900001)
ok(#lines == 2 and lines[2] == "Rang 3 fehlt dir" and colors[2][3] == 1, "fehlt dir: blau")
set({ 900001, 900002, 900003 }, 0)
bar(900001)
ok(#lines == 2 and lines[2] == "Rang 3: zu wenig TP", "zu wenig TP: steht am Zauber")
set({ 900001 }, 0)
bar(900001)
ok(#lines == 2 and lines[2] == "Rang 3: zu wenig TP", "Rang fehlt, zu wenig TP: ebenso, kein „fehlt dir“")
C_SpellBook = { GetSpellBookItemInfo = function(s) return { spellID = s == 7 and 900001 or nil } end }
GameTooltip:SetSpellBookItem(7, 1)
ok(#lines == 2 and lines[2] == "Rang 3: zu wenig TP", "Zauberbuch: dieselbe Zeile")
GameTooltip:SetSpellBookItem(8, 1)
ok(#lines == 1, "Begleiterbefehl: keine Zeile")

-- zusammen mit der Warnung aus #278: Das Pet hat Rang 1, der Jäger nur Rang 2 und 3
set({ 900002, 900003 })
bar(900001)
local WARN = NS.PetAheadMark(L["You lack it – don't release your pet"])
ok(#lines == 3 and lines[2] == WARN and lines[3] == "Rang 3 lernbar", "Warnung und höherer Rang: beide Zeilen")
posts[11](GameTooltip, { id = 900001 })
ok(#lines == 3, "beide Zeilen genau einmal")

-- Pet
local function unit(guid) lines = {}; posts[2](GameTooltip, { guid = guid }); return lines end
set({ 900001, 910001, 910002, 910003 }, 100)
unit("Pet-0-1-2-3-3099-01")
ok(#lines == 3 and lines[1] == "Forever Hunter Pets", "Pet: Kopfzeile und zwei Fähigkeiten")
ok(lines[2]:find("Beta: Rang 3 lernbar", 1, true) and lines[3]:find("Alpha: Rang 3 fehlt dir", 1, true),
  "Pet: lernbar zuerst, dann fehlt dir")
set({ 900001, 910001, 910002, 910003 }, 0)
unit("Pet-0-1-2-3-3099-01")
ok(#lines == 0, "Pet: keine Punkte, einer bekannt, einer fehlt: keine Liste, keine Kopfzeile")
ok(#unit("Pet-0-1-2-3-3099-02") == 0, "fremdes Pet: nichts")
SECRETS["Pet-0-1-2-3-3099-01"] = true
ok(#unit("Pet-0-1-2-3-3099-01") == 0, "geheime GUID: nichts, kein Fehler")
SECRETS = {}
set({ 900001, 900002, 900003, 910001, 910002, 910003 }, 0)
ok(#unit("Pet-0-1-2-3-3099-01") == 0, "nichts zu melden: keine Kopfzeile")

-- Einstellung aus
set({ 900001 })
NS.db.ui.higherRanks = false
NS.UpdateUpgrades()
ok(#unit("Pet-0-1-2-3-3099-01") == 0 and #bar(900001) == 1, "Einstellung aus: Tooltips unverändert")
