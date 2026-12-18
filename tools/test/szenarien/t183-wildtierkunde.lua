-- #183: Wildtierkunde als zweiter Weg zu „Tier studiert“. Erkannt am erfolgreichen Zauber (1462), Beleg ist die Aura
-- 1462 vom Spieler auf dem Ziel (Probe vom 16.12.2026). Nur draußen, ohne Kampf, an wilden Tieren. Gespeichert wird
-- lore[npc] je Charakter und fürs Konto, dazu Zelle und seenIn; die Rückmeldung kommt einmal, nur im Entdeckermodus.
-- Riesiger Waldschreiter (2323) lehrt nach den Stammdaten Ducken 2 und lebt im Dämmerwald (1439).
local L = NS.L
local de = NS.Locales.deDE
local MAP, CELL = 1439, "MN"
local TEACHES, UNKNOWN = 2323, 990901

-- Ziel und Aura
local npc, n, guid = TEACHES, 0, nil
local controlled, attack = false, true
local aura = { spellId = 1462, name = "Wildtierkunde", sourceUnit = "player" }
local auraOn = true
function UnitIsPlayer() return false end
function UnitCreatureFamily() return "Weitschreiter", 12 end
function UnitCreatureType() return "Wildtier", 1 end
function UnitPlayerControlled() return controlled end
function UnitIsCharmed() return false end
function UnitClassification() return "normal" end
function UnitName() return "Testtier" end
function UnitLevel() return 30 end
function UnitGUID(u) return u == "target" and guid or nil end
function UnitCanAttack() return attack end
NS.HasOwner = function() return false end
C_UnitAuras = { GetAuraDataByIndex = function(unit, i, filter)
  if unit == "target" and filter == "HARMFUL" and i == 1 and auraOn then return aura end
  return nil
end }

ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = {}, seenIn = {} }
Login({ ui = { share = true } })
NS.CellHere = function() return MAP, CELL end
ok(NS.Discovering(), "Entdeckermodus")

local function target(id)
  npc = id
  n = n + 1
  guid = ("Creature-0-0-0-0-%d-%010d"):format(id, n)
end
local function lore(spell)
  PRINTED = {}
  FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", spell or 1462)
end
local function studied(id) return NS.Studied(id) end
local function printed(text)
  for _, m in ipairs(PRINTED) do if m:find(text, 1, true) then return true end end
  return false
end

-- 1. Vorher: nie gesehen, nicht studiert
target(TEACHES)
ok(not studied(TEACHES) and NS.BeastStatus(TEACHES, MAP) == "unknown", "vorher: nicht studiert, noch nie gesehen")

-- 2. Anderer Zauber: nichts
lore(1494)
ok(not studied(TEACHES), "anderer Zauber: nichts")

-- 3. Wildtierkunde mit Aura: studiert, Zelle und Zone, je Charakter und Konto, Rückmeldung
lore()
ok(studied(TEACHES), "Wildtierkunde: studiert")
ok(NS.db.lore[TEACHES] == true and NS.char.lore[TEACHES] == true, "lore je Charakter und fürs Konto")
ok(NS.char.loc[TEACHES] and NS.char.loc[TEACHES][MAP] == CELL, "Zelle des Charakters")
ok(NS.db.loc[TEACHES] and NS.db.loc[TEACHES][MAP] == CELL, "Zelle des Kontos")
ok(NS.BeastStatus(TEACHES, MAP) == "known", "Status: Tier studiert")
ok(printed("Zauber 1462: Riesiger Waldschreiter studiert – jetzt weißt du, was es dir beibringt."),
  "Rückmeldung mit dem Namen vom Client: " .. tostring(PRINTED[1]))
