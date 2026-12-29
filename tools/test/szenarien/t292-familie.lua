-- #292: Spezialisierung und Ernährung der Familie aus dem Tooltip nach Wildtierkunde. Zeilen auf Deutsch und
-- Englisch, Nahrungsarten fest übersetzt (gespeichert als englischer Schlüssel), unbekanntes Wort bleibt als Text,
-- geheimer Wert und Kampf lesen nichts; Stammdaten gehen vor. Dazu der Weg über den Zauber wie in t183.
-- Riesiger Waldschreiter (2323), Familie Weitschreiter (12).
local de = NS.Locales.deDE
local lines = {}
C_TooltipInfo = { GetUnit = function(unit) if unit == "target" then return { lines = lines } end end }
local function tip(...)
  lines = {}
  for i, t in ipairs({ ... }) do lines[i] = { leftText = t, type = 0 } end
end

-- Ziel und Aura wie in t183
local guid, n = nil, 0
function UnitIsPlayer() return false end
function UnitCreatureFamily() return "Weitschreiter", 12 end
function UnitCreatureType() return "Wildtier", 1 end
function UnitPlayerControlled() return false end
function UnitIsCharmed() return false end
function UnitClassification() return "normal" end
function UnitName() return "Testtier" end
function UnitLevel() return 30 end
function UnitGUID(u) return u == "target" and guid or nil end
function UnitCanAttack() return true end
NS.HasOwner = function() return false end
C_UnitAuras = { GetAuraDataByIndex = function(unit, i, filter)
  if unit == "target" and filter == "HARMFUL" and i == 1 then return { spellId = 1462, sourceUnit = "player" } end
end }
ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = {}, seenIn = {} }
Login()
NS.CellHere = function() return 1439, "MN" end

-- Nahrungsarten
local d = NS.ParseDiet("Fleisch, Fisch und Obst")
ok(table.concat(d, ",") == "Meat,Fish,Fruit", "deutsch mit „und“: " .. table.concat(d, ","))
d = NS.ParseDiet("Meat, Fish, Fungus, Bread, Cheese")
ok(table.concat(d, ",") == "Meat,Fish,Fungus,Bread,Cheese", "englisch")
d = NS.ParseDiet("Pilze, Kekse")
ok(d[1] == "Fungus" and d[2] == "Kekse", "unbekanntes Wort bleibt als Text")

-- so tun, als wäre die Familie noch unbekannt; die Stammdaten kennen Ernährung und Spezialisierung seit 1.10.0
NS.Data.families[12].diet, NS.Data.families[12].specDe, NS.Data.families[12].specEn = nil, nil, nil

-- Lesen über den Zauber
local famInfo = function() return NS.db.famInfo and NS.db.famInfo[12] end
tip("Riesiger Waldschreiter", "Zähmbar", "Spezialisierung: Standard", "Ernährung: Fleisch, Obst")
guid = "Creature-0-0-0-0-2323-0000000001"
-- Das Studieren zeichnet die Reiter sofort neu: Dann muss die Ernährung schon gespeichert sein (Befund des Maintainers,
-- 20.12.2026: sonst blieb „Ernährung: unbekannt“ stehen, bis etwas anderes neu zeichnete)
local dietAtRedraw
NS.OnShowConfChanged(function() dietAtRedraw = NS.FamilyInfo(12).diet end)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 1462)
ok(dietAtRedraw ~= nil, "beim Neuzeichnen nach dem Studieren ist die Ernährung schon da")
ok(NS.Studied(2323), "Wildtierkunde: studiert")
ok(famInfo() and famInfo().diet == "Meat,Fruit" and famInfo().spec.deDE == "Standard", "Ernährung und Spezialisierung gespeichert")
local info = NS.FamilyInfo(12)
ok(info.diet == de["Meat"] .. ", " .. de["Fruit"] and info.spec == "Standard", "angezeigt in der Sprache des Spielers: " .. tostring(info.diet))
ok(NS.FamilyInfo(9999).diet == nil and NS.FamilyInfo(nil).spec == nil, "ohne Lesung: nichts (die Ansicht zeigt „unbekannt“)")

-- wie im Spiel: Bezeichnungen gelb gefärbt, dazu Quest-Zeilen und Zeilen anderer Addons (Befund des Maintainers,
-- 20.12.2026: mit Farbcodes wurde nie etwas gespeichert)
NS.db.famInfo = nil
tip("Egelpirscher", "Stufe 21", "Wildtier", "|cff00ff00Zähmbar|r", "|cffffd100Spezialisierung:|r Standard",
  "|cffffd100Ernährung:|r Fleisch", "|cffffd100Alchimistische Gefahren|r", "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t Intakte Pirscherdrüse: 1/1",
  "Forever Hunter Pets", "Tier studiert")
ok(NS.NoteFamilyLore("target", 12) and famInfo().diet == "Meat" and famInfo().spec.deDE == "Standard",
  "gefärbte Bezeichnungen, Quest- und Addon-Zeilen: gelesen")

-- die Zeilen kommen erst nach der Aura: kurz danach noch einmal lesen und neu zeichnen
NS.db.famInfo = nil
tip("Riesiger Waldschreiter", "Zähmbar")
local redraws = 0
NS.OnShowConfChanged(function() redraws = redraws + 1 end)
guid = "Creature-0-0-0-0-2323-0000000002"
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 1462)
ok(famInfo() == nil, "sofort: noch keine Zeilen")
local r0 = redraws
tip("Riesiger Waldschreiter", "Zähmbar", "Spezialisierung: Standard", "Ernährung: Fisch")
RunTimers()
ok(famInfo() and famInfo().diet == "Fish", "kurz danach gelesen")
ok(redraws == r0 + 1, "und einmal neu gezeichnet")
RunTimers()
ok(redraws == r0 + 1, "danach nicht noch einmal")

-- englische Zeilen, geheimer Wert, Kampf
NS.db.famInfo = nil
tip("Diet: Meat", "Specialization: Standard")
ok(NS.NoteFamilyLore("target", 12) and famInfo().diet == "Meat", "englische Zeilen")
NS.db.famInfo = nil
local secret = "Ernährung: Fisch"
SECRETS[secret] = true
tip(secret)
ok(not NS.NoteFamilyLore("target", 12) and famInfo() == nil, "geheimer Wert: nichts gespeichert")
tip("Ernährung: Fisch")
InCombatLockdown = function() return true end
ok(not NS.NoteFamilyLore("target", 12) and famInfo() == nil, "im Kampf: nichts gelesen")
InCombatLockdown = function() return false end
tip("Zähmbar")
ok(not NS.NoteFamilyLore("target", 12) and famInfo() == nil, "ohne die Zeilen: nichts")

-- Stammdaten gehen vor
tip("Ernährung: Fleisch")
NS.NoteFamilyLore("target", 12)
NS.Data.families[12].diet = { "Fish" }
NS.Data.families[12].specDe = "Wild"
info = NS.FamilyInfo(12)
ok(info.diet == de["Fish"] and info.spec == "Wild", "Stammdaten vor der eigenen Lesung")
