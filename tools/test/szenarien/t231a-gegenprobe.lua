-- #231 Schritt 0 (vorübergehend, fällt mit dem Ausbau weg): Die Gegenprobe legt je Zähmung still
-- „NPC-ID;creatureID;neue Pets;displayID;Pet-GUID;Zeit“ in ForeverHunterPetsDB.probeCreature ab, höchstens 50.
Login({ ui = { share = true } })

local spell
for _, a in ipairs(NS.Data.abilities) do
  if a.source == "tame" and NS.Learnable(a) and not spell then spell = a.ranks[1].id end
end

local target, hasPet, pets = 990010, false, {}
function UnitGUID(unit)
  if unit == "target" then return ("Creature-0-0-0-0-%d-0000000001"):format(target) end
  if unit == "pet" and hasPet then return ("Pet-0-0-0-0-%d-0000000002"):format(target) end
  return nil
end
function UnitLevel() return 12 end
function UnitExists(unit) return unit == "pet" and hasPet end
function UnitAttackSpeed() return 2.0 end
Enum = { SpellBookSpellBank = { Pet = 1 } }
C_SpellBook = {
  HasPetSpells = function() return hasPet and 1 or 0 end,
  GetSpellBookItemInfo = function() return { spellID = spell } end,
}
C_StableInfo = { GetActivePetList = function() return pets end }

local function tame(npc, creatureID, at)
  target, hasPet = npc, false
  CLOCK = at
  FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "cast", 1515)
  CLOCK = at + 20
  FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player", "cast", 1515)
  pets[#pets + 1] = { petNumber = #pets + 1, creatureID = creatureID, displayID = 800 + #pets }
  hasPet = true
  CLOCK = at + 20.1
  FireEvent("UNIT_PET", "player")
  RunTimers()
end

-- ein Pet schon vorhanden, dann zwei Zähmungen
pets[1] = { petNumber = 1, creatureID = 3000, displayID = 700 }
tame(990010, 990010, 1000)
local list = NS.db.probeCreature
ok(type(list) == "table" and #list == 1, "eine Zähmung: ein Eintrag")
ok(list and list[1]:match("^990010;990010;1;801;Pet:990010;%d+$"), "Eintrag: NPC-ID, creatureID und displayID des neuen Pets, 1 neues, Pet-GUID")

tame(990011, 123, 2000)
ok(#list == 2 and list[2]:match("^990011;123;1;"), "Abweichung wird mit der creatureID festgehalten")

-- Liste nicht lesbar
C_StableInfo = nil
tame(990012, 990012, 3000)
ok(#list == 3 and list[3]:match("^990012;x;0;x;"), "ohne Liste: x")
C_StableInfo = { GetActivePetList = function() return pets end }

-- höchstens 50
for i = 1, 60 do tame(990100 + i, 990100 + i, 4000 + i * 100) end
ok(#list == 50 and list[50]:match("^990160;"), "höchstens 50, die neuesten bleiben")
