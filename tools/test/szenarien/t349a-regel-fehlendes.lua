-- #349: Fähigkeiten, die weder Pet noch Jäger haben (Core/Upgrades.lua): der nächste passende Rang, vom Tier mit Zeichen,
-- vom Tierausbilder nur als Name. Erst, wenn die Wildtierausbildung mit dieser Familie offen war; nie am Pet-Rahmen.
-- lädt: UI/Widgets.lua
local D = NS.Data
local PET, level, free, trained, fam = { [1] = true }, 10, 20, true, 1
function UnitExists(unit) return unit == "pet" and next(PET) ~= nil end
function UnitLevel(unit) return unit == "pet" and level or 60 end
function UnitCreatureFamily() return "Testfamilie", fam end
function IsSpellKnown(id) return PET[id] == true end
function IsPlayerSpell(id) return id ~= 5149 or trained end
C_PetInfo = { GetPetTrainingPoints = function() return free, 0 end }

Login({})
for i = #D.abilities, 1, -1 do D.abilities[i] = nil end
-- Ränge: { Pet-Stufe, Preis }
local function ability(base, name, source, families, ranks)
  local a = { en = name, de = name, kind = #families > 0 and "family" or "general", source = source, families = families, teach = {}, ranks = {} }
  for i, r in ipairs(ranks) do a.ranks[i] = { id = base + i, rank = i, level = r[1], tp = r[2] } end
  D.abilities[#D.abilities + 1] = a
  return a
end
local DUCK = ability(900000, "Ducken", "tame", { 1, 2 }, { { 5, 8 }, { 15, 10 }, { 25, 12 } })
local HOWL = ability(910000, "Wutgeheul", "tame", { 1 }, { { 10, 10 }, { 24, 15 } })
local BITE = ability(920000, "Beißen", "tame", { 1, 2 }, { { 1, 1 }, { 8, 4 }, { 16, 7 }, { 24, 10 } })
local GROWL = ability(930000, "Knurren", "trainer", {}, { { 1, 0 }, { 10, 0 }, { 20, 0 } })
local ARMOR = ability(940000, "Natürliche Rüstung", "trainer", {}, { { 1, 1 }, { 12, 5 } })
local OTHER = ability(950000, "Panzerschild", "tame", { 21 }, { { 1, 1 } })
local LATER = ability(960000, "Spurt", "tame", { 1 }, { { 30, 15 } })
local FREEBIE = ability(970000, "Zwicken", "tame", { 2 }, { { 1 }, { 12 } })   -- Preis unbekannt
ability(980000, "Ältere Ausdauer", "trainer", {}, { { 1, 5 } })
D.abilities[#D.abilities + 1] = { en = "Tempo", de = "Tempo", kind = "trait", source = "tame", families = {}, teach = {}, ranks = { { id = 990001, rank = 1, level = 1 } } }

local function set(known, tp, lvl, pet)
  NS.char.known = {}
  for _, id in ipairs(known) do NS.char.known[id] = "t" end
  free, level, PET = tp or 20, lvl or 10, pet or { [1] = true }
  NS.UpdateUpgrades()
end
-- „Beißen:new1 Ducken:missing1 | Natürliche Rüstung“
local function list()
  local signs, trainer = NS.LearnList()
  local out = {}
  for i, u in ipairs(signs) do out[i] = u.name .. ":" .. u.state .. u.r.rank end
  return table.concat(out, " ") .. " | " .. table.concat(trainer, ", ")
end
local function is(want, msg) ok(list() == want, msg .. ": " .. list()) end
NS.char.trainingRead = { [1] = true, [2] = true }

-- ---- das Beispiel aus dem Issue: Wolf, Stufe 10, 20 Punkte, der Jäger kennt Beißen 1 und Knurren 2 ----
local PETGROWL = { [930001] = true }
set({ 920001, 930001, 930002 }, 20, 10, PETGROWL)
is("Beißen:new1 Knurren:ok2 Ducken:missing1 Wutgeheul:missing1 | Ältere Ausdauer, Natürliche Rüstung", "Wolf, 20 Punkte")
ok(NS.LearnCount() == 2, "lernbar sind zwei")
ok(#NS.UpgradeList() == 1 and NS.NewCount() == 1, "Tooltip des Pets: nur Knurren und eine neue Fähigkeit")
ok(NS.UpgradeText(DUCK, NS.UpgradeOf(DUCK)) == "Rang 1 fehlt dir", "Text: Rang 1 fehlt dir")
ok(NS.TrainerLine({ "A", "B" }):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") == "Beim Tierausbilder: A, B", "Zeile zum Tierausbilder")

-- ---- Punkte und Stufe ----
set({ 920001, 930001 }, 9, 10, PETGROWL)
is("Beißen:new1 Ducken:missing1 Knurren:lacking2 | Ältere Ausdauer, Natürliche Rüstung", "9 Punkte: Ducken ja, Wutgeheul nein; Knurren hat das Pet schon, also Symbol")
set({ 920001 }, 7, 10, PETGROWL)
ok(not list():find("Ducken", 1, true), "7 Punkte: kein Ducken")
set({}, 0, 10)
is(" | Knurren", "keine Punkte: nur, was nichts kostet")
set({}, 20, 4)
ok(not list():find("Ducken", 1, true) and not list():find("Spurt", 1, true), "Pet-Stufe reicht nicht: nichts")
set({}, 100, 16)
ok(list():find("Beißen:missing1", 1, true) and list():find("Ducken:missing1", 1, true), "der nächste Rang, nicht der höchste")

-- ---- Lernbares geht vor, bekannte Ränge zählen nicht als fehlend ----
set({ 900002 }, 20, 15)
ok(list():find("Ducken:new2", 1, true), "Rang 2 bekannt und bezahlbar: lernbar, nicht „Rang 1 fehlt dir“")
set({ 900002 }, 9, 15)
ok(list():find("Ducken:missing1", 1, true), "Rang 2 zu teuer, Rang 1 fehlt: „fehlt dir“")

-- ---- Familie, unbekannter Preis, unsichere Ränge, Angeborenes ----
ok(not list():find("Panzerschild", 1, true) and not list():find("Tempo", 1, true), "andere Familie und Angriffstempo: nie")
fam = 2; set({}, 0)
ok(list():find("Zwicken:missing1", 1, true) and not list():find("Wutgeheul", 1, true), "unbekannter Preis: erscheint auch ohne Punkte")
fam = 1
DUCK.ranks[1].conf = 2
set({}); ok(not list():find("Ducken", 1, true), "unsicherer Rang ohne Schalter: nicht")
NS.db.ui.showUncertain = true
set({}); ok(list():find("Ducken:missing1", 1, true), "mit Schalter: ja")
NS.db.ui.showUncertain, DUCK.ranks[1].conf = false, nil

-- ---- nur, wo es hingehört ----
set({}, 20, 10)
ok(NS.UpgradeSummary() == nil and NS.NewCount() == 0 and #NS.UpgradeList() == 0 and NS.LearnCount() == 0, "Pet-Rahmen, Tooltip, Begleiterfenster: nichts")
ok(NS.UpgradeOfSpell(900001) == nil, "Tooltip des Zaubers: nichts")

-- ---- Wildtierausbildung mit dieser Familie nie offen ----
NS.char.trainingRead = { [2] = true }
set({ 920001 }, 20, 10, PETGROWL)
is("Beißen:new1 | ", "andere Familie gelesen: nur Lernbares")
set({ 930001 }, 20, 10, PETGROWL)
ok(list():find("Knurren:lacking2", 1, true), "Rang des Pets bekannt: blauer Pfeil wie bisher")
-- Pet bringt Beißen 1 mit, der Jäger kennt es noch nicht
set({}, 20, 10, { [920001] = true })
is(" | ", "Rang des Pets unbekannt: kein „fehlt dir“")
NS.char.trainingRead = { [1] = true }
set({}, 20, 10, { [920001] = true })
ok(list():find("Beißen:lacking2", 1, true) and NS.UpgradeSummary() == "lacking", "Familie gelesen: der nächste Rang fehlt, auch am Pet-Rahmen")
trained = false; set({}, 20, 10)
is(" | ", "ohne Wildtierausbildung: nichts")
