-- Forever Hunter Pets · Reiter „Trophäen“ (#291, Epic #185): alle Tiere nach Familie und Skin, wie ein Pokédex.
-- Links die Familien nach Namen mit dem Zähler der studierten Tiere („3 / 12“, im Komplettmodus nur die Gesamtzahl).
-- Rechts der Kopf der Familie und die Trophäen als Kacheln, drei je Reihe, jede Reihe so hoch wie ihre höchste Kachel.
-- Kachel: das ganze Tier als ruhendes Modell (ns.CreateStillModel), darunter die Tiere mit Haken bzw. rotem
-- Fragezeichen, die Stufe nur bei studierten. Verborgenes zeigt beim Überfahren einen Tooltip mit goldenem Hinweis ohne
-- Namen; ein Klick darauf tut nichts. Ein Klick auf ein studiertes Tier öffnet die Tierseite (#290) mit dem Skin der
-- Kachel an derselben Stelle, „Zurück“ führt zur Wand. Logik und Reihenfolge: Core/Trophies.lua.
-- Entwicklerbefehl /fhp skins gleich (Core/Trophies.lua): Jede Kachel zeigt ihre Skin-Nummern, ein Klick aufs Bild legt
-- gleiches Aussehen zusammen, Umschalt-Klick trennt; „► bleibt“ markiert die zuerst gewählte Kachel (Wort und Farbe).
-- Gezeichnet wird beim Öffnen, bei einer Auswahl, bei einem Moduswechsel und bei neuen Beobachtungen, solange der
-- Reiter offen ist; im Hintergrund merkt er sich nur, dass er veraltet ist (wie „Fähigkeiten“, #50).
local _, ns = ...
local L = ns.L
local W = ns.W

local FAM_W, GAP, FAM_ROW = 220, 12, 26
local COLS, TILE_GAP, IMG_H, LINE_H, PAD = 3, 8, 120, 16, 6
local MAX_HIDDEN = 2   -- Zeilen „verborgenes Tier“ je Kachel höchstens, die letzte dann „und n weitere“
local ICON_UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark"
local MARK_OPEN = "|TInterface\\RAIDFRAME\\ReadyCheck-Ready:12:12|t "
local MARK_HIDDEN = "|TInterface\\Icons\\INV_Misc_QuestionMark:12:12|t "
local ABILITIES_LIST_W = 400   -- Liste im Reiter „Fähigkeiten“: die Tierseite ist hier gleich breit wie dort

-- Kameraabstand des ruhenden Modells je Familie (Familien-ID → Abstand), von Hand nach Augenmaß; sonst 1.6
local CAM_DIST = {}
local CAM_DEFAULT = 1.6

local function hint(text) GameTooltip:AddLine(text, 1, 0.82, 0, true) end   -- gold wie im Reiter „Gebiet“ (#175)

function ns.BuildTrophies(parent)
  local v = {}
  local H = ns.CONTENT_H
  local RIGHT_W = ns.CONTENT_W - FAM_W - GAP
  -- Breite der Tierseite wie im Reiter „Fähigkeiten“: Gleiches gleich, und die Karte passt in die Höhe
  local PAGE_W = ns.CONTENT_W - ABILITIES_LIST_W - GAP

  -- ---- links: die Familien ----
  local famList = W.Scroll(parent, FAM_W, H)
  famList:SetPoint("TOPLEFT", 0, 0)
  W.Fill(famList, 0, 0, 0, 0.25)
  local fams = {}
  local selected = ns.db.ui.trophyFam
  local famRows = W.Pool(function()
    local b = CreateFrame("Button", nil, famList.content)
    b:SetSize(famList.contentWidth, FAM_ROW)
    b.sel = W.Selection(b)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.06)
    b.icon = W.Icon(b, 20)
    b.icon:SetPoint("LEFT", 8, 0)
    b.count = W.Text(b, "GameFontHighlightSmall")
    b.count:SetPoint("RIGHT", -6, 0)
    b.name = W.Text(b, "GameFontHighlight")
    b.name:SetPoint("LEFT", 34, 0)
    b.name:SetPoint("RIGHT", b.count, "LEFT", -6, 0)
    b:SetScript("OnClick", function(self)
      selected = self.fam
      ns.db.ui.trophyFam = selected
      v:Render()
    end)
    return b
  end)

  -- ---- rechts: Kopf und Kacheln ----
  local wall = W.Scroll(parent, RIGHT_W, H)
  wall:SetPoint("TOPLEFT", FAM_W + GAP, 0)
  local wc, WW = wall.content, wall.contentWidth
  local TILE_W = math.floor((WW - (COLS - 1) * TILE_GAP) / COLS)

  local title = W.Text(wc, "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 0, 0)
  local count = W.Text(wc, "GameFontHighlight", true)
  count:SetPoint("TOPLEFT", 0, -24)
  count:SetWidth(WW)
  local spec = W.Text(wc, "GameFontHighlightSmall", true)
  spec:SetPoint("TOPLEFT", 0, -44)
  spec:SetWidth(WW)
  local diet = W.Text(wc, "GameFontHighlightSmall", true)
  diet:SetPoint("TOPLEFT", 0, -60)
  diet:SetWidth(WW)
  local HEAD_H = 84
  local empty = W.Text(wc, "GameFontDisable", true)
  empty:SetPoint("TOPLEFT", 0, -HEAD_H)
  empty:SetWidth(WW)
  empty:SetText(L["No beasts known in this family yet."])

  -- Tierseite an derselben Stelle wie die Wand; „Zurück“ zeigt wieder die Wand
  local page = ns.BuildBeastPage(parent, PAGE_W, H)
  page:SetPoint("TOPLEFT", FAM_W + GAP, 0)
  page.onBack = function()
    page:Hide()
    wall:Show()
  end
  local function openPage(npc, disp)
    GameTooltip:Hide()
    wall:Hide()
    page:Open(npc, { disp = disp })
  end
  -- Moduswechsel: Die Tierseite zeigte sonst ein Tier, das der Entdeckermodus noch nicht kennt (wie in „Fähigkeiten“)
  ns.OnModeChanged(function() if page:IsShown() then page.onBack() end end)

  local tiles = W.Pool(function()
    local t = CreateFrame("Frame", nil, wc)
    t:SetWidth(TILE_W)
    t.bg = W.Fill(t, 1, 1, 1, 0.05)
    t.img = ns.CreateStillModel(t, TILE_W - 2 * PAD, IMG_H)
    t.img:SetPoint("TOP", 0, -PAD)
    -- verborgen: das rote Fragezeichen der Liste im Reiter „Gebiet“ an der Stelle des Bilds
    t.q = t:CreateTexture(nil, "OVERLAY")
    t.q:SetSize(48, 48)
    t.q:SetPoint("CENTER", t.img, "CENTER")
    t.q:SetTexture(ICON_UNKNOWN)
    t.q:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t.title = W.Text(t, "GameFontNormalSmall", true)
    t.title:SetPoint("TOPLEFT", t.img, "BOTTOMLEFT", 0, -4)
    t.title:SetWidth(TILE_W - 2 * PAD)
    -- Tooltip einer verborgenen Kachel über dem Bild
    t.hover = CreateFrame("Frame", nil, t)
    t.hover:SetAllPoints(t.img)
    t.hover:EnableMouse(true)
    t.hover:SetScript("OnEnter", function(self)
      local tile = self:GetParent()
      if not tile.tip then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      tile.tip()
      GameTooltip:Show()
    end)
    t.hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Zusammenlegen (nur mit /fhp skins gleich): Klickfläche über dem Bild, über dem Tooltip-Rahmen
    t.pick = CreateFrame("Button", nil, t)
    t.pick:SetAllPoints(t.img)
    t.pick:SetFrameLevel(t.hover:GetFrameLevel() + 1)
    t.pick:SetScript("OnClick", function(self)
      ns.SkinMergeClick(self.tile, IsShiftKeyDown and IsShiftKeyDown() or false)
    end)
    t.pick:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(table.concat(self.tile and self.tile.members or {}, " + "))
      GameTooltip:AddLine("Klick: wählen bzw. mit der gewählten zusammenlegen", 0.4, 0.8, 1)
      GameTooltip:AddLine("Umschalt-Klick: wieder trennen", 0.4, 0.8, 1)
      GameTooltip:Show()
    end)
    t.pick:SetScript("OnLeave", function() GameTooltip:Hide() end)
    t.pick:Hide()
    return t
  end)

  local lines = W.Pool(function()
    local b = CreateFrame("Button", nil, wc)
    b:SetSize(TILE_W - 2 * PAD, LINE_H)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.06)
    b.level = W.Text(b, "GameFontHighlightSmall")
    b.level:SetPoint("RIGHT", -2, 0)
    b.text = W.Text(b, "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", 2, 0)
    b.text:SetPoint("RIGHT", b.level, "LEFT", -4, 0)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if self.open then
        GameTooltip:SetText(ns.BeastName(self.npc))
        GameTooltip:AddLine(ns.BeastHeadLine(self.npc), 1, 1, 1)
        GameTooltip:AddLine(L["Click: show on the map"], 0.4, 0.8, 1)
      else
        -- ohne Namen: er verriete, was die Wand verbirgt
        GameTooltip:SetText(L["hidden beast"])
        hint((L["Tame this beast or look at it with “%s”."]):format(ns.BeastLoreName()))
      end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
      if self.open and self.npc then openPage(self.npc, self.disp) end   -- Verborgenes: ein Klick tut nichts
    end)
    return b
  end)

  -- Zeile unter einer Kachel; e = { npc, open, … } aus ns.TrophyView, nil für „und n weitere“
  local function line(tile, y, e, disp, text, discover)
    local b = lines:Get()
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", tile, "TOPLEFT", PAD, -y)
    b.npc, b.open, b.disp = e and e.npc, e and e.open, disp
    if e and e.open then
      b.text:SetText((discover and MARK_OPEN or "") .. e.name)
      b.level:SetText(ns.LevelText(ns.BeastInfo(e.npc) or {}))
    else
      b.text:SetText(MARK_HIDDEN .. text)
      b.level:SetText("")
    end
    return y + LINE_H
  end

  -- Eine Kachel füllen; liefert ihre Höhe
  local function fillTile(t, tile, fam, discover)
    t.tip = nil
    t.pick.tile = nil
    t.pick:Hide()
    local y = PAD + IMG_H + 4
    if tile.unknown then
      -- Tiere, deren Skin noch nicht erfasst ist: ohne Bild, nur die Zahl
      t.img:SetSkin(nil)
      t.q:Hide()
      t.title:SetText(L["skin unknown"] .. "\n" .. (tile.n == 1 and L["1 beast, not recorded yet"]
        or (L["%d beasts, not recorded yet"]):format(tile.n)))
      t.bg:SetColorTexture(1, 1, 1, 0.02)
      return y + math.max(LINE_H * 2, math.ceil(t.title:GetStringHeight())) + PAD
    end
    t.bg:SetColorTexture(1, 1, 1, 0.05)
    local title = ""
    if tile.open then
      t.img:SetSkin(tile.disp, fam, CAM_DIST[fam] or CAM_DEFAULT)
      t.q:Hide()
    else
      t.img:SetSkin(nil)
      t.q:Show()
      title = L["hidden skin"]
      t.tip = function()
        GameTooltip:SetText(L["hidden skin"])
        hint((L["Tame a beast with this skin or look at it with “%s”."]):format(ns.BeastLoreName()))
      end
    end
    local merge = ns.skinMerge
    if merge and merge.on then
      t.pick.tile = tile
      t.pick:Show()
      local nums = table.concat(tile.members or { tile.disp }, " + ")
      if merge.first == tile.disp then
        nums = "|cffffd100► bleibt|r " .. nums
        t.bg:SetColorTexture(1, 0.82, 0, 0.15)
      end
      title = title ~= "" and (title .. "\n" .. nums) or nums
    end
    t.title:SetText(title)
    if title ~= "" then y = y + math.max(LINE_H, math.ceil(t.title:GetStringHeight())) end
    local hidden = 0
    for _, e in ipairs(tile.beasts) do
      if e.open then y = line(t, y, e, e.disp or tile.disp, nil, discover) else hidden = hidden + 1 end
    end
    -- verborgene Tiere: höchstens MAX_HIDDEN Zeilen, die letzte fasst den Rest zusammen (wie „Fähigkeiten“)
    for i = 1, math.min(hidden, MAX_HIDDEN) do
      local more = i == MAX_HIDDEN and hidden > MAX_HIDDEN
      local e = { open = false }
      y = line(t, y, e, tile.disp,
        more and (L["and %d more hidden beasts"]):format(hidden - MAX_HIDDEN + 1) or L["hidden beast"], discover)
    end
    return y + PAD
  end

  local function drawFamilies()
    famRows:Reset()
    local y = 0
    for _, fam in ipairs(fams) do
      local b = famRows:Get()
      b.fam = fam
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", 0, -y)
      b.icon:SetTexture((ns.FamilyIcon(fam)))
      b.name:SetText(ns.FamilyName(fam))
      b.count:SetText(ns.TrophyCount(fam))
      b.sel:SetShown(fam == selected)
      y = y + FAM_ROW
    end
    famList:SetContentHeight(y)
  end

  local function drawWall()
    tiles:Reset()
    lines:Reset()
    local view = ns.TrophyView(selected)
    title:SetText(selected and ns.FamilyName(selected) or "")
    if view.discover then
      count:SetText((L["%d of %d beasts studied · %d of %d skins"]):format(view.studied, view.total, view.skinsOpen, view.skins))
    else
      count:SetText((L["%d beasts · %d skins"]):format(view.total, view.skins))
    end
    local info = ns.FamilyInfo and ns.FamilyInfo(selected) or {}
    spec:SetText(L["Specialization"] .. ": " .. (info.spec or L["unknown"]))
    diet:SetText(L["Diet"] .. ": " .. (info.diet or L["unknown"]))
    empty:SetShown(#view.tiles == 0)
    -- drei je Reihe; eine Reihe so hoch wie ihre höchste Kachel
    local top, row = HEAD_H, {}
    local function closeRow()
      local h = 0
      for _, x in ipairs(row) do h = math.max(h, x.h) end
      for _, x in ipairs(row) do x.t:SetHeight(h) end
      top = top + h + TILE_GAP
      row = {}
    end
    for i, tile in ipairs(view.tiles) do
      local t = tiles:Get()
      local col = (i - 1) % COLS
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", wc, "TOPLEFT", col * (TILE_W + TILE_GAP), -top)
      row[#row + 1] = { t = t, h = fillTile(t, tile, selected, view.discover) }
      if col == COLS - 1 then closeRow() end
    end
    if #row > 0 then closeRow() end
    wall:SetContentHeight(top)
  end

  function v:Render()
    v.stale = false
    fams = ns.TrophyFamilies()
    local keep = false
    for _, fam in ipairs(fams) do if fam == selected then keep = true end end
    if not keep then selected = fams[1] end
    drawFamilies()
    drawWall()
  end

  -- neu zeichnen, wenn der Reiter zu sehen ist; sonst beim nächsten Öffnen
  local function refresh()
    if parent:IsVisible() then ns.SafeCall("trophies", v.Render, v) else v.stale = true end
  end
  ns.OnModeChanged(refresh)
  ns.OnShowConfChanged(refresh)
  ns.TrophiesChanged = refresh    -- Zusammenlegen (/fhp skins gleich) und neue Skin-Nummern   -- neue Zähmung, Wildtierkunde, Einstellungen
  parent:HookScript("OnShow", function() if v.stale then ns.SafeCall("trophies", v.Render, v) end end)
  v.stale = true
  return v
end
