-- #349: Kopf von „Ausbildung“: dieselben Einträge wie im Banner, „Kann jetzt lernen“, „Fehlt dir noch“, Tierausbilder und
-- Hinweis auf „Fähigkeiten“; Umbruch, Höhe, Klicks auch mit Filtern. Die Fälle der Skizze.
-- lädt: UI/Widgets.lua UI/MapCanvas.lua UI/Abilities.lua UI/Training.lua UI/Main.lua
local D = NS.Data
NS.CONTENT_W, NS.CONTENT_H = 876, 576
GameFontHighlight, GameFontHighlightSmall, GameFontNormal, GameFontNormalLarge, GameFontDisable, GameFontDisableSmall = {}, {}, {}, {}, {}, {}
local PET, level, total, fam, training, called = { [930001] = true }, 10, 20, 1, true, true
function UnitExists(unit) return unit == "pet" and called end
function UnitLevel(unit) return unit == "pet" and level or 60 end
function UnitName() return "Bruno" end
function UnitCreatureFamily() return "Wolf", fam end
function IsSpellKnown(id) return PET[id] == true end
function IsPlayerSpell(id) return id ~= 5149 or training end
C_PetInfo = { GetPetTrainingPoints = function() return total, 0 end, GetPetLoyalty = function() return "(Treuestufe 2) x" end }
Login({})
for i = #D.abilities, 1, -1 do D.abilities[i] = nil end
local function ability(base, name, source, ranks, families)
  local a = { en = name, de = name, kind = families and "family" or "general", source = source, families = families or {}, teach = {}, ranks = {} }
  for i, r in ipairs(ranks) do a.ranks[i] = { id = base + i, rank = i, level = r[1], tp = r[2] } end
  D.abilities[#D.abilities + 1] = a
  return a
end
local DUCK = ability(900000, "Ducken", "tame", { { 5, 8 } }, { 1, 2 })
ability(910000, "Wutgeheul", "tame", { { 10, 10 } }, { 1 })
local BITE = ability(920000, "Beißen", "tame", { { 1, 1 }, { 8, 4 } }, { 1, 2 })
ability(930000, "Knurren", "trainer", { { 1, 0 }, { 10, 0 } })
ability(940000, "Natürliche Rüstung", "trainer", { { 1, 1 } })
ability(950000, "Große Ausdauer", "trainer", { { 1, 5 } })
NS.char.trainingRead = { [1] = true }

local pane = CreateFrame()
pane.IsVisible = function() return true end
local v = NS.BuildTraining(pane)
local p = v.pet
p.SetHeight = function(self, h) self.h = h end
local function plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function names(icons)
  local out = {}
  for i = 1, icons.used do out[i] = icons.items[i].u.name end
  return table.concat(out, ", ")
end
local function draw(known, tp, lvl)
  NS.char.known = {}
  for _, id in ipairs(known) do NS.char.known[id] = "t" end
  total, level = tp, lvl or 10
  NS.UpdateUpgrades()
  return (p.can.text ~= "" and p.can.text or "–") .. " | " .. names(p.nowIcons) .. " | " .. (p.lack.shown and p.lack.text or "–")
    .. " | " .. (p.trainer.shown and plain(p.trainer.text) or "–") .. " | " .. (p.more.shown and plain(p.more.text.text) or "–")
end
local function is(got, want, msg) ok(got == want, msg .. ": " .. tostring(got)) end
local TRAINER, MORE = "Beim Tierausbilder: Große Ausdauer, Natürliche Rüstung", "Was dir sonst noch fehlt, findest du unter Fähigkeiten."

-- ---- die Fälle der Skizze ----
is(draw({ 920001, 930001, 930002 }, 20), "– | Beißen, Knurren | Fehlt dir noch: Ducken, Wutgeheul | " .. TRAINER .. " | " .. MORE, "20 Punkte")
ok(names(p.lackIcons) == "Ducken, Wutgeheul" and p.lackIcons.items[1].sign.glow.shown, "blaue Pfeile an den Symbolen darunter")
local list, trainer = NS.LearnList()
ok(#list == p.nowIcons.used + p.lackIcons.used and #trainer == 2, "dieselben Einträge wie im Banner")
ok(p.h == 68 + (20 + 42 + 4) * 2 + 14 + 6 + 16 + 8, "Kopf wächst mit dem Inhalt: " .. p.h)
PET = { [930002] = true }
is(draw({ 930001, 930002 }, 9), "Du kennst gerade nichts, was es jetzt lernen kann. |  | Fehlt dir noch: Beißen, Ducken | " .. TRAINER .. " | " .. MORE, "9 Punkte, nichts lernbar")
is(draw({ 920001, 930001, 930002 }, 7), "– | Beißen | – | " .. TRAINER .. " | " .. MORE, "7 Punkte")
PET = {}
is(draw({ 930001 }, 0, 7), "– | Knurren | – | – | " .. MORE, "frisch gezähmt: nur, was nichts kostet")
NS.char.trainingRead = {}
is(draw({}, 20), "Öffne einmal die Wildtierausbildung, dann siehst du hier, was dir noch fehlt. |  | – | – | –", "nie geöffnet")
is(draw({ 920001 }, 20), "Öffne einmal die Wildtierausbildung, dann siehst du hier, was dir noch fehlt. | Beißen | – | – | –", "nie geöffnet, aber etwas ist lernbar")
NS.char.trainingRead = { [1] = true }
fam = 2
ok(draw({}, 20):find("^Öffne einmal"), "andere Familie: auch einmal öffnen")
fam = 1
training = false
is(draw({}, 20), "Etwas beibringen kannst du erst mit der Wildtierausbildung. |  | – | – | –", "ohne Wildtierausbildung")
training, called = true, false
is(draw({}, 20), "Ruf dein Pet, dann siehst du, was es lernen kann. |  | – | – | –", "ohne Pet")
ok(p.h == 74, "Platzhalter so hoch wie bisher")
called, PET = true, { [930002] = true, [900001] = true, [910001] = true, [920002] = true, [940001] = true, [950001] = true }
is(draw({ 900001, 910001, 920001, 920002, 930001, 930002, 940001, 950001 }, 20), "Kann schon alles, was du ihm beibringen kannst. |  | – | – | " .. MORE, "nichts mehr offen")

-- ---- viele Symbole: Umbruch ab dem zwölften ----
PET = { [930001] = true }
local known = {}
for i = 1, 12 do ability(960000 + i * 100, "Viele" .. i, "tame", { { 1, 1 } }); known[i] = 960001 + i * 100 end
draw(known, 20)
ok(p.nowIcons.used == 12 and p.h == 68 + 20 + 84 + 4 + 20 + 42 + 4 + 20 + 16 + 8, "zwölf: zweite Reihe, Höhe " .. p.h)
for _ = 1, 12 do D.abilities[#D.abilities] = nil end

-- ---- Klick auf „Kann jetzt lernen“ ----
draw({ 920001, 920002, 930001, 930002 }, 20)
p.nowIcons.items[1].scripts.OnClick(p.nowIcons.items[1], "LeftButton")
ok(v.selected.r == BITE.ranks[2], "wählt den Rang links")
v.show.ok, NS.char.filters.training.ok = false, false
v:Render()
ok(v.selected == nil or v.selected.r ~= BITE.ranks[2], "Gruppe abgewählt: nicht in der Liste")
p.nowIcons.items[1].scripts.OnClick(p.nowIcons.items[1], "LeftButton")
ok(v.selected.r == BITE.ranks[2] and v.show.ok and NS.char.filters.training.ok == nil, "der Klick holt die Gruppe zurück")

-- ---- Klick auf „Fehlt dir noch“ und auf den Hinweis ----
local va = NS.BuildAbilities(CreateFrame())
local view
NS.frame = { IsShown = function() return true end, abilities = va, ShowView = function(key) view = key; NS.db.ui.view = key end }
local duck = p.lackIcons.items[1]
ok(duck.u.a == DUCK, "erstes fehlendes: Ducken")
va.show.known = false; NS.char.filters.show.known = false
duck.scripts.OnClick(duck, "LeftButton")
ok(view == "abilities" and va.selected.r == DUCK.ranks[1], "öffnet „Fähigkeiten“ mit dem Rang")
ok(va.show.known == false, "ein Filter, der ihn nicht verdeckt, bleibt")
va.show.unavailable = false; NS.char.filters.show.unavailable = false
va.fam = 99; NS.char.filters.fam = 99
va:ApplyFilter()
ok(va.selected == nil or va.selected.r ~= DUCK.ranks[1], "jetzt verdeckt")
duck.scripts.OnClick(duck, "LeftButton")
ok(va.selected.r == DUCK.ranks[1], "verdeckt: der Klick zeigt ihn trotzdem")
ok(va.show.known and va.show.unavailable and va.fam == nil and va.zone == nil and NS.char.filters.fam == nil and next(NS.char.filters.show) == nil, "Filter zurückgesetzt")
view = nil
NS.TourStep = function() return 1 end
NS.db.ui.view = "training"
duck.scripts.OnClick(duck, "LeftButton")
ok(view == nil, "während der Tour passiert nichts")
NS.TourStep = nil
p.more.scripts.OnClick(p.more)
ok(view == "abilities", "der Hinweis öffnet den Reiter")
ok(#ERRORS == 0, "keine Fehler: " .. tostring(ERRORS[1]))
