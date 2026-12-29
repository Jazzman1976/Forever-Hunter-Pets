-- Forever Hunter Pets · Fenster „Neue Version“ (#242): Wer das Addon schon hat, erfährt nach einem Update kurz, was neu
-- ist. Es geht nie von selbst auf, nur beim Öffnen des Addons (ns.Toggle) und mit /fhp neu.
--
-- Wer es sieht (Merken je Konto und je Charakter, verglichen wird nur Major.Minor.Patch, eine Beta wie ihre Zielversion):
--   ForeverHunterPetsDB.newsSeen   zuletzt gesehene Version im Konto; ein ganz neuer Spieler bekommt beim ersten Laden
--                                  die aktuelle (Core/Init.lua), sieht also nichts von dieser Version
--   ForeverHunterPetsCharDB.newsBase  Version, mit der der Charakter die Startansicht bekam (UI/ModeDialog.lua); ein neuer
--                                  Charakter sieht „Neue Version“ erst beim nächsten Update und verbraucht es nicht
-- Gezeigt wird beim Öffnen, wenn der Modus gewählt ist, newsBase fehlt oder älter ist und es Punkte zwischen newsSeen und
-- der installierten Version gibt; dann ist newsSeen sofort die installierte (auch ESC zählt als gesehen). Immer höchstens
-- ein Fenster: nie zusammen mit der Startansicht, und läuft gerade die Tour, erst beim nächsten Öffnen.
-- Das Fenster beschreibt nur die installierte Version und kündigt nie eine neuere oder eine Beta an (Maintainer,
-- 05.12.2026); die Versionen anderer Spieler aus dem Gruß spielen hier keine Rolle.
-- Der Inhalt (NEWS) wird im Release-Branch mit den Release Notes gepflegt: höchstens fünf kurze Punkte je Version,
-- englischer Text als Schlüssel, deutsch in Locales/deDE.lua; Versionen ohne Eintrag (Hotfixes) zeigen nichts.
-- Wer mehrere Versionen überspringt, sieht höchstens die neuesten MAX_ITEMS Punkte und darunter einen Hinweis auf die
-- Projektseite; was nicht auf den Bildschirm passt, lässt sich scrollen (Maintainer, 22.12.2026, #305).
local _, ns = ...
local L = ns.L
local W = ns.W

-- neueste zuerst
local NEWS = {
  { v = "1.10.0", items = {
    "New tab: Hunting feats. 120 goals for your hunt, many made for their zone. They earn you hunting points, and those raise your hunter rank. In explorer mode only; you can switch them off in the settings.",
    "In the Zone tab, a red x marks the ranks you still lack.",
    "Beast Lore now also notes whether a beast can be tamed and shares it with other hunters.",
    "Nine new ranks, more than 50 new pairs of beast and rank and almost 3000 new spawn points, shared by hunters like you through the addon.",
  } },
  { v = "1.9.0", items = {
    "New tab: Trophies. Every look a beast can have, family by family, as a 3D model. In explorer mode you reveal a trophy by studying one of its beasts – taming it or casting Beast Lore on it.",
    "Special beasts have their own group in the Zone tab: rare and elite beasts and those with hardly any known spawn points. The frame around the icon shows the classification.",
    "One page for every beast, with its model, what it teaches, and the specialization and diet of its family.",
    "Almost 100 new pairs of beast and rank, four new ranks and more than 2300 new spawn points, shared by hunters like you through the addon.",
  } },
  { v = "1.8.0", items = {
    "In explorer mode, Beast Lore now shows you what a beast teaches: cast it on a wild beast and see its abilities, without taming it and giving up your pet.",
    "An orange “!” warns you when your pet knows a rank you lack – in the lists, on its spells and next to releasing it in the pet's menu.",
    "Open the addon with a key of your choice: Options > Gameplay > Key Bindings > Forever Hunter Pets.",
    "More than 2500 new spawn points and three new attack speeds, shared by hunters like you through the addon.",
  } },
  { v = "1.7.0", items = {
    "Beasts you tame in dungeons and raids are now recorded and shared. The instance is a zone of its own, without a map or spawn points: the game does not reveal them.",
    "Hovering over “Track Beasts” dots on the minimap no longer picks up a trail, because the game now hides their names. Target the beast, hover over it or see its nameplate instead.",
    "Over 100 new beasts and more than 2000 new spawn points, shared by hunters like you through the addon.",
  } },
  { v = "1.6.0", items = {
    "Many new beasts, spawn points and ranks, shared by hunters like you through the addon.",
    "The addon now keeps more of what other hunters share, so less gets lost before the next update.",
  } },
  { v = "1.5.0", items = {
    "New: the addon finds players outside your guild through the channel ForeverHunterPetsNet. It never writes there, the data is whispered. You can switch the channel off in the settings.",
    "In your guild, sharing now works both ways, and answers no longer get lost when many players reply at once.",
    "Answers start with what is new for the other player and skip what they already got from you.",
    "The command /fhp search is gone: the channel now finds other hunters for you.",
    "This window shows what's new after an update. Type /fhp news to see it again.",
  } },
}
ns.NEWS = NEWS

local DW = 520
local MAX_ITEMS = 10
local HEAD = 16 + 64 + 14        -- Logo und Titel mit Abstand
local FOOT = 4 + 26 + 16         -- Knöpfe mit Abstand
local SCREEN_GAP = 140           -- so viel bleibt vom Bildschirm mindestens frei (das Fenster steht 60 über der Mitte)
local PAGE = "curseforge.com/wow/addons/forever-hunter-pets"
local LOGO = "Interface\\AddOns\\Forever-Hunter-Pets\\media\\logo"
local dialog

-- 1.5.0-beta.2 → 1, 5, 0
local function parts(v)
  local a, b, c = tostring(v or ""):match("^(%d+)%.(%d+)%.(%d+)")
  return tonumber(a), tonumber(b), tonumber(c)
end
-- Liefert -1, 0 oder 1; unlesbare Versionen gelten als ganz alt
local function compare(x, y)
  local a = { parts(x) }
  local b = { parts(y) }
  for i = 1, 3 do
    local p, q = a[i] or -1, b[i] or -1
    if p ~= q then return p < q and -1 or 1 end
  end
  return 0
end
ns.CompareVersions = compare

-- Punkte für Versionen nach seen bis einschließlich der installierten; seen nil: alles bis zur installierten
local function newsSince(seen)
  local out = {}
  for _, e in ipairs(NEWS) do
    if compare(e.v, ns.version) <= 0 and (seen == nil or compare(e.v, seen) > 0) then out[#out + 1] = e end
  end
  return out
end

-- Für /fhp neu: die installierte Version, sonst die letzte mit Punkten davor (nach einem Hotfix)
local function latest()
  for _, e in ipairs(NEWS) do
    if compare(e.v, ns.version) <= 0 then return { e } end
  end
  return {}
end

local function create()
  local f = CreateFrame("Frame", "ForeverHunterPetsNewsDialog", UIParent)
  f:SetWidth(DW)
  f:SetPoint("CENTER", 0, 60)
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:Hide()
  table.insert(UISpecialFrames, "ForeverHunterPetsNewsDialog")
  W.Fill(f, 0.06, 0.07, 0.09, 1, "BACKGROUND")
  W.Border(f, W.GOLD, 2)

  local logo = f:CreateTexture(nil, "ARTWORK")
  logo:SetSize(64, 64)
  logo:SetPoint("TOPLEFT", 16, -16)
  logo:SetTexture(LOGO)
  local title = W.Text(f, "GameFontNormalLarge")
  title:SetPoint("LEFT", logo, "RIGHT", 16, 0)
  title:SetText(L["What's new in Forever Hunter Pets"])

  -- Der Text scrollt, wenn er höher ist als der Platz; Hinweis und Knöpfe bleiben immer sichtbar
  local scroll = W.Scroll(f, DW - 22, 10)
  scroll:SetPoint("TOPLEFT", 16, -HEAD)
  f.scroll = scroll   -- für die Prüfung ohne Spiel
  local more = W.Text(f, "GameFontDisable", true)
  more:SetWidth(DW - 32)
  more:SetText(L["That's not all. Every change is listed on the project page:"] .. "\n" .. PAGE)
  f.more = more

  -- Zeilen werden je Zeigen neu belegt: Überschrift je Version, darunter die Punkte
  local lines = {}
  local function line(i, font)
    local fs = lines[i]
    if not fs then
      fs = W.Text(scroll.content, font, true)
      fs:SetWidth(DW - 32 - 12)
      lines[i] = fs
    end
    fs:SetFontObject(font)
    fs:Show()
    return fs
  end

  local ok = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  ok:SetSize(140, 26)
  ok:SetText(L["Got it"])
  ok:SetScript("OnClick", function() f:Hide() end)
  local settings = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  settings:SetSize(140, 26)
  settings:SetText(L["Settings"])
  settings:SetScript("OnClick", function()
    f:Hide()
    if ns.OpenSettings then ns.SafeCall("settings", ns.OpenSettings) end
  end)

  function f.Fill(entries)
    f.versions = {}   -- für die Prüfung ohne Spiel
    f.items = 0
    for _, fs in ipairs(lines) do fs:Hide() end
    local total = 0
    for _, e in ipairs(entries) do total = total + #e.items end
    local y, n = 0, 0
    for _, e in ipairs(entries) do
      if f.items >= MAX_ITEMS then break end
      f.versions[#f.versions + 1] = e.v
      n = n + 1
      local head = line(n, "GameFontNormal")
      head:ClearAllPoints()
      head:SetPoint("TOPLEFT", 0, y)
      head:SetText((L["Version %s"]):format(e.v))
      y = y - head:GetStringHeight() - 6
      for _, item in ipairs(e.items) do
        if f.items >= MAX_ITEMS then break end
        f.items = f.items + 1
        n = n + 1
        local fs = line(n, "GameFontHighlight")
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", 12, y)
        fs:SetText("• " .. L[item])
        y = y - fs:GetStringHeight() - 6
      end
      y = y - 8
    end
    more:SetShown(total > f.items)
    local hint = total > f.items and more:GetStringHeight() + 14 or 0
    local height = math.ceil(-y)
    local view = math.max(60, math.min(height, math.floor(UIParent:GetHeight() - SCREEN_GAP - HEAD - hint - FOOT)))
    scroll:SetContentHeight(height)
    scroll:SetViewHeight(view)
    scroll:ScrollTo(0)
    more:ClearAllPoints()
    more:SetPoint("TOPLEFT", 16, -HEAD - view - 6)
    y = -HEAD - view - hint
    ok:ClearAllPoints()
    ok:SetPoint("TOPRIGHT", f, "TOP", -6, y - 4)
    settings:ClearAllPoints()
    settings:SetPoint("TOPLEFT", f, "TOP", 6, y - 4)
    f:SetHeight(-y + FOOT)
  end
  return f
end

local function show(entries)
  if not dialog then dialog = create() end
  dialog.Fill(entries)
  dialog:Show()
end

-- für die Prüfung ohne Spiel: die gezeigten Versionen, nil bei geschlossenem Fenster
function ns.NewsShown()
  if not (dialog and dialog:IsShown()) then return nil end
  return dialog.versions
end
ns.ShowNews = show

-- Beim Öffnen des Addons (ns.Toggle): zeigen, wenn dieser Charakter schon vor dem Update dabei war und im Konto noch
-- niemand die Punkte gesehen hat. Liefert true, wenn das Fenster aufging.
function ns.MaybeNews()
  if not (ns.db and ns.char and ns.ModeChosen and ns.ModeChosen()) then return false end
  if ns.TourStep and ns.TourStep() then return false end   -- die Tour läuft gerade: beim nächsten Öffnen
  local base = ns.char.newsBase
  if base ~= nil and compare(base, ns.version) >= 0 then return false end   -- mit dieser Version angefangen
  local seen = ns.db.newsSeen
  if seen ~= nil and compare(seen, ns.version) >= 0 then return false end
  local entries = newsSince(seen)
  ns.db.newsSeen = ns.VersionCore(ns.version)
  if #entries == 0 then return false end   -- Hotfix ohne Punkte: still als gesehen merken
  show(entries)
  return true
end

-- /fhp neu: jederzeit, auch für neue Charaktere; ändert nichts am Gemerkten
function ns.NewsCommand()
  local entries = latest()
  if #entries == 0 then
    ns.Print(L["There is nothing new to show for this version."])
    return
  end
  show(entries)
end
