-- #229: Tiere, die der Spieler nicht angreifen kann (Reittiere beim Reitlehrer), zählen nicht als wild: keine Sichtung,
-- Fährte und Zelle, keine Zeilen im Tooltip (alles über ns.Excluded). Nichts wird gemerkt; unklare Werte schließen
-- nichts aus, und die Stammdaten gehen vor (#124). Die drei Reittiere von Zephras stehen in der Sperrliste.

local attack, npc, owner = true, 990201, false
NS.HasOwner = function() return owner end
local n = 0
local function newGuid() n = n + 1; return ("Creature-0-0-0-0-%d-%010d"):format(npc, n) end
local guid
function UnitIsPlayer() return false end
function UnitCreatureFamily() return "Weitschreiter", 12 end
function UnitCreatureType() return "Wildtier", 1 end
function UnitPlayerControlled() return false end
function UnitIsCharmed() return false end
function UnitClassification() return "normal" end
function UnitAttackSpeed() return 1.5 end
function UnitName() return "Testtier" end
function UnitLevel() return 8 end
function UnitGUID(u) return (u == "mouseover" or u == "target") and guid or nil end
function CheckInteractDistance() return true end
function UnitCanAttack(who, u)
  if attack == "fehler" then error("gibt es nicht") end
  if who == "player" and (u == "mouseover" or u == "target") then return attack end
  return true
end

local LEO, DUN, ZEPH = 1201, 1426, 2521   -- Schneeleopard, in den Stammdaten für Dun Morogh
local map = DUN
Login({ ui = { share = true },
  sights = { "267304;1;0;12;deDE;Himmelswindschreiter;1795945953;3462b2f4;1.5" },
  seenIn = { [267305] = "2521" }, loc = { [267306] = { [ZEPH] = "Qe" } } })
NS.CellHere = function() return map, "MN" end
NS.MyRep = function() return "3462b2f4" end

local function look(id, can)
  npc, attack = id, can
  guid = newGuid()
  FireEvent("UPDATE_MOUSEOVER_UNIT")
end
local function collected(id)
  return (NS.SeenBeast(id) or (NS.db.seenIn or {})[id] or (NS.db.loc or {})[id]) and true or false
end

-- 1. Sammeln über das echte Ereignis
look(990201, true)
ok(NS.SeenBeast(990201), "angreifbares Tier: Sichtung")
ok(NS.db.seenIn[990201], "angreifbares Tier: Fährte")
look(990202, false)
ok(not collected(990202), "nicht angreifbares Tier: weder Sichtung noch Fährte noch Zelle")
ok(not (NS.db.trackNames or {})[990202], "nicht angreifbares Tier: kein Fernname")
ok(NS.Excluded("mouseover", 990202, guid), "nicht angreifbares Tier: auch der Tooltip bekommt keine Zeilen")
ok(not (NS.db.owned or {})[990202], "nicht angreifbares Tier: nichts gemerkt")
ok(not NS.Blocked(990202, DUN), "nicht angreifbares Tier: nicht gesperrt")

-- 2. Wird es angreifbar, zählt es ab da
look(990202, true)
ok(NS.SeenBeast(990202), "dasselbe Tier, jetzt angreifbar: Sichtung")

-- 3. Unklar heißt wie bisher
look(990203, nil)
ok(NS.SeenBeast(990203), "kein Wert: wie bisher")
look(990204, "fehler")
ok(NS.SeenBeast(990204), "Fehler: wie bisher")
local clean = NS.clean
NS.clean = function(v, ...) if v == false and attack == false then return nil end return clean(v, ...) end
npc, attack, guid = 990205, false, newGuid()
ok(not NS.Excluded("mouseover", 990205, guid), "geheimer Wert: nicht ausgeschlossen")
NS.clean = clean
local keep = UnitCanAttack
UnitCanAttack = nil
look(990206, false)
ok(NS.SeenBeast(990206), "Funktion fehlt: wie bisher")
UnitCanAttack = keep

-- 4. Die Stammdaten gehen vor
npc, attack, guid = LEO, false, newGuid()
ok(not NS.Excluded("mouseover", LEO, guid), "Tier der Stammdaten auf dieser Karte: nicht ausgeschlossen")
map = 1411
ok(NS.Excluded("mouseover", LEO, newGuid()), "… auf einer anderen Karte schon")
map = DUN

-- 5. Ein nicht angreifbarer Begleiter mit Besitzerzeile wird weiter gemerkt
npc, attack, owner = 990207, false, true
guid = newGuid()
ok(NS.Excluded("mouseover", 990207, guid), "Begleiter: ausgeschlossen")
ok(NS.db.owned and NS.db.owned[990207], "Begleiter: gemerkt")
owner = false

-- 6. Sperrliste: die drei Reittiere, auch der Bestand
for _, id in ipairs({ 267304, 267305, 267306 }) do
  ok(NS.Blocked(id, ZEPH), "Reittier " .. id .. " auf Zephras gesperrt")
  ok(not collected(id), "Reittier " .. id .. " aus dem Bestand entfernt")
end
ok(not NS.Blocked(251661, ZEPH), "zähmbarer Windschreiter nicht gesperrt")
