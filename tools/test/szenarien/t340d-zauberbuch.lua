-- lädt: UI/SpellBook.lua
-- #340: Zeichen im Zauberbuch: Pfeil und Text nur an Einträgen des Pets mit höherem Rang, richtig nach dem Blättern und
-- beim Wechsel zum Buch des Jägers. An den Einträgen des Spiels wird kein Feld geschrieben.
local D = NS.Data
local PET, free = {}, 100
function UnitExists(unit) return unit == "pet" and next(PET) ~= nil end
function UnitLevel(unit) return unit == "pet" and 40 or 60 end
function UnitCreatureFamily() return "Testfamilie", 1 end
function IsSpellKnown(id) return PET[id] == true end
C_PetInfo = { GetPetTrainingPoints = function() return free, 0 end }
local BOOK = { [0] = {}, [1] = {} }   -- [Buch][Platz] = Zauber-ID
C_SpellBook = { GetSpellBookItemInfo = function(slot, bank) return { spellID = BOOK[bank][slot] } end }

Login({})
local _, watcher = NS.SpellBookMarks()
ok(watcher == nil, "Zauberbuch noch nicht geladen: kein Beobachter, kein Fehler")

-- Einträge des Spiels: Schreiben fällt auf (Metatabelle), Lesen geht
local writes = 0
local function item(slot, bank)
  local data = { slotIndex = slot, spellBank = bank, Button = CreateFrame(), SubName = CreateFrame() }
  data.SubName.GetStringWidth = function() return 40 end
  data.SubName.GetFont = function() return "Schrift", 12, "" end
  local it = setmetatable({}, { __index = data, __newindex = function() writes = writes + 1 end })
  return it, data
end
local one, oneData = item(1, 1)
local two, twoData = item(2, 1)
local cmd = item(3, 1)
local header = setmetatable({}, { __index = {}, __newindex = function() writes = writes + 1 end })
local view = { GetChildren = function() return header, one, two, cmd end }
PlayerSpellsFrame = { SpellBookFrame = { PagedSpellsFrame = { View1 = view } } }
FireEvent("ADDON_LOADED", "Blizzard_PlayerSpells")
local marks
marks, watcher = NS.SpellBookMarks()
ok(watcher ~= nil, "Zauberbuch geladen: Beobachter da")
local function look() watcher.scripts.OnUpdate(watcher, 1) end

local function ability(base, name)
  local a = { en = name, de = name, kind = "all", source = "tame", families = {}, teach = {}, ranks = {} }
  for i, lvl in ipairs({ 1, 20, 40 }) do a.ranks[i] = { id = base + i, rank = i, level = lvl, tp = i * 10 } end
  D.abilities[#D.abilities + 1] = a
end
ability(900000, "Alpha"); ability(910000, "Beta")
PET = { [900001] = true, [910001] = true }
BOOK[1] = { 900001, 910001 }
BOOK[0] = { 5149, 900001 }
NS.char.known = { [900001] = "t", [900002] = "t", [900003] = "t", [910001] = "t" }
NS.UpdateUpgrades()
look()
ok(marks[one] and marks[one].shown and marks[one].text.text == "· Rang 3 lernbar", "Platz 1: lernbar")
ok(marks[two] and marks[two].shown and marks[two].text.text == "· Rang 2 fehlt dir", "Platz 2: fehlt dir")
ok(marks[one].arrow.shown and marks[two].arrow.shown, "beide mit Pfeil")
ok(marks[cmd] == nil and marks[header] == nil, "Begleiterbefehl und Überschrift: kein Zeichen")

-- Blättern: Das Spiel nimmt dieselben Einträge für andere Plätze
oneData.slotIndex, twoData.slotIndex = 2, 3
look()
ok(marks[one].shown and marks[one].text.text == "· Rang 2 fehlt dir", "geblättert: Eintrag zeigt den neuen Zauber")
ok(marks[two].shown == false, "geblättert: Eintrag ohne höheren Rang verliert sein Zeichen")
-- Reiter des Jägers: gleiche Plätze, anderes Buch, sogar mit einer ID, die passen würde
oneData.slotIndex, twoData.slotIndex, oneData.spellBank, twoData.spellBank = 1, 2, 0, 0
look()
ok(marks[one].shown == false and marks[two].shown == false, "Buch des Jägers: keine Zeichen")
oneData.spellBank, twoData.spellBank = 1, 1
look()
ok(marks[one].shown and marks[two].shown, "zurück beim Pet: wieder da")

-- geheime oder fehlende Angaben
SECRETS[900001] = true
look()
ok(marks[one].shown == false and marks[two].shown, "geheime Zauber-ID: kein Zeichen, der andere bleibt")
SECRETS = {}
oneData.spellBank = nil
look()
ok(marks[one].shown == false, "ohne Angabe des Buchs: kein Zeichen")
oneData.spellBank = 1
-- ohne Zeile mit dem Rang bleibt der Pfeil
oneData.SubName = nil
look()
ok(marks[one].shown and marks[one].arrow.shown and marks[one].text.shown == false, "ohne Rangzeile: nur der Pfeil")
oneData.SubName = twoData.SubName

-- zu wenig TP, beigebracht, Einstellung aus
free = 0; NS.UpdateUpgrades(); look()
ok(marks[one].shown == false and marks[two].shown == false, "zu wenig TP: kein Zeichen, auch nicht für „fehlt dir“")
free = 100
PET = { [900003] = true, [910001] = true }
BOOK[1][1] = 900003
NS.UpdateUpgrades(); look()
ok(marks[one].shown == false and marks[two].shown, "beigebracht: kein Zeichen, „fehlt dir“ mit Punkten wieder da")
NS.db.ui.higherRanks = false
NS.UpdateUpgrades(); look()
ok(marks[two].shown == false, "Einstellung aus: kein Zeichen")
ok(writes == 0, "kein Feld an den Einträgen des Spiels geschrieben")
