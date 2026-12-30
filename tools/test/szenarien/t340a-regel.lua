-- #340: Welcher Hinweis auf einen höheren Rang gilt (Core/Upgrades.lua): lernbar vor „fehlt dir“ vor „zu wenig TP“, je
-- der höchste passende Rang; nichts ohne Pet, ohne passende oder bekannte Stufe, ohne Lernstand und mit Einstellung aus.
local D = NS.Data

-- aktives Pet: Zauber-IDs, Stufe, Punkte
local PET, level, total, spent, combat = {}, 40, 100, 0, false
function UnitExists(unit) return unit == "pet" and next(PET) ~= nil end
function UnitLevel(unit) return unit == "pet" and level or 60 end
function UnitCreatureFamily() return "Testfamilie", 1 end
function IsSpellKnown(id) return PET[id] == true end
function InCombatLockdown() return combat end
C_PetInfo = { GetPetTrainingPoints = function() return total, spent end }

Login({})
-- eine eigene Fähigkeit: Ränge 1–5, der fünfte ohne bekannte Pet-Stufe, Preise 5, 10, 25, 50
local A = { en = "Test", de = "Test", kind = "all", source = "tame", families = {}, teach = {}, ranks = {
  { id = 900001, rank = 1, level = 1, tp = 5 }, { id = 900002, rank = 2, level = 20, tp = 10 },
  { id = 900003, rank = 3, level = 30, tp = 25 }, { id = 900004, rank = 4, level = 40, tp = 50 },
  { id = 900005, rank = 5, tp = 80 } } }
