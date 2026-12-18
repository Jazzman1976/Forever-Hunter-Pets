-- lädt: UI/Tooltip.lua UI/PetMenu.lua
-- #278: Kann das aktive Pet einen Rang, den der Jäger noch nicht hat, warnen der Tooltip des Zaubers (eine Zeile) und
-- das Menü des Pets („!“ vor „Freilassen“, Tooltip mit den Rängen). Ohne Pet, bei gelerntem Rang und bei Rängen vom
-- Tierausbilder nichts. Findet sich „Freilassen“ nicht, kommt die Warnung als eigene Zeile ans Ende des Menüs.
-- Nachbesserung nach dem Test: Die Pet-Leiste in Forever geht nicht über TooltipDataProcessor; deshalb auch Haken an
-- GameTooltip:SetPetAction (ID aus GetPetActionInfo) und SetSpellBookItem, ohne doppelte Zeile.
local L = NS.L
local D = NS.Data

-- das aktive Pet: Zauber-IDs, die es kann; leer = kein Pet
local PET = {}
function UnitExists(unit) return unit == "pet" and next(PET) ~= nil end
function IsSpellKnown(id) return PET[id] == true end

-- Tooltip des Spiels: Rückmeldungen nach Typ, Zeilen zum Nachsehen
local posts = {}
TooltipDataProcessor = { AddTooltipPostCall = function(t, fn) posts[t] = posts[t] or {}; table.insert(posts[t], fn) end }
Enum = Enum or {}
Enum.TooltipDataType = { Spell = 1, Unit = 2, PetAction = 11 }
local lines, shown = {}, 0
local function setLine(i, t) lines[i] = t; _G["GameTooltipTextLeft" .. i] = { GetText = function() return t end } end
GameTooltip = setmetatable({
  AddLine = function(_, t) setLine(#lines + 1, t) end,
  SetText = function(_, t) lines = {}; setLine(1, t) end,
  NumLines = function() return #lines end,
  GetName = function() return "GameTooltip" end,
  Show = function() shown = shown + 1 end,
  -- Pet-Leiste und Zauberbuch des Spiels: Sie setzen den Text des Zaubers (ohne Rückmeldung an TooltipDataProcessor)
  SetPetAction = function() lines = {}; setLine(1, "Zauber") end,
  SetSpellBookItem = function() lines = {}; setLine(1, "Zauber") end,
  SetSpellByID = function() lines = {}; setLine(1, "Zauber") end,
}, { __index = function() return function() end end })
local PETBAR = {}   -- Platz der Pet-Leiste → Zauber-ID
function GetPetActionInfo(slot) return "Zauber", 132278, false, false, true, false, PETBAR[slot] end

-- Menüsystem: ModifyMenu merkt sich die Änderung; ein Menü ist eine Liste von Elementen mit Text
PET_ABANDON = "Freilassen"
local modifiers = {}
Menu = { ModifyMenu = function(tag, fn) modifiers[tag] = fn end }
MenuUtil = {
  GetElementText = function(d) return d.text end,
  SetElementText = function(d, t) d.text = t end,
}
local function element(text)
  return { text = text, inits = {},
    SetTooltip = function(self, fn) self.tooltip = fn end,
    AddInitializer = function(self, fn) self.inits[#self.inits + 1] = fn end }
end
-- Zeile des Menüs aufbauen wie das Spiel: Schrift mit dem Text, den es vorher übernommen hat, dann die Initialisierer
local function build(e, text, withField)
  local fs = { text = text, SetText = function(self, t) self.text = t end, GetText = function(self) return self.text end,
    GetObjectType = function() return "FontString" end }
  local button = { GetRegions = function() return { GetObjectType = function() return "Texture" end }, fs end }
  if withField then button.fontString = fs end
  for _, fn in ipairs(e.inits) do fn(button) end
  return fs.text
end
local function menu(...)
  local root = { items = {} }
  for _, t in ipairs({ ... }) do root.items[#root.items + 1] = element(t) end
  function root:EnumerateElementDescriptions() return ipairs(self.items) end
  function root:CreateDivider() self.items[#self.items + 1] = { divider = true } end
  function root:CreateButton(t) local e = element(t); self.items[#self.items + 1] = e; return e end
  return root
end
local function open(...)
  local root = menu(...)
  modifiers.MENU_UNIT_PET(UIParent, root, {})
  return root
end

Login({})

-- eine Fähigkeit zum Abschauen und eine vom Tierausbilder, beide lernbar
local tame, trainer
for _, a in ipairs(D.abilities) do
  if NS.Learnable(a) and #a.ranks >= 1 then
    if not tame and a.source == "tame" then tame = a end
    if not trainer and a.source == "trainer" then trainer = a end
  end
end
ok(tame ~= nil, "Fähigkeit zum Abschauen: " .. tostring(tame and tame.de))
ok(trainer ~= nil, "Fähigkeit vom Tierausbilder: " .. tostring(trainer and trainer.de))
local R, T = tame.ranks[1], trainer.ranks[1]

-- Grundlage
ok(#NS.PetAheadList() == 0, "ohne Pet: keine Warnung")
PET[R.id], PET[T.id] = true, true
ok(NS.PetAhead(tame, R), "Pet kann den Rang, Jäger nicht: Warnung")
ok(not NS.PetAhead(trainer, T), "Rang vom Tierausbilder: keine Warnung")
local list = NS.PetAheadList()
ok(#list == 1 and list[1].r == R, "Liste: genau dieser Rang")
ok(NS.PetAheadMark("x"):find("!\194\160x", 1, true) ~= nil, "Kennzeichen: „!“ + geschütztes Leerzeichen + Wort")

-- Tooltip des Zaubers: Zauberbuch (Typ Zauber) und Pet-Leiste (Typ Pet-Aktion)
ok(posts[1] and posts[11], "Tooltip für Zauber und Pet-Aktion eingehängt")
local WARN = NS.PetAheadMark(L["You lack it – don't release your pet"])
local function hover(kind, id)
  lines = {}
  for _, fn in ipairs(posts[kind]) do fn(GameTooltip, { id = id }) end
  return lines
end
local t = hover(1, R.id)
ok(#t == 1 and t[1] == WARN, "Zauberbuch: eine Warnzeile")
t = hover(11, R.id)
ok(#t == 1 and t[1] == WARN, "Pet-Leiste: eine Warnzeile")
ok(#hover(1, T.id) == 0, "Rang vom Tierausbilder: keine Zeile")
ok(#hover(1, 999999) == 0, "fremder Zauber: keine Zeile")
-- ohne ID im Datensatz: aus dem Tooltip selbst
GameTooltip.GetSpell = function() return "Zauber", R.id end
ok(#hover(11, nil) == 1, "ohne ID: über GetSpell")
GameTooltip.GetSpell = nil
-- Pet-Leiste über SetPetAction: ID aus GetPetActionInfo, eine Zeile, Tooltip neu gezeigt
PETBAR[4] = R.id
shown = 0
GameTooltip:SetPetAction(4)
ok(#lines == 2 and lines[2] == WARN and shown == 1, "SetPetAction: eine Warnzeile, Tooltip neu gezeigt")
-- und wenn die Rückmeldung danach doch noch kommt: keine zweite Zeile
for _, fn in ipairs(posts[11]) do fn(GameTooltip, { id = R.id }) end
ok(#lines == 2, "Rückmeldung nach dem Haken: keine doppelte Zeile")
-- Platz ohne ID: über GetSpell
PETBAR[5] = nil
GameTooltip.GetSpell = function() return "Zauber", R.id end
GameTooltip:SetPetAction(5)
ok(#lines == 2 and lines[2] == WARN, "SetPetAction ohne ID: über GetSpell")
-- Zauberbuch über SetSpellBookItem
GameTooltip:SetSpellBookItem(3, "pet")
ok(#lines == 2 and lines[2] == WARN, "SetSpellBookItem: eine Warnzeile")
GameTooltip.GetSpell = nil
-- Nachtest 2: Der Tooltip des Zauberbuchs nennt seine ID nicht; sie kommt aus dem Platz (C_SpellBook)
local BOOK = { [7] = R.id }
local savedSB = C_SpellBook
C_SpellBook = { GetSpellBookItemInfo = function(slot) return BOOK[slot] and { spellID = BOOK[slot] } or { actionID = 2 } end }
GameTooltip:SetSpellBookItem(7, 1)
ok(#lines == 2 and lines[2] == WARN, "SetSpellBookItem ohne GetSpell: ID aus C_SpellBook")
GameTooltip:SetSpellBookItem(8, 1)
ok(#lines == 1, "Begleiterbefehl im Zauberbuch (keine Zauber-ID): keine Zeile")
C_SpellBook = savedSB
GameTooltip:SetSpellByID(R.id)
ok(#lines == 2 and lines[2] == WARN, "SetSpellByID: eine Warnzeile")
-- Rang vom Tierausbilder auf der Pet-Leiste: nichts
PETBAR[6] = T.id
shown = 0
GameTooltip:SetPetAction(6)
ok(#lines == 1 and shown == 0, "SetPetAction, Rang vom Tierausbilder: keine Zeile")

-- geheimer Wert: keine Zeile, kein Fehler
SECRETS[R.id] = true
ok(#hover(1, R.id) == 0, "geheime ID: keine Zeile")
SECRETS[R.id] = nil
-- gelernt: keine Warnung mehr
NS.char.known[R.id] = "t"
ok(#hover(1, R.id) == 0, "gelernter Rang: keine Zeile")
NS.char.known[R.id] = nil

-- Menü des Pets
ok(modifiers.MENU_UNIT_PET ~= nil, "Menü des Pets eingehängt")
local root = open("Umbenennen", "Freigeben", "Freilassen")
local rel = root.items[3]
ok(rel.text:find("!", 1, true) ~= nil and rel.text:find("Freilassen", 1, true) ~= nil, "„!“ vor „Freilassen“")
ok(root.items[2].text == "Freigeben", "andere Einträge unverändert")
ok(#root.items == 3, "keine eigene Zeile")
ok(rel.tooltip ~= nil, "Tooltip an „Freilassen“")
-- im Test (18.12.2026) blieb die Zeile ohne „!“: Die Schrift hatte den Text schon. Der Initialisierer setzt ihn nach
ok(build(rel, "Freilassen", true) == rel.text, "Schrift der Zeile (Feld fontString): mit „!“")
ok(build(rel, "Freilassen", false) == rel.text, "Schrift der Zeile (ohne Feld, über die Regionen): mit „!“")
lines = {}
rel.tooltip(GameTooltip)
ok(lines[1] == NS.PetAheadMark(L["You lack it"]), "Tooltip: Überschrift „! Fehlt dir“")
ok(#lines == 2 and lines[2]:find(NS.AbilityName(tame), 1, true) ~= nil, "Tooltip: der Rang mit Namen")

-- „Freilassen“ nicht zu finden: eigene Zeile am Ende
root = open("Umbenennen", "Release Pet")
ok(root.items[2].text == "Release Pet", "unbekanntes Wort: Eintrag unverändert")
ok(#root.items == 4 and root.items[3].divider, "Rückfallebene: Trenner")
ok(root.items[4].text == NS.PetAheadMark(L["Your pet has it"]) and root.items[4].tooltip,
  "Rückfallebene: eigene Zeile mit Tooltip")

-- nichts zu warnen: Menü unverändert
NS.char.known[R.id] = "t"
root = open("Umbenennen", "Freilassen")
ok(root.items[2].text == "Freilassen" and root.items[2].tooltip == nil and #root.items == 2, "gelernt: Menü unverändert")
PET = {}
NS.char.known[R.id] = nil
root = open("Freilassen")
ok(root.items[1].text == "Freilassen" and #root.items == 1, "ohne Pet: Menü unverändert")
