-- #347: Reiter „Ausbildung“: Kopf mit dem Pet und, wenn nichts lernbar ist (seit #349, sonst Symbole), einem Satz in jeder Lage, Platzhalter ohne Pet; Gruppen mit Überschrift
-- und Anzahl, abgewählte verschwinden ganz; negative Punkte als 0; offen gilt Neues als gesehen.
-- lädt: UI/Widgets.lua UI/Abilities.lua UI/Training.lua
local D = NS.Data
NS.CONTENT_W, NS.CONTENT_H = 876, 576
GameFontHighlight, GameFontHighlightSmall, GameFontNormal, GameFontNormalLarge = {}, {}, {}, {}
local PET, level, total, name, loyal, training, max = { [900001] = true }, 20, 100, "Bruno", "(Treuestufe 2) Widerspenstig", true, 60
local calls = {}
function UnitExists(unit) return unit == "pet" and next(PET) ~= nil end
function UnitLevel(unit) return unit == "pet" and level or 60 end
function UnitName() return name end
function UnitCreatureFamily() return "Katze", 2 end
function IsSpellKnown(id) return PET[id] == true end
function IsPlayerSpell(id) return id ~= 5149 or training end
function GetMaxPlayerLevel() return max end
function SetPortraitTexture(_, unit) calls[#calls + 1] = unit end
C_PetInfo = { GetPetTrainingPoints = function() return total, 0 end, GetPetLoyalty = function() return loyal end }

Login({})
local real = #D.abilities
for i = real, 1, -1 do D.abilities[i] = nil end   -- nur eigene Fähigkeiten, sonst hängen die Zahlen an den Stammdaten
local function ability(base, n, kind, families)
  local a = { en = n, de = n, kind = kind or "all", source = "tame", families = families or {}, teach = {}, ranks = {} }
  for i, lvl in ipairs({ 1, 20, 40 }) do a.ranks[i] = { id = base + i, rank = i, level = lvl, tp = i * 10 } end
  D.abilities[#D.abilities + 1] = a
end
ability(900000, "Alpha"); ability(910000, "Beta"); ability(920000, "Gamma"); ability(930000, "Fremd", "family", { 999 })

local parent = CreateFrame()
local visible = false
parent.IsVisible = function() return visible end
local v = NS.BuildTraining(parent)
local function know(...)
  NS.char.known = {}
  for _, id in ipairs({ ... }) do NS.char.known[id] = "t" end
end
NS.char.trainingRead = { [2] = true }
local function can() NS.UpdateUpgrades(); v:Render(); return v.pet.can.text end
-- lernbar: Symbole statt des Satzes
local function icons() return can() == "" and v.pet.now.shown and v.pet.nowIcons.used or nil end
local function groups()
  local out = {}
  for i = 1, v.groups.used do local g = v.groups.items[i]; out[i] = g.name.text .. " " .. g.count.text end
  return table.concat(out, ", ")
end
local function is(got, want, msg) ok(got == want, msg .. ": " .. tostring(got)) end

-- ---- der Satz ----
know(900001, 900002, 910001, 910002, 920001)
is(icons(), 3, "Fähigkeiten, nicht Ränge gezählt")
is(v.pet.name.text, "Bruno (Katze)", "Name und Familie")
is(v.pet.line.text, "Stufe 20 · Treuestufe 2 · Ausbildungspunkte (TP): 100", "Zeile darunter")
ok(calls[#calls] == "pet", "Porträt des Pets")
know(900001, 910001)
is(icons(), 1, "eine lernbar")
total = 5
is(can(), "Braucht mehr Treue oder Stufen, um etwas zu lernen.", "zu wenig Punkte")
level, loyal = 60, "(Treuestufe 6) Bester Freund"
is(can(), "Hat zu wenig Ausbildungspunkte, um etwas zu lernen.", "zu wenig Punkte, Stufe und Treue am Ende")
loyal = "(Treuestufe 5) Treu"
is(can(), "Braucht mehr Treue oder Stufen, um etwas zu lernen.", "Treue fehlt noch")
loyal, level = "(Treuestufe 6) Bester Freund", 59
is(can(), "Braucht mehr Treue oder Stufen, um etwas zu lernen.", "Stufe fehlt noch")
loyal = nil
is(can(), "Braucht mehr Treue oder Stufen, um etwas zu lernen.", "Treue unbekannt")
is(v.pet.line.text, "Stufe 59 · Ausbildungspunkte (TP): 5", "und fehlt in der Zeile")
know(900001)
is(can(), "Kann schon alles, was du ihm beibringen kannst.", "hat alles")
know(930001)
is(can(), "Du kennst noch nichts, was dein Pet lernen kann.", "nur Fremdes bekannt")
know()
is(can(), "Du kennst noch nichts, was dein Pet lernen kann.", "nichts bekannt")
know(900001, 910001); training = false
is(can(), "Etwas beibringen kannst du erst mit der Wildtierausbildung.", "ohne Wildtierausbildung")
training, name = true, "Katze"; can()
is(v.pet.name.text, "Katze", "ohne eigenen Namen nur die Familie")
name = "Bruno"

-- ---- negative Punkte ----
total = -15; can()
ok(v.pet.line.text:find("(TP): 0", 1, true), "Kopf: 0 statt -15")
local row
for i = 1, v.rows.used do if v.rows.items[i].entry.state == "tp" then row = v.rows.items[i] end end
local tip
GameTooltip = setmetatable({ AddLine = function(_, t) tip = t end }, { __index = function() return function() end end })
row.scripts.OnEnter(row)
is(tip, "Zu wenig Ausbildungspunkte: kostet 10, dein Pet hat 0", "Tooltip der Zeile")

-- ---- Gruppen ----
level, total = 20, 20
know(900001, 900002, 910001, 920003, 910002, 930001, 930002)
can()
is(groups(), "Jetzt lernbar 3 Ränge, Pet-Stufe zu niedrig 1 Rang, Kann dein Pet schon 1 Rang, Für andere Familien 2 Ränge", "Gruppen")
ok(v.rows.used == 7, "sieben Zeilen")
total = 10; can()
is(groups(), "Jetzt lernbar 2 Ränge, Zu wenig Ausbildungspunkte 1 Rang, Pet-Stufe zu niedrig 1 Rang, Kann dein Pet schon 1 Rang, Für andere Familien 2 Ränge", "mit zu wenig Punkten")
v.show.no, v.show.ok = false, false
is(icons(), 2, "die Symbole bleiben, auch wenn die Gruppe abgewählt ist")
is(groups(), "Zu wenig Ausbildungspunkte 1 Rang, Pet-Stufe zu niedrig 1 Rang, Kann dein Pet schon 1 Rang", "abgewählt: samt Überschrift weg")
v.show.no, v.show.ok = true, true

-- ---- ohne Pet ----
local pet = PET
PET = {}
is(can(), "Ruf dein Pet, dann siehst du, was es lernen kann.", "ohne Pet")
ok(v.pet.name.text == "Kein Pet gerufen" and v.pet.line.text == "", "Platzhalter")
ok(v.groups.used == 0 and v.rows.used == 7, "Liste ohne Überschriften")
PET = pet

-- ---- gesehen ----
total = 100; can()
ok(NS.NewCount() == 1, "Reiter zu: Neues bleibt neu")   -- Beta; Gamma braucht Stufe 40
visible = true
parent.scripts.OnShow(parent)
ok(NS.NewCount() == 0, "Reiter offen: gesehen")
NS.char.known[920001] = "t"
NS.UpdateUpgrades()
ok(NS.NewCount() == 0, "kommt bei offenem Reiter etwas dazu, ist es auch gesehen")
ok(#ERRORS == 0, "keine Fehler")
