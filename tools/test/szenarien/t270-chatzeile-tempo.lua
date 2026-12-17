-- #270: Die Chatzeile nach dem Zähmen nennt auch das Angriffstempo (#189), vorn und mit Sekunden wie im Tier-Tooltip:
-- „brachte Schnellerer Angriff III (1,5 s), Ducken Rang 2 mit“. Vorher fragte sie nur die lernbaren Ränge, und ein
-- Tier, das nur ein Tempo mitbrachte, „brachte keine Fähigkeit mit“.
Login({ ui = { share = false } })

-- ein Tempo und ein lernbarer Rang aus den Daten
local trait, learn, rank
for _, a in ipairs(NS.Data.abilities) do
  if a.kind == "trait" and a.ranks[1] and a.ranks[1].id > 0 and a.speed and not trait then trait = a end
  if a.source == "tame" and NS.Learnable(a) and not learn then
    for _, r in ipairs(a.ranks) do
      if r.rank and r.rank > 1 then learn, rank = a, r; break end
    end
  end
end
ok(trait and learn, "Tempo und Rang in den Daten")

-- Ziel, Pet und Zauberbuch
local target, hasPet, book = 0, false, {}
function UnitGUID(unit) return unit == "target" and ("Creature-0-0-0-0-%d-0000000001"):format(target) or nil end
function UnitLevel() return 27 end
function UnitExists(unit) return unit == "pet" and hasPet end
function UnitAttackSpeed() return 1.5 end
Enum = { SpellBookSpellBank = { Pet = 1 } }
C_SpellBook = {
  HasPetSpells = function() return hasPet and #book or 0 end,
  GetSpellBookItemInfo = function(i) return book[i] and { spellID = book[i] } or nil end,
}

local function tame(npc, spells)
  target, hasPet, book = npc, false, spells
  CLOCK = CLOCK + 100
  FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "cast", 1515)
  CLOCK = CLOCK + 20
  FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player", "cast", 1515)
  CLOCK = CLOCK + 0.1
  PRINTED = {}
  hasPet = true
  FireEvent("UNIT_PET", "player")
  for _ = 1, 15 do RunTimers() end
  for _, m in ipairs(PRINTED) do
    local s = m:match("brachte (.+) mit$")
    if s then return s end
  end
  return nil
end

local speed = NS.AbilityName(trait) .. " (" .. NS.Decimal(trait.speed) .. " s)"
local learned = NS.AbilityName(learn) .. " " .. NS.RankLabel(learn, rank)

-- nur ein Tempo: Name und Sekunden, nicht „keine Fähigkeit“
local line = tame(990270, { trait.ranks[1].id })
ok(line == speed, "nur Tempo: " .. tostring(line))

-- Rang und Tempo: beide, das Tempo vorn
line = tame(990271, { rank.id, trait.ranks[1].id })
ok(line == speed .. ", " .. learned, "Rang und Tempo: " .. tostring(line))

-- leeres Zauberbuch (nur Begleiterbefehle ohne Zauber-ID): weiter „keine Fähigkeit“
line = tame(990272, { false })
ok(line == NS.L["no ability"], "nichts: " .. tostring(line))

-- nur ein lernbarer Rang: wie bisher
line = tame(990273, { rank.id })
ok(line == learned, "nur Rang: " .. tostring(line))
