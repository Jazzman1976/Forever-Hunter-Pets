-- lädt: UI/PetXP.lua UI/Tooltip.lua
-- #347, #349: Gelbes Plus am Pet-Rahmen: nach dem grünen, vor dem blauen Pfeil; aus, sobald die Ausbildung offen war, wieder an
-- bei etwas Neuem; je Pet, bei unklarer Nummer je Familie. Die Zeile im Tooltip kommt und geht mit ihm.
local D = NS.Data
PetFrame, PetFrameManaBar = CreateFrame(), CreateFrame()
local PET, free, pets = { [900001] = true }, 100, { { petNumber = 11, creatureID = 5 } }
function UnitExists(unit) return unit == "pet" and next(PET) ~= nil end
function UnitLevel(unit) return unit == "pet" and 40 or 60 end
function UnitCreatureFamily() return "Testfamilie", 1 end
function UnitGUID(unit) return unit == "pet" and "Pet-1" or nil end
function IsSpellKnown(id) return PET[id] == true end
function GetPetExperience() return 10, 100 end
C_PetInfo = { GetPetTrainingPoints = function() return free, 0 end }
C_StableInfo = { GetActivePetList = function() return pets end }
local post
TooltipDataProcessor = { AddTooltipPostCall = function(t, fn) if t == 2 then post = fn end end }
Enum = { TooltipDataType = { Spell = 1, Unit = 2 } }
local lines
GameTooltip = setmetatable({ AddLine = function(_, t) lines[#lines + 1] = t end }, { __index = function() return function() end end })
local function tip() lines = {}; post(GameTooltip, { guid = "Pet-1" }); return table.concat(lines, "#") end

Login({})
local function ability(base, name)
  local a = { en = name, de = name, kind = "all", source = "tame", families = {}, teach = {}, ranks = {} }
  for i, lvl in ipairs({ 1, 20, 40 }) do a.ranks[i] = { id = base + i, rank = i, level = lvl, tp = i * 10 } end
  D.abilities[#D.abilities + 1] = a
end
ability(900000, "Alpha"); ability(910000, "Beta"); ability(920000, "Gamma"); ability(930000, "Delta")
local _, badge = NS.PetXPFrames()
local pic
badge.arrow.SetTexture = function(_, t) pic = t end
badge.arrow.SetAtlas = function(_, t) pic = t end
local function learn(...)
  for _, id in ipairs({ ... }) do NS.char.known[id] = "t" end
  NS.UpdateUpgrades()
end
local function sign() return badge.arrow.shown and (pic == NS.PLUS_ICON and "plus" or badge.arrow.glow.shown and "blau" or "grün") or nil end

learn(900001)
ok(sign() == "blau", "nur ein Rang fehlt: blauer Pfeil")
learn(910001)
ok(sign() == "plus" and not badge.arrow.glow.shown, "neue Fähigkeit: Plus vor Blau")
ok(tip():find("1 neue Fähigkeit lernbar#.*Alpha: Rang 2 fehlt dir"), "Tooltip: Plus-Zeile vor „fehlt dir“: " .. tip())
learn(900002)
ok(sign() == "grün", "höherer Rang lernbar: Grün vor Plus")
ok(tip():find("Alpha: Rang 2 lernbar#.*1 neue Fähigkeit lernbar$"), "Tooltip: lernbar, dann die Plus-Zeile")
NS.char.known[900002] = nil
NS.UpdateUpgrades()

-- Tierausbilder: kein Zauber, das Plus bleibt
function GetNumTrainerServices() return 1 end
FireEvent("TRAINER_SHOW"); RunTimers()
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 1515)
ok(sign() == "plus", "Tierausbilder und andere Zauber: Plus bleibt")
GetNumTrainerServices = nil

-- Wildtierausbildung: aus, auch der blaue Pfeil (#349)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 5149)
ok(sign() == nil, "Wildtierausbildung geöffnet: Plus und Blau aus")
ok(not tip():find("neue Fähigkeit", 1, true) and tip():find("fehlt dir", 1, true), "Tooltip-Zeile ist mit weg, die zum höheren Rang bleibt")
CLOCK = CLOCK + 2
learn(920001)
ok(sign() == nil, "das Fenster bringt den Lernstand erst mit: gilt noch als gesehen")
CLOCK = CLOCK + 60
NS.UpdateUpgrades()
ok(sign() == nil, "bleibt aus")
learn(910002)
ok(sign() == "plus", "höherer Rang einer schon gesehenen Fähigkeit: ist neu (#349)")
NS.NoteLearnSeen()
learn(930001)
ok(sign() == "plus" and tip():find("1 neue Fähigkeit lernbar", 1, true), "etwas Neues kommt dazu: Plus wieder da, gezählt nur das Neue")

-- Reiter „Ausbildung“ (UI/Training.lua ruft NoteLearnSeen)
NS.NoteLearnSeen()
ok(sign() == nil, "Reiter geöffnet: aus")
-- anderes Pet: eigenes Plus; zurück zum ersten: weiter aus
pets = { { petNumber = 12, creatureID = 5 } }
NS.UpdateUpgrades()
ok(sign() == "plus" and NS.NewCount() == 3, "zweites Pet: eigenes Plus")
NS.NoteLearnSeen()
pets = { { petNumber = 11, creatureID = 5 } }
NS.UpdateUpgrades()
ok(sign() == nil and #NS.char.learnSeen == 2, "zurück zum ersten: weiter aus, beide gemerkt")
-- mehrere Pets in der Liste: je Familie
pets = { { petNumber = 11 }, { petNumber = 12 } }
NS.UpdateUpgrades()
ok(sign() == "plus", "Nummer unklar: je Familie, noch nicht gesehen")
NS.NoteLearnSeen()
ok(sign() == nil and NS.char.learnSeen[3].pet == "f1", "je Familie gemerkt")
C_StableInfo = nil
NS.UpdateUpgrades()
ok(sign() == nil, "Client ohne Liste: dieselbe Familie")

-- zu wenig Punkte, dann wieder genug: schon gesehen
free = 0; NS.UpdateUpgrades()
ok(sign() == nil, "keine Punkte: kein Zeichen")
free = 100; NS.UpdateUpgrades()
ok(sign() == nil, "Punkte zurück: kein neues Plus")

-- höchstens 30 Pets gemerkt, das älteste fällt weg
C_StableInfo = { GetActivePetList = function() return pets end }
for i = 100, 140 do pets = { { petNumber = i } }; NS.UpdateUpgrades(); NS.NoteLearnSeen() end
ok(#NS.char.learnSeen == 30 and NS.char.learnSeen[30].pet == "n140", "höchstens 30 Pets")

pets = { { petNumber = 500 } }
NS.UpdateUpgrades()
ok(sign() == "plus", "neues Pet: Plus")
NS.db.ui.higherRanks = false
NS.UpdateUpgrades()
ok(sign() == nil and tip() == "", "Einstellung aus: weder Plus noch Zeile")