D.abilities[#D.abilities + 1] = A
local function state(known, free, lvl, pet)
  NS.char.known = {}
  for _, n in ipairs(known) do NS.char.known[900000 + n] = "t" end
  PET = pet or { [900001] = true }
  level, total = lvl or 40, free or 100
  NS.UpdateUpgrades()
  local u = NS.UpgradeOf(A)
  return u and (u.state .. u.r.rank) or nil
end
local function is(got, want, msg) ok(got == want, msg .. " (" .. tostring(got) .. ")") end

is(state({ 1, 2, 3, 4 }), "ok4", "alles bekannt, genug Punkte: höchster Rang lernbar")
is(state({ 1, 2, 3, 4 }, 20), "ok3", "20 Punkte: Rang 3 (25 minus 5) lernbar, nicht Rang 4")
is(state({ 1, 2, 3, 4 }, 4), "tp4", "4 Punkte: zu wenig für jeden, genannt wird der höchste")
is(state({ 1, 2, 3, 4 }, 100, 30), "ok3", "Pet Stufe 30: Rang 4 zählt noch nicht")
is(state({ 1, 2, 3, 4 }, 100, 19), nil, "Pet Stufe 19: nichts")
is(state({ 1 }), "lacking4", "nur Rang 1 bekannt: der höchste fehlende")
is(state({ 1, 2, 3 }), "ok3", "lernbar geht vor „fehlt dir“")
is(state({ 1 }, 20), "lacking3", "20 Punkte: Rang 3 fehlt, Rang 4 wäre zu teuer")
is(state({ 1 }, 45), "lacking4", "45 Punkte: reichen genau für Rang 4 (50 minus 5)")
is(state({ 1 }, 4), "tp4", "fehlt, aber zu wenig Punkte: kein „fehlt dir“, nur „zu wenig TP“")
is(state({ 1, 2, 3 }, 0), "tp3", "zu wenig Punkte für alles: genannt wird der Rang, den der Jäger kennt")
is(state({}, 0), nil, "leerer Lernstand und keine Punkte: kein Hinweis")
is(state({ 1, 2, 4 }, 0), "tp4", "Rang 3 fehlt, Rang 4 bekannt: nicht nach Rang 3 suchen")
is(state({ 1, 4 }, 100, 30), "lacking3", "Rang 4 bekannt, Stufe reicht nur für 3: Rang 3 fehlt")
is(state({}), nil, "leerer Lernstand: kein „fehlt dir“")
is(state({ 1 }, 100, 40, { [900002] = true }), nil, "Rang des Pets nicht im Lernstand: kein „fehlt dir“")
is(state({ 1, 2, 3, 4 }, 100, 60, { [900004] = true }), nil, "Rang 5 ohne Pet-Stufe: kein Hinweis")
is(state({ 1, 2, 3, 4 }, 100, 40, { [1] = true }), nil, "Pet hat die Fähigkeit nicht: kein Hinweis")
is(state({ 1, 2, 3, 4 }, 100, 40, {}), nil, "kein Pet: kein Hinweis")

-- unbekannte Kosten: lernbar wie im Reiter „Ausbildung“; unbekannte Punkte: keine Aussage
A.ranks[4].tp = nil
is(state({ 1, 2, 3, 4 }, 0), "ok4", "Kosten unbekannt: lernbar")
A.ranks[4].tp = 50
C_PetInfo.GetPetTrainingPoints = function() return nil, nil end
is(state({ 1, 2, 3, 4 }), nil, "Punkte unbekannt: weder lernbar noch zu wenig")
C_PetInfo.GetPetTrainingPoints = function() return total, spent end

-- unsicherer Rang nur mit dem Schalter
A.ranks[4].conf = 2
local TWO = { [900002] = true }
is(state({ 1, 2 }, 100, 40, TWO), "lacking3", "unsicherer Rang 4 ohne Schalter: zählt nicht")
NS.db.ui.showUncertain = true
is(state({ 1, 2 }, 100, 40, TWO), "lacking4", "mit Schalter: zählt")
ok(NS.UpgradeText(A, NS.UpgradeOf(A)) == "Rang 4? fehlt dir", "unsicherer Rang trägt sein „?“")
NS.db.ui.showUncertain = false
A.ranks[4].conf = nil

-- Texte
state({ 1, 2, 3, 4 })
ok(NS.UpgradeText(A, NS.UpgradeOf(A)) == "Rang 4 lernbar", "Text: lernbar")
state({ 1 })
ok(NS.UpgradeText(A, NS.UpgradeOf(A)) == "Rang 4 fehlt dir", "Text: fehlt dir")
state({ 1, 2, 3, 4 }, 0)
ok(NS.UpgradeText(A, NS.UpgradeOf(A)) == "Rang 4: zu wenig TP", "Text: zu wenig TP")
ok(#NS.UpgradeList() == 0 and NS.UpgradeSummary() == nil, "„zu wenig TP“: weder Liste noch Zeichen fürs Pet")
state({ 1 }, 0)
ok(#NS.UpgradeList() == 0 and NS.UpgradeSummary() == nil, "Rang fehlt, keine Punkte: weder Liste noch Zeichen")
state({ 1 })
ok(#NS.UpgradeList() == 1 and NS.UpgradeSummary() == "lacking", "„fehlt dir“: Liste und Zeichen")
ok(NS.UpgradeOfSpell(900001) ~= nil and NS.UpgradeOfSpell(900002) == nil, "Zauber: nur der Rang, den das Pet hat")

-- im Kampf bleibt der Stand, danach kommt der neue
local calls = 0
NS.OnUpgradesChanged(function() calls = calls + 1 end)
combat = true
NS.char.known = { [900001] = "t", [900002] = "t", [900003] = "t", [900004] = "t" }
NS.UpdateUpgrades()
ok(NS.UpgradeSummary() == "lacking" and calls == 0, "im Kampf: letzter Stand")
combat = false
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
ok(NS.UpgradeSummary() == "ok" and calls >= 1, "nach dem Kampf nachgeholt")
-- Ereignisse: mehrere, ein Durchlauf
RunTimers(); RunTimers(); calls = 0
level = 19
FireEvent("UNIT_LEVEL", "pet"); FireEvent("UNIT_PET_TRAINING_POINTS"); FireEvent("UNIT_LEVEL", "player")
RunTimers()
ok(NS.UpgradeSummary() == nil and calls == 1, "Stufe und Punkte zusammen: ein Durchlauf")
level = 40
FireEvent("SPELLS_CHANGED"); RunTimers(); RunTimers()
ok(NS.UpgradeSummary() == "ok", "SPELLS_CHANGED rechnet neu")

-- Einstellung
ok(NS.db.ui.higherRanks == true, "Einstellung standardmäßig an")
NS.db.ui.higherRanks = false
NS.UpdateUpgrades()
ok(NS.UpgradeOf(A) == nil and NS.UpgradeSummary() == nil, "Einstellung aus: kein Hinweis")
