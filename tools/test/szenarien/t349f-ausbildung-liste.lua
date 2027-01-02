-- #349, Test im Spiel: Ränge in „Ausbildung“ stehen eingerückt unter ihrer Überschrift, ohne Pet nicht; kommt die
-- Beschreibung des Zaubers nach, rutscht der Knopf „Wildtierausbildung öffnen“ mit.
-- lädt: UI/Widgets.lua UI/Abilities.lua UI/Training.lua
local D = NS.Data
NS.CONTENT_W, NS.CONTENT_H = 876, 576
GameFontHighlight, GameFontHighlightSmall, GameFontNormal, GameFontNormalLarge = {}, {}, {}, {}
local called, text = true, nil
function UnitExists(unit) return unit == "pet" and called end
function UnitLevel(unit) return unit == "pet" and 10 or 60 end
function UnitCreatureFamily() return "Wolf", 1 end
function IsSpellKnown() return false end
C_PetInfo = { GetPetTrainingPoints = function() return 20, 0 end }
C_Spell.GetSpellDescription = function() return text end

Login({})
for i = #D.abilities, 1, -1 do D.abilities[i] = nil end
D.abilities[1] = { en = "Alpha", de = "Alpha", kind = "all", source = "tame", families = {}, teach = {}, ranks = { { id = 900001, rank = 1, level = 1, tp = 5 } } }
NS.char.known = { [900001] = "t" }

-- Rahmen, die ihre Lage kennen; der sichere Knopf merkt sich, wohin er gelegt wird
local button
local create = CreateFrame
function CreateFrame(kind, name, parent, template)
  local f = create(kind, name, parent, template)
  f.GetLeft, f.GetTop = function() return 500 end, function() return 600 end
  if template and template:find("SecureActionButton", 1, true) then
    button = f
    f.SetPoint = function(self, _, _, _, _, y) self.y = y end
  end
  return f
end
local plainText = NS.W.Text
NS.W.Text = function(p, font, wrap) local t = plainText(p, font, wrap); t.font = font; return t end
local parent = CreateFrame()
parent.IsVisible = function() return true end
local v = NS.BuildTraining(parent)
v:Render()
local row = v.rows.items[1]
local x
row.name.SetPoint = function(_, _, offset) x = offset end
v:Render()
ok(x == 20 and v.groups.used == 1, "unter der Überschrift eingerückt")
ok(v.groups.items[1].name.font == "GameFontHighlight", "Überschrift weiß: Gelb heißt hier „zu wenig Punkte“")

local before = v.buttonY
ok(button and button.y == 600 - before, "Knopf unter dem Text")
-- die Beschreibung kommt nach und ist länger
local render = v.RenderDetail
v.RenderDetail = function(self) render(self); self.buttonY = self.buttonY + 28 end
text = "Lange Beschreibung"
FireEvent("SPELL_TEXT_UPDATE", 900001)
ok(v.buttonY == before + 28 and button.y == 600 - v.buttonY, "Beschreibung nachgeladen: der Knopf rutscht mit")

called = false
v:Render()
ok(x == 8 and v.groups.used == 0, "ohne Pet keine Überschriften, nichts eingerückt")
ok(#ERRORS == 0, "keine Fehler: " .. tostring(ERRORS[1]))
