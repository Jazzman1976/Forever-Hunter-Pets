-- Forever Hunter Pets · kleine Bausteine für die Oberfläche: Fläche, Text, Icon, Scrollbereich, Pool
local _, ns = ...

local W = {}
ns.W = W

-- weiße Kreisscheibe des Clients, wird eingefärbt: Karten-Pins und der Punkt im Kästchen (#174)
W.DISK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

function W.Fill(frame, r, g, b, a, layer)
  local t = frame:CreateTexture(nil, layer or "BACKGROUND")
  t:SetAllPoints()
  t:SetColorTexture(r, g, b, a or 1)
  return t
end

-- Rand innen am Rahmen (#67): ohne Angabe schwarz mit 1 Pixel (Hauptfenster, Startansicht). Das Fenster „Neue Version“
-- liegt immer über dem Hauptfenster und nimmt W.GOLD mit 2 Pixeln, damit es sich vom gleich dunklen Fenster dahinter
-- abhebt (#284). Die Startansicht liegt normalerweise allein und bleibt schwarz. Die Leiste am Pet-Rahmen (UI/PetXP.lua) hat einen eigenen mit Abstand und Farbe.
W.GOLD = { 1, 0.82, 0 }   -- Farbe von GameFontNormal, wie die Überschriften

function W.Border(frame, color, size)
  local r, g, b = 0, 0, 0
  if color then r, g, b = color[1], color[2], color[3] end
  size = size or 1
  for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
    local t = frame:CreateTexture(nil, "BORDER")
    t:SetColorTexture(r, g, b, 1)
    if side == "TOP" or side == "BOTTOM" then
      t:SetHeight(size)
      t:SetPoint(side .. "LEFT")
      t:SetPoint(side .. "RIGHT")
    else
      t:SetWidth(size)
      t:SetPoint("TOP" .. side)
      t:SetPoint("BOTTOM" .. side)
    end
  end
end

-- Markierung der gewählten Zeile, in allen Reitern gleich: Füllung und links ein Strich, damit die Wahl
-- nicht nur an der Farbe hängt (#59). Das Ergebnis schaltet mit SetShown beides zusammen.
function W.Selection(frame)
  local fill = W.Fill(frame, 0.62, 0.83, 0.37, 0.2)
  local bar = frame:CreateTexture(nil, "ARTWORK")
  bar:SetColorTexture(0.62, 0.83, 0.37, 1)
  bar:SetWidth(3)
  bar:SetPoint("TOPLEFT")
  bar:SetPoint("BOTTOMLEFT")
  local sel = {}
  function sel:SetShown(on)
    fill:SetShown(on)
    bar:SetShown(on)
  end
  sel:SetShown(false)
  return sel
end

function W.Text(parent, font, wrap)
  local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlight")
  fs:SetJustifyH("LEFT")
  fs:SetJustifyV("TOP")
  fs:SetWordWrap(wrap and true or false)
  return fs
end

function W.Icon(parent, size)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetSize(size, size)
  t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  return t
end

-- Rundes Icon eines Tiers oder einer Familie (#300): rund ausgeschnitten mit feinem goldenem Rand, darüber
-- bei seltenen und starken Tieren der Drache, den der Client um ihr Porträt legt. Fähigkeiten sind eckig
-- (W.AbilityIcon), wie im Spiel. size ist der Durchmesser des Bilds ohne Rand.
-- Der Rand ist selbst gezeichnet: eine goldene Scheibe hinter dem Bild, gleiche Form, gleiche Mitte. Der Rand des
-- Knopfs an der Minikarte war zu wuchtig und sitzt in seinem Bild nicht mittig (Maintainer beim Test, 22.12.2026);
-- auch bei den übrigen Ringen des Clients steckt die Dicke fest im Bild.
-- icon:SetClass(cls) stellt den Rahmen: Einstufung wie in den Daten (nil und 0 = nur der Rand), false = gar keiner.
-- Zeilen und Kacheln werden wiederverwendet, deshalb setzt es ihn jedes Mal ganz neu.
-- icon:SetFace(datei) setzt das Bild, ohne Datei das rote Fragezeichen. Das füllt sein Bild bis zum Rand und würde vom
-- Kreis oben und unten beschnitten (Maintainer beim Test, 22.12.2026); es steht deshalb kleiner auf dunklem Grund.
-- In seinem Bild sitzt das Zeichen etwas links und zu hoch (am Bildschirmfoto gemessen), das gleicht UNKNOWN_X/Y aus.
-- Rahmen, Versatz und Porträt (58 groß, Mitte 55 links und 48 unter der Ecke oben rechts) wie im Client
-- (GetBossPortraitFrameData und TargetFrame.xml, 1.60.1): Rar und Rar-Elite tragen dort denselben Rahmen.
local FRAME = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-"
local DRAGON = {
  [1] = { FRAME .. "Gold", 0, 1 },
  [2] = { FRAME .. "Rare-Silver-Winged", 8, -7 },
  [3] = { FRAME .. "Gold-Winged", 11, -4 },
  [4] = { FRAME .. "Rare-Silver-Winged", 8, -7 },
}
local PORTRAIT_X, PORTRAIT_Y = 55, 48
local DRAGON_FACE = 54   -- so groß ist das Bild, um das der Drache in voller Größe passt
local UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark"
W.ICON_UNKNOWN = UNKNOWN
local UNKNOWN_PART = 0.74   -- Größe und Versatz als Anteil am Durchmesser
local UNKNOWN_X, UNKNOWN_Y = 0.01, -0.025
local CROP = 0.02        -- so wenig schneidet der Kreis vom Bild ab; eckig sind es 0.08 (Maintainer beim Test: mehr vom Tier zeigen)
local RING = 1.5         -- Dicke des Rands
local RING_COLOR = { 0.82, 0.66, 0.32 }

-- nicht auf ganze Pixel runden: Sonst rücken Bild und Rand je nach Fenstergröße gegeneinander, und der Rand wird
-- auf einer Seite dicker
local function noSnap(tex)
  if tex.SetSnapToPixelGrid then
    tex:SetSnapToPixelGrid(false)
    tex:SetTexelSnappingBias(0)
  end
end

function W.BeastIcon(parent, size)
  local icon = W.Icon(parent, size)
  local rim, dragon, mark
  -- wo der Client keine Masken kennt, bleibt es beim eckigen Icon ohne Rahmen
  local round = pcall(function()
    local mask = parent:CreateMaskTexture()
    mask:SetTexture(W.DISK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    mark = W.Icon(parent, size * UNKNOWN_PART)
    mark:SetDrawLayer("ARTWORK", 1)
    mark:SetTexture(UNKNOWN)
    mark:SetPoint("CENTER", icon, "CENTER", size * UNKNOWN_X, size * UNKNOWN_Y)
    mark:AddMaskTexture(mask)
    mark:Hide()
  end)
  if round then
    icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
    rim = parent:CreateTexture(nil, "BORDER")   -- unter dem Bild (ARTWORK)
    rim:SetTexture(W.DISK)
    rim:SetVertexColor(RING_COLOR[1], RING_COLOR[2], RING_COLOR[3], 1)
    rim:SetSize(size + 2 * RING, size + 2 * RING)
    rim:SetPoint("CENTER", icon, "CENTER")
    noSnap(rim)
    noSnap(icon)
    dragon = parent:CreateTexture(nil, "OVERLAY", nil, 2)
    dragon:Hide()
  end
  function icon:SetFace(file)
    if not round then self:SetTexture(file or UNKNOWN) return end
    -- ohne Bild ist das Icon selbst der dunkle Grund, darauf liegt das Fragezeichen
    local v = file and 1 or 0.03
    self:SetTexture(file or W.DISK)
    self:SetVertexColor(v, v, v, 1)
    mark:SetShown(not file)
  end
  function icon:SetClass(cls)
    if not round then return end
    rim:SetShown(cls ~= false)
    if cls == false then mark:Hide() end
    dragon:Hide()
    local d = cls and DRAGON[cls]
    if not d then return end
    -- Maße vom Client; kennt er den Rahmen nicht, bleibt es beim einfachen Rand
    local ok, w, h = pcall(function()
      dragon:SetAtlas(d[1], true)
      return dragon:GetWidth(), dragon:GetHeight()
    end)
    w, h = ok and tonumber(ns.clean(w)) or 0, ok and tonumber(ns.clean(h)) or 0
    if w <= 0 or h <= 0 then return end
    local s = size / DRAGON_FACE
    dragon:SetSize(w * s, h * s)
    dragon:ClearAllPoints()
    dragon:SetPoint("TOPRIGHT", icon, "CENTER", (PORTRAIT_X + d[2]) * s, (PORTRAIT_Y + d[3]) * s)
    dragon:Show()
  end
  return icon
end

-- Eckiges Icon einer Fähigkeit mit demselben feinen Rand und leicht abgerundeten Ecken (Maintainer, 22.12.2026, #300).
-- Rund heißt Tier, eckig heißt Fähigkeit, auch bei passiven (die zeigt der Client rund). size ist das Bild ohne Rand;
-- der Rand ist icon.rim. Die Ecken schneidet die Maske der Aktionsleiste: 64 groß für ein Icon von 45. Kennt der Client
-- sie nicht, bleiben die Ecken gerade.
local CORNERS, CORNERS_SCALE = "UI-HUD-ActionBar-IconFrame-Mask", 64 / 45

function W.AbilityIcon(parent, size)
  local icon = W.Icon(parent, size)
  local rim = parent:CreateTexture(nil, "BORDER")   -- unter dem Bild (ARTWORK)
  rim:SetTexture("Interface\\Buttons\\WHITE8X8")
  rim:SetVertexColor(RING_COLOR[1], RING_COLOR[2], RING_COLOR[3], 1)
  rim:SetSize(size + 2 * RING, size + 2 * RING)
  rim:SetPoint("CENTER", icon, "CENTER")
  noSnap(rim)
  noSnap(icon)
  local function round(tex, edge)
    local mask = parent:CreateMaskTexture()
    mask:SetAtlas(CORNERS)
    mask:SetSize(edge * CORNERS_SCALE, edge * CORNERS_SCALE)
    mask:SetPoint("CENTER", icon, "CENTER")
    tex:AddMaskTexture(mask)
  end
  if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(CORNERS) then
    pcall(function()
      round(icon, size)
      round(rim, size + 2 * RING)
    end)
  end
  icon.rim = rim
  return icon
end

-- Kleines rotes x auf schwarzer Scheibe: Diesen Rang hast du noch nicht gelernt (#314). Liegt unten links auf der Kachel
-- einer Fähigkeit; die Scheibe hebt es auch von roten Icons ab. Dasselbe x wie bei „Keine Daten“ (ns.NoData): Beides
-- heißt, dass etwas fehlt, das Wort steht im Tooltip. Zu Beginn versteckt.
local LACK_DISK, LACK_X = 12, 10
function W.LackMark(parent)
  local disk = parent:CreateTexture(nil, "OVERLAY", nil, 1)
  disk:SetTexture(W.DISK)
  disk:SetVertexColor(0, 0, 0, 1)
  disk:SetSize(LACK_DISK, LACK_DISK)
  disk:SetPoint("BOTTOMLEFT")
  local cross = parent:CreateTexture(nil, "OVERLAY", nil, 2)
  cross:SetTexture("Interface\\RAIDFRAME\\ReadyCheck-NotReady")
  cross:SetSize(LACK_X, LACK_X)
  cross:SetPoint("CENTER", disk, "CENTER")
  noSnap(disk)
  noSnap(cross)
  local mark = { disk = disk, cross = cross }
  function mark:SetShown(on)
    disk:SetShown(on)
    cross:SetShown(on)
  end
  mark:SetShown(false)
  return mark
end

-- Kästchen für einen Haken: ein Knopf, der Haken liegt in box.check
function W.CheckBox(parent)
  local box = CreateFrame("Button", nil, parent)
  box:SetSize(18, 18)
  W.Fill(box, 0, 0, 0, 0.5)
  box.rim = box:CreateTexture(nil, "BORDER")
  box.rim:SetAllPoints()
  box.rim:SetColorTexture(1, 1, 1, 0.15)
  box.inner = box:CreateTexture(nil, "ARTWORK")
  box.inner:SetColorTexture(0.05, 0.05, 0.06, 1)
  -- Der Rand ist, was von rim um inner herum frei bleibt. Der Client rundet beide einzeln auf ganze Pixel, dabei
  -- verschwand je nach Lage der Zeile die untere Linie (#295, am Bildschirmfoto gemessen). Deshalb beide ohne Runden
  -- und der Abstand genau so groß wie ganze Pixel, mindestens einer; beim Einblenden neu, falls sich die Skalierung
  -- geändert hat.
  noSnap(box.rim)
  noSnap(box.inner)
  local function edge()
    local scale = tonumber(ns.clean(box:GetEffectiveScale()))
    local px = PixelUtil and scale and scale > 0 and PixelUtil.GetNearestPixelSize(1, scale, 1) or 1
    box.inner:ClearAllPoints()
    box.inner:SetPoint("TOPLEFT", px, -px)
    box.inner:SetPoint("BOTTOMRIGHT", -px, px)
  end
  edge()
  box:SetScript("OnShow", edge)
  box.check = box:CreateTexture(nil, "OVERLAY")
  box.check:SetSize(22, 22)
  box.check:SetPoint("CENTER", 1, 1)
  box.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
  -- Punkt statt Haken (#174, Reiter „Gebiet“, Entdeckermodus: „Tier gefunden“), im Goldgelb des Hakens; versteckt,
  -- bis jemand ihn braucht – „Fähigkeiten“ nutzt ihn nicht. Klein (5 px, Maintainer nach dem Test: mit 8 px zu
  -- wuchtig), damit der Haken deutlich wichtiger aussieht
  box.dot = box:CreateTexture(nil, "OVERLAY")
  box.dot:SetSize(5, 5)
  box.dot:SetPoint("CENTER")
  box.dot:SetTexture(W.DISK)
  box.dot:SetVertexColor(1, 0.82, 0)
  box.dot:Hide()
  return box
end

-- Scrollbereich fester Größe mit schmalem Balken. Inhalt an sf.content hängen und die Höhe
-- über sf:SetContentHeight melden.
-- Der Balken lässt sich mit der Maus greifen und ziehen (Maintainer, 19.12.2026; vorher nur eine Fläche ohne Maus, der
-- Klick ging durch und zog das ganze Fenster). Die Griff-Fläche ist so breit wie der freie Rand neben dem Inhalt, damit
-- man sie trifft; sichtbar bleibt der schmale Balken, beim Darüberfahren heller.
local BAR_W, GRIP_W = 4, 10
function W.Scroll(parent, width, height)
  local sf = CreateFrame("ScrollFrame", nil, parent)
  sf:SetSize(width, height)
  local content = CreateFrame("Frame", nil, sf)
  content:SetSize(width - GRIP_W, 10)
  sf:SetScrollChild(content)
  sf.content = content
  sf.contentWidth = width - GRIP_W

  local grip = CreateFrame("Button", nil, sf)
  grip:SetWidth(GRIP_W)
  grip:SetFrameLevel(sf:GetFrameLevel() + 5)
  local thumb = grip:CreateTexture(nil, "OVERLAY")
  thumb:SetColorTexture(1, 1, 1, 0.25)
  thumb:SetWidth(BAR_W)
  thumb:SetPoint("TOPRIGHT")
  thumb:SetPoint("BOTTOMRIGHT")
  sf.grip, sf.thumb = grip, thumb   -- für die Prüfung ohne Spiel

  function sf:MaxScroll()
    -- unter einer Einheit ist es nur Rundung: Der Client gibt Höhen auf Pixel umgerechnet zurück, sonst stünde neben
    -- passendem Text eine Leiste über die volle Höhe (Maintainer beim Test, 22.12.2026, #305)
    local over = content:GetHeight() - height
    return over < 1 and 0 or over
  end
  local th = 24
  function sf:UpdateThumb()
    local max = self:MaxScroll()
    if max <= 0 then grip:Hide(); return end
    th = math.max(24, height * height / content:GetHeight())
    grip:SetHeight(th)
    grip:ClearAllPoints()
    grip:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, -(self:GetVerticalScroll() / max) * (height - th))
    grip:Show()
  end

  -- Ziehen: Abstand des Mauszeigers seit dem Greifen, umgerechnet in Bildlauf
  local function cursorY()
    local _, y = GetCursorPosition()
    return y / sf:GetEffectiveScale()
  end
  local startY, startScroll
  local function stopDrag()
    grip:SetScript("OnUpdate", nil)
    startY = nil
    thumb:SetColorTexture(1, 1, 1, grip:IsMouseOver() and 0.45 or 0.25)
  end
  grip:SetScript("OnMouseDown", function(_, button)
    if button ~= "LeftButton" then return end
    startY, startScroll = cursorY(), sf:GetVerticalScroll()
    thumb:SetColorTexture(1, 1, 1, 0.6)
    grip:SetScript("OnUpdate", function()
      local track = height - th
      if track <= 0 or not startY then return end
      sf:ScrollTo(startScroll + (startY - cursorY()) * sf:MaxScroll() / track)
    end)
  end)
  grip:SetScript("OnMouseUp", stopDrag)
  grip:SetScript("OnHide", function() if startY then stopDrag() end end)
  grip:SetScript("OnEnter", function() if not startY then thumb:SetColorTexture(1, 1, 1, 0.45) end end)
  grip:SetScript("OnLeave", function() if not startY then thumb:SetColorTexture(1, 1, 1, 0.25) end end)
  function sf:ScrollTo(v)
    self:SetVerticalScroll(math.max(0, math.min(self:MaxScroll(), v or 0)))
    self:UpdateThumb()
  end
  function sf:SetViewHeight(h)
    height = h
    self:SetHeight(h)
    self:ScrollTo(self:GetVerticalScroll())
  end
  function sf:SetContentHeight(h)
    content:SetHeight(math.max(1, h))
    self:ScrollTo(self:GetVerticalScroll())
  end

  sf:EnableMouseWheel(true)
  sf:SetScript("OnMouseWheel", function(self, delta) self:ScrollTo(self:GetVerticalScroll() - delta * 60) end)
  return sf
end

-- Auswahlliste: ein Knopf mit dem gewählten Eintrag, darunter klappt eine scrollbare Liste auf.
-- options = { { value = …, label = "…" }, { header = "…" }, … }; onSelect(value) läuft bei jeder Wahl.
-- Ein Eintrag mit header ist eine Zeile ohne Wahl, grau wie die Überschriften in W.MultiDropdown (im Reiter „Gebiet“
-- die Gesamtzeile, #180).
-- dd:SetOptions(options) tauscht die Einträge aus (der Reiter „Gebiet“ lernt neue Gebiete dazu, #22).
local DD_ROW, DD_MAX = 20, 320
function W.Dropdown(parent, width, options, onSelect)
  local dd = CreateFrame("Button", nil, parent)
  dd:SetSize(width, 24)
  W.Fill(dd, 1, 1, 1, 0.08)
  dd.hl = dd:CreateTexture(nil, "HIGHLIGHT")
  dd.hl:SetAllPoints()
  dd.hl:SetColorTexture(1, 1, 1, 0.08)
  dd.label = W.Text(dd, "GameFontHighlightSmall")
  dd.label:SetPoint("LEFT", 8, 0)
  dd.label:SetPoint("RIGHT", -20, 0)
  dd.arrow = dd:CreateTexture(nil, "ARTWORK")
  dd.arrow:SetSize(12, 12)
  dd.arrow:SetPoint("RIGHT", -5, -1)
  dd.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
  dd.arrow:SetRotation(-math.pi / 2)

  -- Unsichtbare Fläche über dem ganzen Bildschirm: ein Klick daneben schließt die Liste
  local catcher = CreateFrame("Button", nil, UIParent)
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameStrata("FULLSCREEN_DIALOG")
  catcher:Hide()
  catcher:SetScript("OnClick", function(self) self:Hide() end)

  local height = math.max(DD_ROW, math.min(#options * DD_ROW, DD_MAX))
  local popup = CreateFrame("Frame", nil, catcher)
  popup:SetSize(width + 8, height + 8)
  popup:SetPoint("TOPLEFT", dd, "BOTTOMLEFT", 0, -2)
  popup:EnableMouse(true)
  W.Fill(popup, 0, 0, 0, 1, "BACKGROUND")
  local inner = popup:CreateTexture(nil, "BORDER")
  inner:SetPoint("TOPLEFT", 1, -1)
  inner:SetPoint("BOTTOMRIGHT", -1, 1)
  inner:SetColorTexture(0.1, 0.11, 0.14, 1)
  local scroll = W.Scroll(popup, width, height)
  scroll:SetPoint("TOPLEFT", 4, -4)

  local rows, count = {}, 0
  function dd:SetValue(value)
    self.value = value
    for i = 1, count do
      local row = rows[i]
      if not row.option.header then
        if row.option.value == value then
          self.label:SetText(row.option.label)
          row.label:SetTextColor(1, 0.82, 0)
        else
          row.label:SetTextColor(1, 1, 1)
        end
      end
    end
  end

  -- Zeilen werden wiederverwendet; überzählige bleiben versteckt
  function dd:SetOptions(list)
    for i, option in ipairs(list) do
      local row = rows[i]
      if not row then
        row = CreateFrame("Button", nil, scroll.content)
        row:SetHeight(DD_ROW)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * DD_ROW)
        row:SetPoint("TOPRIGHT", 0, -(i - 1) * DD_ROW)
        row.hl = row:CreateTexture(nil, "HIGHLIGHT")
        row.hl:SetAllPoints()
        row.hl:SetColorTexture(1, 1, 1, 0.1)
        row.label = W.Text(row, "GameFontHighlightSmall")
        row.label:SetPoint("LEFT", 6, 0)
        row:SetScript("OnClick", function(self)
          catcher:Hide()
          dd:SetValue(self.option.value)
          onSelect(self.option.value)
        end)
        rows[i] = row
      end
      row.option = option
      -- Zeile ohne Wahl: grau, ohne Hervorhebung, nimmt keinen Klick an
      row.label:SetFontObject(option.header and "GameFontDisableSmall" or "GameFontHighlightSmall")
      row.label:SetText(option.header or option.label)
      if option.header then row.label:SetTextColor(0.5, 0.5, 0.5) end   -- Farbe von GameFontDisable, auch nach SetValue
      row:EnableMouse(not option.header)
      row:Show()
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    count = #list
    height = math.max(DD_ROW, math.min(count * DD_ROW, DD_MAX))
    popup:SetHeight(height + 8)
    scroll:SetViewHeight(height)
    scroll:SetContentHeight(count * DD_ROW)
    self:SetValue(self.value)
  end
  dd:SetOptions(options)

  dd:SetScript("OnClick", function() catcher:SetShown(not catcher:IsShown()) end)
  dd:SetScript("OnHide", function() catcher:Hide() end)
  for _, option in ipairs(options) do
    if not option.header then dd:SetValue(option.value) break end
  end
  return dd
end

-- Mehrfachauswahl: ein Knopf mit Titel und Zähler, darunter klappt eine Liste mit Häkchen auf, die
-- beim Anhaken offen bleibt. options = { { key = "…", label = "…", tip = "…" }, { header = "…" }, … };
-- anfangs ist alles angehakt. onChange(key, checked) läuft bei jedem Umschalten.
local MD_ROW = 22
-- width nil: so schmal, wie die längste Aufschrift („Anzeigen: 88 von 88“) es zulässt – in allen Ansichten gleich
function W.MultiDropdown(parent, width, title, options, onChange)
  local L = ns.L
  local dd = CreateFrame("Button", nil, parent)
  W.Fill(dd, 1, 1, 1, 0.08)
  dd.hl = dd:CreateTexture(nil, "HIGHLIGHT")
  dd.hl:SetAllPoints()
  dd.hl:SetColorTexture(1, 1, 1, 0.08)
  dd.label = W.Text(dd, "GameFontHighlightSmall")
  dd.label:SetPoint("LEFT", 8, 0)
  dd.label:SetPoint("RIGHT", -20, 0)
  if not width then
    dd.label:SetText(title .. ": " .. (L["%d of %d"]):format(88, 88))
    width = math.ceil(dd.label:GetStringWidth()) + 8 + 20 + 4
  end
  dd:SetSize(width, 24)
  dd.arrow = dd:CreateTexture(nil, "ARTWORK")
  dd.arrow:SetSize(12, 12)
  dd.arrow:SetPoint("RIGHT", -5, -1)
  dd.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
  dd.arrow:SetRotation(-math.pi / 2)

  -- Unsichtbare Fläche über dem ganzen Bildschirm: ein Klick daneben schließt die Liste
  local catcher = CreateFrame("Button", nil, UIParent)
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameStrata("FULLSCREEN_DIALOG")
  catcher:Hide()
  catcher:SetScript("OnClick", function(self) self:Hide() end)

  local popup = CreateFrame("Frame", nil, catcher)
  popup:SetSize(width + 8, #options * MD_ROW + 8)
  popup:SetPoint("TOPLEFT", dd, "BOTTOMLEFT", 0, -2)
  popup:EnableMouse(true)
  W.Fill(popup, 0, 0, 0, 1, "BACKGROUND")
  local inner = popup:CreateTexture(nil, "BORDER")
  inner:SetPoint("TOPLEFT", 1, -1)
  inner:SetPoint("BOTTOMRIGHT", -1, 1)
  inner:SetColorTexture(0.1, 0.11, 0.14, 1)

  -- Der Knopf nennt, wie viele Häkchen gesetzt sind: zugeklappt sieht man sie nicht
  local rows = {}
  local function update()
    local on, all = 0, 0
    for _, row in pairs(rows) do
      all = all + 1
      if row.checked then on = on + 1 end
    end
    dd.label:SetText(title .. ": " .. (on == all and L["all"] or (L["%d of %d"]):format(on, all)))
  end

  -- setzt ein Häkchen, ohne onChange zu rufen
  function dd:SetChecked(key, on)
    local row = rows[key]
    if not row then return end
    row.checked = on and true or false
    row.box.check:SetShown(row.checked)
    update()
  end

  for i, option in ipairs(options) do
    local y = -4 - (i - 1) * MD_ROW
    if option.header then
      local head = W.Text(popup, "GameFontDisableSmall")
      head:SetPoint("TOPLEFT", 8, y - 6)
      head:SetText(option.header)
    else
      local row = CreateFrame("Button", nil, popup)
      row:SetHeight(MD_ROW)
      row:SetPoint("TOPLEFT", 4, y)
      row:SetPoint("TOPRIGHT", -4, y)
      row.hl = row:CreateTexture(nil, "HIGHLIGHT")
      row.hl:SetAllPoints()
      row.hl:SetColorTexture(1, 1, 1, 0.1)
      row.box = W.CheckBox(row)
      row.box:SetPoint("LEFT", 4, 0)
      row.box:EnableMouse(false)   -- der Klick gilt der ganzen Zeile
      row.label = W.Text(row, "GameFontHighlightSmall")
      row.label:SetPoint("LEFT", row.box, "RIGHT", 6, 0)
      row.label:SetText(option.label)
      row.checked = true
      row:SetScript("OnClick", function(self)
        dd:SetChecked(option.key, not self.checked)
        onChange(option.key, self.checked)
      end)
      row:SetScript("OnEnter", function(self)
        if not option.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(option.label, 1, 1, 1)
        GameTooltip:AddLine(option.tip, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
      end)
      row:SetScript("OnLeave", function() GameTooltip:Hide() end)
      rows[option.key] = row
    end
  end
  -- Die aufgeklappte Liste darf breiter sein als der Knopf: so breit wie ihr längster Eintrag
  local need = width + 8
  for _, row in pairs(rows) do
    need = math.max(need, 4 + 4 + math.ceil(row.box:GetWidth()) + 6 + math.ceil(row.label:GetStringWidth()) + 8 + 4)
  end
  popup:SetWidth(need)

  dd:SetScript("OnClick", function() catcher:SetShown(not catcher:IsShown()) end)
  dd:SetScript("OnHide", function() catcher:Hide() end)
  update()
  return dd
end

-- Sortierschlüssel für Namen: Umlaute wie ihre Grundbuchstaben, Groß- und Kleinschreibung egal
local FOLD = { ["ä"] = "a", ["ö"] = "o", ["ü"] = "u", ["Ä"] = "a", ["Ö"] = "o", ["Ü"] = "u", ["ß"] = "ss" }
function W.SortKey(s)
  return (tostring(s):gsub("[\195][\128-\191]", FOLD)):lower()
end

-- Wiederverwendbare Rahmen: Reset() gibt alle zurück, Get() liefert den nächsten freien
-- Entdeckermodus: alle verborgenen Tiere einer Liste in einer Zeile, in „Fähigkeiten“ und „Trophäen“ gleich (#295)
function W.HiddenBeasts(n)
  return n == 1 and ns.L["hidden beast"] or (ns.L["%d hidden beasts"]):format(n)
end

-- Bild des gerufenen Pets in ein rundes Icon (W.BeastIcon) legen: sein Porträt, ohne das vom Client sein Familien-Icon;
-- ohne Pet das Fragezeichen (#347)
function W.PetFace(icon)
  local fam = ns.PetFamily()
  icon:SetFace(fam and ns.FamilyIcon(fam) or nil)
  if fam and SetPortraitTexture then pcall(SetPortraitTexture, icon, "pet") end
end

-- Symbole für das, was das Pet lernen kann oder könnte, mit ihrem Zeichen und einem Tooltip, der es erklärt: im Banner und im
-- Kopf von „Ausbildung“ gleich (#347, #349). onClick(u, taste, gedrückt); onCreate(knopf) richtet einen neuen Knopf weiter ein.
-- icons:Fill(liste, x, y, je Reihe) legt sie
-- ab der linken oberen Ecke x, y des Rahmens aus und liefert die Höhe samt Platz für die Zeichen.
local LEARN_ICON, LEARN_STEP, LEARN_ROW = 30, 40, 42
function W.LearnIcons(parent, onClick, onCreate)
  local icons = W.Pool(function()
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(LEARN_ICON + 3, LEARN_ICON + 3)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.icon = W.AbilityIcon(b, LEARN_ICON)
    b.icon:SetPoint("CENTER")
    b.sign = ns.CreateUpgradeArrow(b, 18)
    b.sign:SetPoint("CENTER", b, "BOTTOMRIGHT", -2, 3)
    b:SetScript("OnClick", function(self, button, down) onClick(self.u, button, down) end)
    b:SetScript("OnEnter", function(self)
      local text, red, green, blue = ns.UpgradeText(self.u.a, self.u)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(self.u.name, 1, 1, 1)
      GameTooltip:AddLine(text, red, green, blue)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if onCreate then onCreate(b) end
    return b
  end)
  function icons:Fill(list, x, y, perRow)
    self:Reset()
    for i, u in ipairs(list) do
      local b = self:Get()
      b.u = u
      b.icon:SetTexture(ns.AbilityIcon(u.a))
      ns.SetUpgradeArrow(b.sign, u.state)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", x + (i - 1) % perRow * LEARN_STEP, -y - math.floor((i - 1) / perRow) * LEARN_ROW)
    end
    return math.ceil(#list / perRow) * LEARN_ROW
  end
  return icons
end

-- Warteschlange für Banner des Addons in den Meldungen des Spiels, unten in der Mitte (#184, #347). Liefert eine Funktion,
-- die eine Meldung einreiht; fill(rahmen, meldung) richtet sie ein, prepare läuft einmal vor dem Anlegen. Die Rahmen
-- gehören nur uns, die Meldungen des Spiels bleiben unberührt. Angelegt wird sie erst bei der ersten Meldung; geht sie in
-- diesem Client nicht, geschieht nichts.
function W.AlertQueue(where, template, fill, prepare)
  local system   -- nil: noch nicht angelegt, false: geht nicht
  -- Läuft in der Warteschlange des Clients: Ein Fehler darf dort nicht heraus. false heißt „nicht zeigen“.
  local function setUp(f, a)
    if ns.SafeCall(where, fill, f, a) then return true end
    system = false
    return false
  end
  return function(a)
    if system == nil then
      system = false
      local ok, s = pcall(function()
        if prepare then prepare() end
        return AlertFrame:AddQueuedAlertFrameSubSystem(template, setUp, 2, 6)
      end)
      if ok and s then system = s end
    end
    if system and not pcall(system.AddAlert, system, a) then system = false end
  end
end

function W.Pool(create)
  local pool = { items = {}, used = 0 }
  function pool:Reset()
    for i = 1, self.used do self.items[i]:Hide() end
    self.used = 0
  end
  function pool:Get()
    self.used = self.used + 1
    local item = self.items[self.used]
    if not item then
      item = create()
      self.items[self.used] = item
    end
    item:Show()
    return item
  end
  return pool
end
