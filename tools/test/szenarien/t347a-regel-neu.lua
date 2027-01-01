-- #347: Fähigkeiten, die das Pet noch gar nicht hat (Core/Upgrades.lua): neu lernbar mit dem höchsten passenden Rang, wenn
-- Familie, Stufe, Punkte und Lernstand passen. Ohne Wildtierausbildung gar kein Hinweis, auch keiner aus #340.
local D = NS.Data
local PET, level, total, spent, trained, fam = { [1] = true }, 40, 100, 0, true, 1
function UnitExists(unit) return unit == "pet" and next(PET) ~= nil end
function UnitLevel(unit) return unit == "pet" and level or 60 end
function UnitCreatureFamily() return "Testfamilie", fam end
function IsSpellKnown(id) return PET[id] == true end
C_PetInfo = { GetPetTrainingPoints = function() return total, spent end }
function IsPlayerSpell(id) if id == 5149 then return trained end return false end

Login({})
-- Alpha lernt jede Familie, Beta nur Familie 2; Ränge 1–5, der fünfte ohne Pet-Stufe
local function ability(base, name, kind, families)
  local a = { en = name, de = name, kind = kind, source = "tame", families = families, teach = {}, ranks = {
    { id = base + 1, rank = 1, level = 1, tp = 5 }, { id = base + 2, rank = 2, level = 20, tp = 10 },
    { id = base + 3, rank = 3, level = 30, tp = 25 }, { id = base + 4, rank = 4, level = 40, tp = 50 },
    { id = base + 5, rank = 5, tp = 80 } } }
  D.abilities[#D.abilities + 1] = a
  return a
end
local A, B = ability(900000, "Alpha", "all", {}), ability(910000, "Beta", "family", { 2 })
local function set(known, free, lvl, pet)
  NS.char.known = {}
  for _, id in ipairs(known) do NS.char.known[id] = "t" end
  total, spent, level, PET = free or 100, 0, lvl or 40, pet or { [1] = true }
  NS.UpdateUpgrades()
end
local function is(a, want, msg)
  local u = NS.UpgradeOf(a)
  local got = u and (u.state .. u.r.rank) or nil
  ok(got == want, msg .. " (" .. tostring(got) .. ")")
end
local ALL = { 900001, 900002, 900003, 900004, 900005 }

set(ALL); is(A, "new4", "alles bekannt: höchster passender Rang, nicht der ohne Pet-Stufe")
set(ALL, 30); is(A, "new3", "30 Punkte: Rang 3 zum vollen Preis")
set(ALL, 24); is(A, "new2", "24 Punkte: Rang 2")
set(ALL, 4); is(A, nil, "4 Punkte: nichts, auch kein „zu wenig TP“")
set(ALL, 0); is(A, nil, "keine Punkte: nichts")
set(ALL, 100, 29); is(A, "new2", "Pet Stufe 29: Rang 2")
set({ 900001 }); is(A, "new1", "nur Rang 1 bekannt: Rang 1, kein „fehlt dir“")
set({}); is(A, nil, "weder Pet noch Jäger kennt sie: nichts")
set({ 900005 }); is(A, nil, "nur der Rang ohne Pet-Stufe bekannt: nichts")
set({ 910001 }); is(B, nil, "fremde Familie: nichts")
fam = 2
set({ 910001 }); is(B, "new1", "passende Familie: neu")
fam = 1
A.ranks[2].conf = 2
set({ 900002 }); is(A, nil, "unsicherer Rang ohne Schalter: nichts")
NS.db.ui.showUncertain = true
set({ 900002 }); is(A, "new2", "mit Schalter: neu")
NS.db.ui.showUncertain, A.ranks[2].conf = false, nil
total = nil
NS.char.known = { [900001] = "t" }
C_PetInfo.GetPetTrainingPoints = function() return nil, nil end
NS.UpdateUpgrades(); is(A, nil, "Punkte unbekannt: nichts")
A.ranks[1].tp = 0
NS.UpdateUpgrades(); is(A, "new1", "Punkte unbekannt, Rang kostenlos: neu")
A.ranks[1].tp = 5
C_PetInfo.GetPetTrainingPoints = function() return total, spent end

-- negative Punkte: gerechnet genau, gezeigt 0
total, spent = 0, 15
ok(NS.FreePoints() == -15 and NS.ShownPoints(NS.FreePoints()) == 0 and NS.ShownPoints(7) == 7 and NS.ShownPoints(nil) == nil,
  "-15 Punkte: gezeigt wird 0")

-- Liste, Zahl und Text
fam = 2
set({ 900001, 900002, 910001 }, 100, 40, { [900001] = true })
local l = NS.LearnList()
ok(#l == 2 and l[1].a == B and l[1].state == "new" and l[2].a == A and l[2].state == "ok", "Liste: Neues vor höheren Rängen")
ok(NS.LearnCount() == 2 and #NS.UpgradeList() == 1, "zwei Fähigkeiten lernbar, ein Pfeil")
ok(NS.UpgradeText(B, NS.UpgradeOf(B)) == "Rang 1 lernbar", "Text: Rang 1 lernbar")
ok(NS.NewText(1) == "1 neue Fähigkeit lernbar" and NS.NewText(9) == "9 neue Fähigkeiten lernbar", "Zeile im Tooltip")
NS.db.ui.higherRanks = false
NS.UpdateUpgrades()
ok(NS.UpgradeOf(B) == nil and NS.NewCount() == 0 and NS.UpgradeSummary() == nil and #NS.UpgradeList() == 0, "Einstellung aus: keine Zeichen")
ok(#NS.LearnList() == 2 and NS.LearnCount() == 2, "Banner und Begleiterfenster rechnen weiter")
NS.db.ui.higherRanks = true

-- ohne Wildtierausbildung
trained = false
NS.UpdateUpgrades()
ok(NS.UpgradeOf(A) == nil and NS.UpgradeOf(B) == nil and NS.UpgradeSummary() == nil and #NS.LearnList() == 0 and NS.LearnCount() == 0,
  "ohne Wildtierausbildung: nichts, auch kein Pfeil")
ok(NS.UpgradeOfSpell(900001) == nil and not NS.HasBeastTraining(), "auch am Zauber nichts")
trained = true
FireEvent("SPELLS_CHANGED"); RunTimers(); RunTimers()
ok(NS.UpgradeSummary() == "ok" and #NS.LearnList() == 2, "gelernt: sofort da")
trained = nil
NS.UpdateUpgrades()
ok(NS.HasBeastTraining() and #NS.LearnList() == 2, "Client antwortet nicht: alles wie sonst")
IsPlayerSpell = function() error("x") end
ok(NS.HasBeastTraining(), "Abfrage scheitert: ebenso")
IsPlayerSpell = nil
ok(NS.HasBeastTraining(), "Abfrage fehlt: ebenso")