ok(#NS.TeachInfo(TEACHES, true) > 0, "die Lehre kommt aus den kompletten Daten")
ok(not NS.db.obs or #NS.db.obs == 0, "keine Zähmung gespeichert, nichts zu teilen")

-- 4. Zweites Mal: keine zweite Rückmeldung
target(TEACHES)
lore()
ok(#PRINTED == 0, "zweites Mal: keine Rückmeldung")

-- 5. Aura erst kurz danach: wird nachgeholt
local LATE = 990902
target(LATE)
auraOn = false
lore()
ok(not studied(LATE), "Aura fehlt noch: noch nicht studiert")
auraOn = true
RunTimers()
ok(studied(LATE), "Aura kurz danach: studiert")
ok(printed("kein Jäger weiß noch, was es lehrt. Zähme es!"), "unbekanntes Tier: Zähme es! " .. tostring(PRINTED[1]))

-- 6. Aura kommt nie: nach zwei Nachfragen Schluss
local NEVER = 990903
target(NEVER)
auraOn = false
lore()
RunTimers()
RunTimers()
ok(not studied(NEVER), "ohne Aura: nicht studiert")
auraOn = true
RunTimers()
ok(not studied(NEVER), "nach zwei Nachfragen keine weitere")

-- 7. Aura von jemand anderem oder geheim: zählt nicht
target(NEVER)
aura.sourceUnit = "party1"
lore(); RunTimers(); RunTimers()
ok(not studied(NEVER), "Aura von einem anderen Jäger: nicht studiert")
aura.sourceUnit = "player"
SECRETS[1462] = true
lore(); RunTimers(); RunTimers()
ok(not studied(NEVER), "geheime Aura: nicht studiert")
SECRETS[1462] = nil

-- 8. Ziel gewechselt, bevor die Aura da ist: nichts
target(NEVER)
auraOn = false
lore()
target(990904)
auraOn = true
RunTimers(); RunTimers()
ok(not studied(NEVER) and not studied(990904), "anderes Ziel: weder das alte noch das neue")

-- 9. Kampf und Instanz: nichts
target(NEVER)
InCombatLockdown = function() return true end
lore()
ok(not studied(NEVER), "im Kampf: nichts")
InCombatLockdown = function() return false end
IsInInstance = function() return true end
lore()
ok(not studied(NEVER), "in der Instanz: nichts")
IsInInstance = function() return false end

-- 10. Pet und nicht angreifbares Tier (nicht in den Daten): nichts
controlled = true
lore()
ok(not studied(NEVER), "Pet: nichts")
controlled = false
attack = false
lore()
ok(not studied(NEVER), "nicht angreifbar: nichts")
attack = true

-- 11. Funde anderer Charaktere (#43): ein anderer Charakter sieht es nur mit der Unteroption
local mine = NS.char.lore
NS.char.lore = nil
ok(not studied(TEACHES), "anderer Charakter: nicht studiert")
NS.char.shareFinds = true
ok(studied(TEACHES), "anderer Charakter mit „Funde anderer Charaktere“: studiert")
NS.char.shareFinds = nil
NS.char.lore = mine

-- 12. Komplettmodus: gespeichert, keine Rückmeldung
NS.char.discover = false
local QUIET = 990905
target(QUIET)
lore()
ok(NS.db.lore[QUIET] and NS.char.lore[QUIET], "Komplettmodus: gespeichert")
ok(#PRINTED == 0, "Komplettmodus: keine Rückmeldung")
NS.char.discover = true

-- 13. Hinweise (#175) nennen Wildtierkunde, außer wenn niemand weiß, was das Tier lehrt
local hint = NS.StatusHint("found", MAP, TEACHES)
ok(hint == L["Tame it or look at it with “%s” to find out what it teaches you."]:format("Zauber 1462"),
  "gefunden, Lehre bekannt: Zähmen oder Wildtierkunde: " .. hint)
ok(NS.StatusHint("found", MAP, 990906) == L["Tame it to find out its abilities."], "gefunden, Lehre unbekannt: Zähmen")
local get = C_Spell.GetSpellName
C_Spell.GetSpellName = function() return nil end
ok(NS.BeastLoreName() == "Wildtierkunde", "Rückfall auf den deutschen Namen")
C_Spell.GetSpellName = get

-- 14. Deutsch
for _, k in ipairs({ "Beast Lore", "Tame it or look at it with “%s” to find out what it teaches you.",
  "Not studied yet – find a beast that teaches it and tame it or look at it with “%s”.",
  "%s: %s studied – now you know what it teaches you.",
  "%s: %s studied – but hunters need more proof of what it teaches. Tame it!",
  "%s: %s studied – but no hunter knows yet what it teaches. Tame it!" }) do
  ok(de[k] ~= nil, "deutsch: " .. k)
end
ok(de["Tame it or look at it with “%s” to find out what it teaches you."]:find("„%s“", 1, true), "deutsche Anführungszeichen")
