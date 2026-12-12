-- #231: Instanzen als eigene Gebiete. Eine Zähmung in einer Instanz wird aufgezeichnet: Ort ist die Instanz-Zone
-- 1000000 + Instanz-ID mit fester Zelle, die NPC-ID kommt vom Ziel, wenn lesbar, sonst vom neuen Pet (creatureID).
-- Zellen einer Instanz-Zone werden beim Empfang angenommen; der Name kommt vom Client.
Login({ ui = { share = true } })

local spell
for _, a in ipairs(NS.Data.abilities) do
  if a.source == "tame" and NS.Learnable(a) and not spell then spell = a.ranks[1].id end
end

local ZONE = 1000043
local target, hasPet, pets, inside, secretGuid = 990010, false, {}, true, true
function UnitGUID(unit)
  if unit ~= "target" then return nil end
  local g = ("Creature-0-0-0-0-%d-0000000001"):format(target)
  if secretGuid then SECRETS[g] = true end
  return g
end
function UnitLevel() return 12 end
function UnitExists(unit) return unit == "pet" and hasPet end
function UnitAttackSpeed() return 2.0 end
function IsInInstance() return inside, inside and "party" or "none" end
function GetInstanceInfo()
  if inside then return "Höhlen des Wehklagens", "party", 1, "Normal", 5, 0, false, 43 end
  return "Kalimdor", "none", 0, "", 0, 0, false, 1
end
function GetRealZoneText(id)
  if id == 43 then return "Höhlen des Wehklagens" end
  return ""
end
C_Map = C_Map or {}
function C_Map.GetBestMapForUnit() return not inside and 1413 or nil end
Enum = { SpellBookSpellBank = { Pet = 1 } }
C_SpellBook = {
  HasPetSpells = function() return hasPet and 1 or 0 end,
  GetSpellBookItemInfo = function() return { spellID = spell } end,
}
C_StableInfo = { GetActivePetList = function() return pets end }

