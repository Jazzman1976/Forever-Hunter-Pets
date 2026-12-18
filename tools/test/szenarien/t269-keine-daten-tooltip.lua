-- lädt: UI/Tooltip.lua
-- #269: Im Komplettmodus schwieg der Tier-Tooltip, wenn niemand weiß, was ein Tier lehrt, und keine der goldenen Zeilen
-- passt – etwa wenn es nur fremde Zähmungen mit einem unbekannten Zauber gibt (#114). Jetzt steht dort „Keine Daten“
-- wie im Entdeckermodus bei „Tier gefunden“ (#173) und im Reiter „Gebiet“. Nur bei einem wilden Tier unter der Maus.
-- Riesiger Waldschreiter (2323) lehrt nach den Stammdaten Ducken 2 (1753) und lebt im Dämmerwald (1439).
local L = NS.L
local MAP, DUCK2, UNKNOWN_SPELL = 1439, 1753, 999901
local TEACHES, UNKNOWN, NODATA, PROOF, NOTHING = 2323, 990801, 990802, 990803, 990804

-- Tooltip des Spiels: Die Rückmeldung nach dem Aufbau (TooltipDataProcessor) merkt sich das Szenario, die Zeilen auch
local post
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) post = fn end }
Enum = Enum or {}
Enum.TooltipDataType = Enum.TooltipDataType or { Unit = 2 }
local lines = {}
GameTooltip = setmetatable({ AddLine = function(_, t) lines[#lines + 1] = t end },
  { __index = function() return function() end end })

-- die Einheit unter der Maus
local npc, family, n, guid = TEACHES, 12, 0, nil
function UnitIsPlayer() return false end
function UnitCreatureFamily() if family then return "Weitschreiter", family end return nil end
function UnitCreatureType() return "Wildtier", 1 end
function UnitPlayerControlled() return false end
function UnitIsCharmed() return false end
function UnitClassification() return "normal" end
function UnitAttackSpeed() return 2 end
function UnitName() return "Testtier" end
function UnitLevel() return 30 end
function UnitGUID(u) return (u == "mouseover" or u == "target") and guid or nil end
function CheckInteractDistance() return true end
function UnitCanAttack() return true end
NS.HasOwner = function() return false end

-- fremde Zähmungen: UNKNOWN zeigt bei 3 Meldern nur einen Zauber, den keine Fähigkeit kennt; PROOF bei einem Melder
-- Ducken 2 (unter der Schwelle); NOTHING bei 3 Meldern gar nichts (lehrt nichts)
local obs, via, i = {}, {}, 0
local function foreign(id, rep, spell)
  i = i + 1
  obs[#obs + 1] = ("%d;30;%s;;%d;%s"):format(id, spell or "", 1792000000 + i, rep)
  via[rep] = "e" .. rep:sub(2)
end
for _, rep in ipairs({ "a0000001", "a0000002", "a0000003" }) do
  foreign(UNKNOWN, rep, UNKNOWN_SPELL)
  foreign(NOTHING, rep)
end
foreign(PROOF, "a0000001", DUCK2)

ForeverHunterPetsCharDB = { discover = false, modeChosen = true, loc = {}, seenIn = {} }
Login({ obs = obs, via = via, ui = { showUncertain = false } })
NS.CellHere = function() return MAP, "MN" end
ok(post ~= nil, "Tooltip eingehängt")
ok(not NS.Discovering(), "Komplettmodus")

local function hover(id, fam)
  npc, family = id, fam == nil and 12 or fam or nil
  n = n + 1
  guid = ("Creature-0-0-0-0-%d-%010d"):format(id, n)
  lines = {}
  post(GameTooltip, { guid = guid })
  return lines
end
local function count(t, text)
  local c = 0
  for _, l in ipairs(t) do if l == text then c = c + 1 end end
  return c
end
local HEAD, NODATA_LINE = "Forever Hunter Pets", NS.NoData()
local MISSING = L["No hunter knows yet what this beast teaches. Tame it and help!"]
local MORE = L["Hunters need more proof of what this beast teaches. Tame it!"]

-- 1. nur fremde Zähmungen mit unbekanntem Zauber: Kopfzeile und „Keine Daten“, keine goldene Zeile
local t = hover(UNKNOWN)
ok(count(t, HEAD) == 1, "unbekannter Zauber: Kopfzeile")
ok(count(t, NODATA_LINE) == 1, "unbekannter Zauber: Keine Daten")
ok(count(t, MISSING) == 0 and count(t, MORE) == 0, "unbekannter Zauber: keine goldene Zeile")

-- 2. ohne jede Zähmung und ohne Daten: goldene Zeile #23, kein „Keine Daten“
t = hover(NODATA)
ok(count(t, MISSING) == 1, "nichts bekannt: goldene Zeile #23")
ok(count(t, NODATA_LINE) == 0, "nichts bekannt: kein Keine Daten")

-- 3. bekannter Rang unter der Schwelle: goldene Zeile #40, kein „Keine Daten“
t = hover(PROOF)
ok(count(t, MORE) == 1, "unter der Schwelle: goldene Zeile #40")
ok(count(t, NODATA_LINE) == 0, "unter der Schwelle: kein Keine Daten")

-- 4. Tier mit Rang und Tier, das nichts lehrt: kein „Keine Daten“
t = hover(TEACHES)
ok(#t > 0 and count(t, NODATA_LINE) == 0, "Tier mit Rang: Zeilen, kein Keine Daten")
t = hover(NOTHING)
ok(count(t, L["teaches nothing"]) == 1, "lehrt nichts: Zeile")
ok(count(t, NODATA_LINE) == 0, "lehrt nichts: kein Keine Daten")

-- 5. keine Familie, also kein wildes Tier (Wache, Händler): kein Block
t = hover(UNKNOWN, false)
ok(#t == 0, "kein wildes Tier: keine Zeilen (" .. #t .. ")")

-- 6. Entdeckermodus, „Tier gefunden“ (eigene Zelle): „Keine Daten“ genau einmal, wie bisher (#173)
NS.char.discover = true
NS.db.loc = NS.db.loc or {}
NS.db.loc[UNKNOWN] = { [MAP] = "MN" }
NS.char.loc[UNKNOWN] = { [MAP] = "MN" }
ok(NS.Discovering(), "Entdeckermodus")
ok(NS.BeastStatus(UNKNOWN, MAP) == "found", "Tier gefunden (" .. tostring(NS.BeastStatus(UNKNOWN, MAP)) .. ")")
t = hover(UNKNOWN)
ok(count(t, NODATA_LINE) == 1, "Entdeckermodus: Keine Daten genau einmal (" .. count(t, NODATA_LINE) .. ")")

-- 7. #183: mit Wildtierkunde studiert, ohne Zähmung. Weiß niemand, was es lehrt, gelten dieselben Zeilen wie bei
-- „Tier gefunden“: goldene Zeile, sonst „Keine Daten“ (vorher stand nur „Tier studiert“ da)
NS.db.lore, NS.char.lore = {}, {}
for _, id in ipairs({ NODATA, PROOF, UNKNOWN, TEACHES }) do
  NS.db.loc[id] = { [MAP] = "MN" }
  NS.char.loc[id] = { [MAP] = "MN" }
  NS.db.lore[id], NS.char.lore[id] = true, true
end
ok(NS.BeastStatus(NODATA, MAP) == "known", "Wildtierkunde: Tier studiert")
t = hover(NODATA)
ok(count(t, MISSING) == 1 and count(t, NODATA_LINE) == 0, "studiert, nichts bekannt: goldene Zeile #23")
t = hover(PROOF)
ok(count(t, MORE) == 1 and count(t, NODATA_LINE) == 0, "studiert, unter der Schwelle: goldene Zeile #40")
t = hover(UNKNOWN)
ok(count(t, NODATA_LINE) == 1 and count(t, MISSING) == 0, "studiert, nur unbekannter Zauber: Keine Daten")
t = hover(TEACHES)
ok(count(t, MISSING) == 0 and count(t, MORE) == 0 and count(t, NODATA_LINE) == 0, "studiert, Lehre bekannt: keine Lückenzeile")
ok(NS.StatusHint("known", MAP, NODATA) == L["Tame it to find out its abilities."], "Reiter Gebiet: studiert ohne Lehre → zähmen")
ok(NS.StatusHint("known", MAP, TEACHES) == nil, "Reiter Gebiet: studiert mit Lehre → kein Hinweis")
