-- Forever Hunter Pets · Höherer Rang im Zauberbuch des Pets (#340): Pfeil in der Ecke des Icons und hinter dem Rang der
-- Text, „Rang 4 · Rang 5 lernbar“ (grün) oder „Rang 4 · Rang 5 fehlt dir“ (blau). Was gilt, sagt Core/Upgrades.lua.
--
-- Das Zauberbuch ist ein Fenster des Spiels, und aus ihm wirkt man Zauber. Deshalb wird dort nichts verändert: kein Feld
-- geschrieben, keine Methode ersetzt, kein Skript angehängt. Pfeil und Text sind eigene Rahmen an den Einträgen, die
-- laut IsProtected() nicht geschützt sind (docs/technik/api-befunde.md); welcher Rahmen zu welchem Eintrag gehört,
-- steht nur in der Tabelle marks. Ob geblättert wurde, erfährt das Addon nicht über Haken, sondern sieht nach, solange
-- das Zauberbuch offen ist. Fehlt eine Angabe, bekommt der Eintrag kein Zeichen.
local _, ns = ...

local EVERY = 0.2   -- Sekunden zwischen zwei Blicken
-- dunkler als im Tooltip, für das helle Pergament
local INK = { ok = { 0.08, 0.33, 0.06 }, lacking = { 0.04, 0.22, 0.52 } }

local marks = setmetatable({}, { __mode = "k" })   -- [Eintrag] = eigener Rahmen
local watcher

local function petBank()
  return Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet or 1
end

-- Zustand zu einem Eintrag: nur Buch des Pets, nur mit Pfeil („zu wenig TP“ steht allein im Tooltip)
local function upgradeOf(item)
  local slot, bank = ns.clean(item.slotIndex), ns.clean(item.spellBank)
  if type(slot) ~= "number" or bank ~= petBank() or not item.Button then return nil end
  if not (C_SpellBook and C_SpellBook.GetSpellBookItemInfo) then return nil end
  local ok, info = pcall(C_SpellBook.GetSpellBookItemInfo, slot, bank)
  info = ok and ns.clean(info)
  local u, a = ns.UpgradeOfSpell(type(info) == "table" and ns.clean(info.spellID) or nil)
  if u and u.state ~= "tp" then return u, a end
  return nil
end

local function createMark(item)
  local f = CreateFrame("Frame", nil, item)
  f:SetAllPoints(item.Button)
  f:SetFrameLevel((item.Button:GetFrameLevel() or 0) + 5)
  f.arrow = f:CreateTexture(nil, "OVERLAY")
  f.arrow:SetSize(20, 20)
  f.arrow:SetPoint("CENTER", item.Button, "BOTTOMRIGHT", -1, 5)
  f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.text:SetShadowColor(0, 0, 0, 0)
  return f
end

-- Text direkt hinter die Schrift „Rang 4“, in derselben Schriftart. Die Zeile des Spiels kann breiter sein als ihr
-- Text, deshalb zählt die Breite der Schrift, nicht der rechte Rand
local function placeText(f, item, width)
  local sub = item.SubName
  local font, size, flags = sub:GetFont()
  if font then f.text:SetFont(font, size, flags or "") end
  f.text:ClearAllPoints()
  f.text:SetPoint("LEFT", sub, "LEFT", width + 4, 0)
end

local function markItem(item)
  local u, a = upgradeOf(item)
  local f = marks[item]
  if not u then
    if f then f:Hide() end
    return
  end
  if not f then
    f = createMark(item)
    marks[item] = f
  end
  local sub = item.SubName
  local width = sub and sub.GetStringWidth and tonumber(ns.clean(sub:GetStringWidth()))
  local text = ns.UpgradeText(a, u)
  local key = u.state .. "|" .. text .. "|" .. tostring(width)
  if f.key ~= key then
    f.key = key
    ns.SetUpgradeArrow(f.arrow, u.state)
    -- ohne lesbare Zeile mit dem Rang bleibt es beim Pfeil
    if width then
      placeText(f, item, width)
      f.text:SetText("· " .. text)
      f.text:SetTextColor(INK[u.state][1], INK[u.state][2], INK[u.state][3])
    end
    f.text:SetShown(width ~= nil)
  end
  f:Show()
end

local function pages()
  local book = PlayerSpellsFrame and PlayerSpellsFrame.SpellBookFrame
  return book and book.PagedSpellsFrame or nil
end

function ns.UpdateSpellBook()
  local paged = pages()
  if not (watcher and paged) then return end
  local i = 1
  while paged["View" .. i] do
    for _, item in ipairs({ paged["View" .. i]:GetChildren() }) do markItem(item) end
    i = i + 1
  end
end

-- Der Beobachter hängt am Zauberbuch: Ist es zu, läuft er nicht. Der Client lädt das Fenster erst bei Bedarf.
local function attach()
  if watcher or ns.InCombat() then return end
  local paged = pages()
  if not paged then return end
  watcher = CreateFrame("Frame", nil, paged)
  local since = EVERY
  watcher:SetScript("OnUpdate", function(_, elapsed)
    since = since + (elapsed or 0)
    if since < EVERY then return end
    since = 0
    ns.SafeCall("spellbook", ns.UpdateSpellBook)
  end)
end

-- für die Prüfung ohne Spiel (tools/test/szenarien/t340d-zauberbuch.lua)
function ns.SpellBookMarks() return marks, watcher end

local function try() ns.SafeCall("spellbook", attach) end
ns.On("ADDON_LOADED", try)
ns.On("PLAYER_LOGIN", try)
ns.On("PLAYER_REGEN_ENABLED", try)