-- newPet: creatureID des Pets, das durch die Zähmung dazukommt (nil: keins)
local function tame(npc, newPet, at)
  target, hasPet = npc, false
  CLOCK = at
  FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "cast", 1515)
  CLOCK = at + 20
  FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player", "cast", 1515)
  if newPet then pets[#pets + 1] = { petNumber = #pets + 1, creatureID = newPet } end
  hasPet = true
  CLOCK = at + 20.1
  FireEvent("UNIT_PET", "player")
  RunTimers()
end
local function stored(npc)
  for _, o in ipairs(NS.ObservationsOf(npc)) do if o.own then return true end end
  return false
end

-- 1. Ziel geheim (Gruppe): NPC-ID vom neuen Pet, Ort die Instanz-Zone
pets[1] = { petNumber = 1, creatureID = 3000 }   -- ein schon vorhandenes Pet
tame(990010, 990010, 1000)
ok(stored(990010), "Ziel geheim: Zähmung gespeichert (NPC-ID vom neuen Pet)")
ok(((NS.db.loc or {})[990010] or {})[ZONE] == "PP", "Ort: Instanz-Zone mit fester Zelle")
ok((NS.db.instances or {})[43] == "party", "Typ der Instanz gemerkt")
ok(not stored(3000), "das schon vorhandene Pet wird nicht genommen")

-- 2. Ziel lesbar (allein denkbar): NPC-ID vom Ziel, Ort trotzdem die Instanz
secretGuid = false
tame(990011, 990011, 2000)
ok(stored(990011) and ((NS.db.loc or {})[990011] or {})[ZONE] == "PP", "Ziel lesbar: gespeichert, Ort die Instanz-Zone")
secretGuid = true

-- 3. Ziel geheim, aber kein neues Pet in der Liste: nichts gespeichert
tame(990012, nil, 3000)
CLOCK = 3100; FireEvent("UNIT_PET", "player")
ok(not stored(990012), "ohne neues Pet: nichts gespeichert")

-- 4. Ziel geheim und keine Pet-Liste: nichts gespeichert
local saved = C_StableInfo
C_StableInfo = nil
tame(990013, 990013, 4000)
ok(not stored(990013), "ohne Pet-Liste: nichts gespeichert")
C_StableInfo = saved

-- 5. draußen läuft alles wie bisher (Ziel lesbar, Karte aus dem Client)
inside, secretGuid = false, false
C_Map.GetPlayerMapPosition = function() return { x = 0.5, y = 0.5 } end
tame(990014, 990014, 5000)
local maps = (NS.db.loc or {})[990014] or {}
ok(stored(990014) and maps[1413] and not maps[ZONE], "offene Welt: Zelle auf der Karte, keine Instanz-Zone")
inside, secretGuid = true, true

-- 6. Name und Erkennung der Instanz-Zone
ok(NS.IsInstanceZone(ZONE) and not NS.IsInstanceZone(1413) and not NS.IsInstanceZone(1100000), "Instanz-Zone an der Kennung erkannt")
ok(NS.ZoneName(ZONE) == "Höhlen des Wehklagens", "Name vom Client")
ok(NS.ZoneName(1000999) == "Instanz 999", "ohne Namen vom Client: „Instanz 999“")

-- 7. Empfang: Zellen einer Instanz-Zone angenommen, Unsinn weiter verworfen
NOW = 1792500001
FireEvent("CHAT_MSG_ADDON", "FHPets", "F1;990020;" .. ZONE .. ";PP;abcdef01", "CHANNEL", "Fremder Jaeger")
ok((((NS.db.locIn or {})[990020] or {})[ZONE] or {})["abcdef01"] == "PP", "fremde Zelle einer Instanz-Zone angenommen")
FireEvent("CHAT_MSG_ADDON", "FHPets", "F1;990021;200000;PP;abcdef02", "CHANNEL", "Anderer Jaeger")
ok(not ((NS.db.locIn or {})[990021]), "Kennung zwischen Karten und Instanzen verworfen")

-- 8. Hinweis im Entdeckermodus: in einer Instanz nur durch Zähmen
local real = NS.Discovering
NS.Discovering = function() return true end
ok(NS.StatusHint("unknown", ZONE) == NS.L["In instances, beasts only become known by taming them."], "Hinweis in der Instanz")
ok(NS.StatusHint("unknown", 1413) ~= NS.StatusHint("unknown", ZONE), "draußen der bisherige Hinweis")
NS.Discovering = real

-- 9. Name vom Client (#231): draußen über die NPC-ID, gespeichert in names; drinnen geheim, dann nichts
local tipName = { [990010] = "Deviatwächter" }
C_TooltipInfo = { GetHyperlink = function(link)
  local npc = tonumber(link:match("^unit:Creature%-0%-0%-0%-0%-(%d+)%-"))
  local n = tipName[npc]
  if not n then return { lines = {} } end
  if inside then SECRETS[n] = true else SECRETS[n] = nil end
  return { lines = { { leftText = n } } }
end }
ok(NS.BeastName(990010):find("#990010", 1, true), "vorher ohne Namen")
inside = true
NS.ResolveNames()
ok(not (NS.db.names and NS.db.names[990010]), "in der Instanz: nichts gefragt oder gespeichert")
inside = false
SECRETS["Deviatwächter"] = true   -- auch draußen geheim: nicht gespeichert
local prevQuiet = NS.Quiet
NS.Quiet = function() return false end
inside = true   -- GetHyperlink liefert geheim
NS.ResolveNames()
ok(not (NS.db.names and NS.db.names[990010]), "geheimer Name wird nicht gespeichert")
inside = false
local missing = NS.ResolveNames()
ok(NS.db.names and NS.db.names[990010] and NS.db.names[990010].deDE == "Deviatwächter", "draußen: Name gespeichert (deDE)")
ok(NS.BeastName(990010) == "Deviatwächter", "Name wird angezeigt")
ok(missing >= 1, "Tiere ohne Namen beim Client zählen als fehlend: " .. tostring(missing))
tipName[990011] = "Anderer Name"
NS.db.names[990011] = { deDE = "Gespeichert" }
NS.ResolveNames()
ok(NS.db.names[990011].deDE == "Gespeichert", "vorhandener Name wird nicht überschrieben")
ok(not NS.db.names[3000], "nur eigene Zähmungen")
NS.Quiet = prevQuiet

-- 10. Familie (#231): beim Zähmen vom neuen Pet, für schon Gezähmte aus der Pet-Liste nachgetragen
function UnitCreatureFamily(unit) if unit == "pet" then return "Raptor", 11 end end
inside, secretGuid = true, true
tame(990030, 990030, 6000)
ok(NS.db.tameFams and NS.db.tameFams[990030] == 11, "Familie beim Zähmen vom Pet gemerkt")
ok(NS.BeastFamily(990030) == 11, "Familie wird angezeigt")
inside = false
local famName = NS.FamilyName(11)
NS.db.tameFams[990010], NS.db.tameFams[990011] = nil, nil
for _, p in ipairs(pets) do
  if p.creatureID == 990010 then p.familyName = famName end
  if p.creatureID == 990011 then p.familyID = 7 end
  if p.creatureID == 3000 then p.familyID = 5 end
end
NS.Quiet = function() return false end
NS.ResolveNames()
ok(NS.db.tameFams[990010] == 11, "aus der Pet-Liste über den Familiennamen („" .. famName .. "“)")
ok(NS.db.tameFams[990011] == 7, "aus der Pet-Liste über die Familien-ID")
ok(not NS.db.tameFams[3000], "nur eigene Zähmungen")
NS.Quiet = prevQuiet
