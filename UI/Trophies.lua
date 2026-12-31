-- Forever Hunter Pets · Reiter „Trophäen“ (#291, Epic #185): alle Tiere nach Familie und Skin, wie ein Pokédex.
-- Oben links die Gebietsauswahl wie im Reiter „Gebiet“ (Change Request des Maintainers, 19.12.2026): „Aktuelles
-- Gebiet“ (vorgewählt, folgt dem Spieler), „Alle Gebiete“, jede Zone; gemerkt wird sie wie dort nicht. Mit einem Gebiet
-- zeigen Liste, Zähler und Kacheln nur dessen Tiere, Familien und Kacheln ohne Tier dort fallen weg.
-- Links die Familien nach Namen, Zeilen wie im Reiter „Gebiet“ (40 hoch, Icon 28, Change Request vom 19.12.2026):
-- oben der Name, im Entdeckermodus rechts daneben der Zähler der studierten Tiere („3 / 12“), darunter klein
-- „15 verschiedene Trophäen aus 21 bekannten Tieren“ (mit Gebiet nur dessen).
-- Rechts der Kopf der Familie und die Trophäen als Kacheln, zwei je Reihe, jede Reihe so hoch wie ihre höchste Kachel.
-- Kachel: das ganze Tier als ruhendes Modell (ns.CreateStillModel), darunter die Tiere mit Haken bzw. rotem
-- Fragezeichen, die Stufe nur bei studierten. Verborgenes zeigt beim Überfahren einen Tooltip mit goldenem Hinweis ohne
-- Namen; ein Klick darauf tut nichts. Ein Klick auf ein studiertes Tier öffnet die Tierseite (#290) mit dem Skin der
-- Kachel an derselben Stelle, „Zurück“ führt zur Wand. Logik und Reihenfolge: Core/Trophies.lua.
-- Entwicklerbefehl /fhp skins edit (Core/Trophies.lua): Jede Kachel zeigt ihre Skin-Nummern, ein Klick aufs Bild legt
-- gleiches Aussehen zusammen, Umschalt-Klick trennt; „bleibt“ markiert die zuerst gewählte Kachel (Wort und Farbe;
-- ohne „►“, das die Schrift des Clients nicht hat, #298).
-- Dazu (#298) der Kameraabstand je Familie (Kopf) und je Kachel und die Gruppenansicht („Gruppe n“) mit „Lösen“; ohne
-- Editiermodus ist davon nichts zu sehen.
-- Gezeichnet wird beim Öffnen, bei einer Auswahl, bei einem Moduswechsel und bei neuen Beobachtungen, solange der
-- Reiter offen ist; im Hintergrund merkt er sich nur, dass er veraltet ist (wie „Fähigkeiten“, #50).
local _, ns = ...
local L = ns.L
local W = ns.W

-- linke Spalte so breit wie die Listen in „Fähigkeiten“ und „Gebiet“ (Maintainer, 19.12.2026: Gleiches gleich);
-- rechts passen dann zwei Kacheln je Reihe
local FAM_W, GAP, FAM_ROW, FILTER_H = 400, 12, 40, 32   -- FAM_ROW wie ROW_H im Reiter „Gebiet“
local CURRENT, ALL = "current", "all"   -- Werte der Gebietsauswahl
local COLS, TILE_GAP, IMG_H, LINE_H, PAD = 2, 8, 120, 16, 6
local ZOOM_H = 18   -- Zeile mit dem Kameraabstand im Editiermodus (#298)
-- Gruppenansicht im Editiermodus (#298): höchstens GRP_MAX Modelle zugleich (Grafikspeicher, Befund aus #185), GRP_COLS je
-- Reihe, bei mehr Nummern blättern
local GRP_MAX, GRP_COLS, GRP_IMG_H = 8, 4, 100
local ICON_UNKNOWN = W.ICON_UNKNOWN
local MARK_OPEN = "|TInterface\\RAIDFRAME\\ReadyCheck-Ready:12:12|t "
local ICON_DONE = "Interface\\RAIDFRAME\\ReadyCheck-Ready"   -- Gebiet mit allen Trophäen offen, wie im Reiter „Gebiet“
local MARK_HIDDEN = "|TInterface\\Icons\\INV_Misc_QuestionMark:12:12|t "

-- Kameraabstand des ruhenden Modells: ns.SkinCamDist (Core/Trophies.lua), Werte aus tools/eigene/kamera.json (#298)

local function hint(text) GameTooltip:AddLine(text, 1, 0.82, 0, true) end   -- gold wie im Reiter „Gebiet“ (#175)

-- „[Icon] Beißen, [Icon] Ducken“ aus ns.FamilyAbilities (#345): alphabetisch wie im Reiter „Fähigkeiten“, „?“ hinter
-- Unsicherem, ohne Rang; „unbekannt“, wenn die Liste leer ist
local function abilityNames(list)
  if #list == 0 then return L["unknown"] end
  local rows, parts = {}, {}
  for i, e in ipairs(list) do
    local name = ns.AbilityName(e.a)
    rows[i] = { key = W.SortKey(name), text = ("|T%s:14:14|t "):format(ns.AbilityIcon(e.a)) .. name .. ns.ConfMark(e.conf) }
  end
  table.sort(rows, function(x, y) return x.key < y.key end)
  for i, r in ipairs(rows) do parts[i] = r.text end
  return table.concat(parts, ", ")
end

function ns.BuildTrophies(parent)
  local v = {}
  local H = ns.CONTENT_H
  -- rechts so breit wie die Detailspalte in „Fähigkeiten“; die Tierseite füllt sie wie dort
  local RIGHT_W = ns.CONTENT_W - FAM_W - GAP

  -- ---- oben links: das Gebiet ----
  local follow, zone = true, nil   -- zone: uiMapID oder nil für alle Gebiete
  local dd
  -- Im Entdeckermodus trägt jedes Gebiet seinen Stand, offene von allen Trophäen aller Familien („Brachland 3/12“, mit
  -- Haken, wenn alle offen sind), wie die Zonen im Reiter „Gebiet“ (Change Request des Maintainers, 19.12.2026);
  -- „Alle Gebiete“ trägt die Summe. Im Komplettmodus kein Stand, wie dort.
  local tallies, sum = {}, nil
  local function withTally(name, t)
    if not t then return name end
    local done = t.total > 0 and t.open >= t.total
    return (done and ("|T%s:14:14|t "):format(ICON_DONE) or "") .. ("%s %d/%d"):format(name, t.open, t.total)
  end
  local function zoneLabel(z) return withTally(ns.ZoneName(z), tallies[z]) end
  local function zoneOptions()
    local options = { { value = CURRENT, label = L["Current zone"] }, { value = ALL, label = withTally(L["All zones"], sum) } }
    for _, z in ipairs(ns.DiscoverZones()) do options[#options + 1] = { value = z, label = zoneLabel(z) } end
    return options
  end
  dd = W.Dropdown(parent, FAM_W, zoneOptions(), function(value)
    follow = value == CURRENT
    if not follow then zone = value ~= ALL and value or nil end
    v:Render()
  end)
  dd:SetPoint("TOPLEFT", 0, 0)
  dd:SetValue(CURRENT)
  -- Zonenliste neu lesen (eine frisch entdeckte Zone erscheint ohne /reload) und der aktuellen Zone folgen
  local function followZone()
    if ns.Discovering() then
      tallies, sum = ns.TrophyZoneTallies()
    else
      tallies, sum = {}, nil
    end
    dd:SetOptions(zoneOptions())
    if not follow then return end
    zone = ns.HereZone() or zone   -- ohne Karte (etwa in mancher Instanz) bleibt die letzte Zone
    dd.label:SetText(L["Current zone"] .. (zone and (": " .. zoneLabel(zone)) or ""))
  end

  -- ---- links: die Familien ----
  local famList = W.Scroll(parent, FAM_W, H - FILTER_H)
  famList:SetPoint("TOPLEFT", 0, -FILTER_H)
  W.Fill(famList, 0, 0, 0, 0.25)
  -- ein Gebiet ohne bekannte Tiere, etwa eine Hauptstadt: derselbe Satz wie im Reiter „Gebiet“
  local none = W.Text(famList.content, "GameFontDisable", true)
  none:SetPoint("TOPLEFT", 4, -8)
  none:SetWidth(famList.contentWidth - 8)
  none:SetText(L["No beasts known in this zone yet."])
  local fams = {}
  local selected, set
  local famRows = W.Pool(function()
    local b = CreateFrame("Button", nil, famList.content)
    b:SetSize(famList.contentWidth, FAM_ROW)
    b.sel = W.Selection(b)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.06)
    b.icon = W.BeastIcon(b, 26)   -- rund wie die Tiere in „Gebiet“ (#300), eine Familie hat keine Einstufung
    b.icon:SetPoint("CENTER", b, "LEFT", 22, 0)
    b.count = W.Text(b, "GameFontHighlightSmall")
    b.count:SetPoint("TOPRIGHT", -6, -5)
    b.name = W.Text(b, "GameFontHighlight")
    b.name:SetPoint("TOPLEFT", 44, -4)
    b.name:SetPoint("TOPRIGHT", b.count, "TOPLEFT", -6, 1)
    b.sub = W.Text(b, "GameFontHighlightSmall")
    b.sub:SetPoint("TOPLEFT", 44, -22)
    b.sub:SetPoint("TOPRIGHT", -6, -22)
    b:SetScript("OnClick", function(self)
      ns.db.ui.trophyFam = self.fam
      if v.closePage then v.closePage() end   -- eine offene Tierseite schließt, die Wand der Familie erscheint
      v:Render()
    end)
    return b
  end)

  -- ---- rechts: Kopf und Kacheln ----
  local wall = W.Scroll(parent, RIGHT_W, H - FILTER_H)
  wall:SetPoint("TOPLEFT", FAM_W + GAP, -FILTER_H)
  local wc, WW = wall.content, wall.contentWidth
  local TILE_W = math.floor((WW - (COLS - 1) * TILE_GAP) / COLS)

  -- ---- Editiermodus (/fhp skins edit): Kameraabstand (#298) ----
  -- Zeile „[-] 1,3 [+] [Standard] eigen“: „+“ holt das Tier näher (kleinerer Abstand), „-“ rückt es weg, „Standard“
  -- löscht nur den eigenen Wert; dahinter, woher der Wert kommt (Wort, nicht nur Farbe). Texte deutsch wie bei allen
  -- Entwicklerbefehlen. kind "fam" (key = Familie) oder "skin" (key = Haupt-Nummer der Kachel).
  local function zoomRow(owner)
    local r = CreateFrame("Frame", nil, owner)
    r:SetHeight(ZOOM_H)
    local function tip(b, text)
      b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(text)
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    local function btn(text, w, hint, fn)
      local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
      b:SetSize(w, ZOOM_H)
      b:SetText(text)
      b:SetScript("OnClick", function() ns.SafeCall("skins", fn) end)
      tip(b, hint)
      return b
    end
    r.minus = btn("-", 22, "weiter weg (Abstand + 0,1)", function() ns.CamStep(r.kind, r.key, ns.CAM_STEP, r.fam) end)
    r.minus:SetPoint("LEFT", 0, 0)
    r.val = W.Text(r, "GameFontHighlightSmall")
    r.val:SetPoint("LEFT", r.minus, "RIGHT", 4, 0)
    r.val:SetWidth(24)
    r.plus = btn("+", 22, "näher (Abstand - 0,1)", function() ns.CamStep(r.kind, r.key, -ns.CAM_STEP, r.fam) end)
    r.plus:SetPoint("LEFT", r.val, "RIGHT", 4, 0)
    r.std = btn("Standard", 64, "eigenen Wert löschen", function() ns.CamReset(r.kind, r.key) end)
    r.std:SetPoint("LEFT", r.plus, "RIGHT", 6, 0)
    r.src = W.Text(r, "GameFontHighlightSmall")
    r.src:SetPoint("LEFT", r.std, "RIGHT", 6, 0)
    function r:Set(kind, key, fam)
      self.kind, self.key, self.fam = kind, key, fam
      local v, src
      if kind == "fam" then v, src = ns.FamCamDist(key) else v, src = ns.SkinCamDist(fam, key) end
      self.val:SetText((("%.1f"):format(v):gsub("%.", ",")))
      self.src:SetText(src)
      self.std:SetEnabled(src == "eigen")
      self:Show()
    end
    r:Hide()
    return r
  end

  -- Name der Familie in der Kopfzeile neben der Gebietsauswahl, in Schrift und Lage wie der Kartentitel im Reiter
  -- „Gebiet“ und die Überschrift in „Ausbildung“ (Change Request des Maintainers, 19.12.2026)
  local title = W.Text(parent, "GameFontNormal")
  title:SetPoint("LEFT", parent, "TOPLEFT", FAM_W + GAP, -12)
  local count = W.Text(wc, "GameFontHighlight", true)
  count:SetPoint("TOPLEFT", 0, 0)
  count:SetWidth(WW)
  local spec = W.Text(wc, "GameFontHighlightSmall", true)
  spec:SetPoint("TOPLEFT", 0, -20)
  spec:SetWidth(WW)
  local diet = W.Text(wc, "GameFontHighlightSmall", true)
  diet:SetPoint("TOPLEFT", 0, -36)
  diet:SetWidth(WW)
  -- was die Familie von Tieren lernen kann: gemeinsame Fähigkeiten und die, die nur sie lernt (#345)
  local shared = W.Text(wc, "GameFontHighlightSmall", true)
  shared:SetPoint("TOPLEFT", 0, -52)
  shared:SetWidth(WW)
  local special = W.Text(wc, "GameFontHighlightSmall", true)
  special:SetPoint("TOPLEFT", 0, -68)
  special:SetWidth(WW)
  local HEAD_H = 92
  -- Abstand der ganzen Familie, nur im Editiermodus, unter dem Steckbrief der Familie
  local famZoomLabel = W.Text(wc, "GameFontHighlightSmall")
  famZoomLabel:SetPoint("TOPLEFT", 0, -HEAD_H + 6)
  famZoomLabel:SetText("Familie:")
  local famZoom = zoomRow(wc)
  famZoom:SetPoint("TOPLEFT", 52, -HEAD_H + 8)
  famZoom:SetWidth(WW - 52)
  local empty = W.Text(wc, "GameFontDisable", true)
  empty:SetPoint("TOPLEFT", 0, -HEAD_H)
  empty:SetWidth(WW)
  empty:SetText(L["No beasts known in this family yet."])

  -- Tierseite an derselben Stelle wie die Wand; „Zurück“ zeigt wieder die Wand
  local page = ns.BuildBeastPage(parent, RIGHT_W, H)
  page:SetPoint("TOPLEFT", FAM_W + GAP, 0)
  page.onBack = function()
    page:Hide()
    wall:Show()
    title:Show()
  end
  local function openPage(npc, disp)
    GameTooltip:Hide()
    wall:Hide()
    title:Hide()   -- die Tierseite hat ihren eigenen Kopf
    page:Open(npc, { disp = disp })
  end
  -- ---- Gruppenansicht (nur im Editiermodus, #298) ----
  -- An der Stelle der Wand wie die Tierseite: alle Skin-Nummern einer Kachel nebeneinander, jede mit ihrem Modell im
  -- Abstand der Kachel (damit man sie vergleichen kann), Nummer, „Haupt“ an der Haupt-Nummer (Wort und Farbe), Zahl
  -- der Tiere (Namen im Tooltip) und „Lösen“. Höchstens GRP_MAX Modelle; die Rahmen entstehen beim ersten Öffnen und
  -- werden beim Schließen, beim Verlassen des Editiermodus und beim Schließen des Reiters entladen. Es ist immer nur
  -- eine Gruppe offen; bleibt nach dem Lösen nur eine Nummer, schließt die Ansicht. Die Tiere kommen aus dem Index der
  -- ganzen Familie, nicht aus dem gewählten Gebiet.
  local grp = CreateFrame("Frame", nil, parent)
  grp:SetSize(RIGHT_W, H)
  grp:SetPoint("TOPLEFT", FAM_W + GAP, 0)
  grp:Hide()
  grp.page = 1
  local grpBack = CreateFrame("Button", nil, grp, "UIPanelButtonTemplate")
  grpBack:SetSize(90, 22)
  grpBack:SetPoint("TOPLEFT")
  grpBack:SetText("< " .. L["Back"])
  local grpTitle = W.Text(grp, "GameFontNormal")
  grpTitle:SetPoint("LEFT", grpBack, "RIGHT", 10, 0)
  local grpNext = CreateFrame("Button", nil, grp, "UIPanelButtonTemplate")
  grpNext:SetSize(24, 22)
  grpNext:SetPoint("TOPRIGHT")
  grpNext:SetText(">")
  local grpPage = W.Text(grp, "GameFontHighlightSmall")
  grpPage:SetPoint("RIGHT", grpNext, "LEFT", -6, 0)
  local grpPrev = CreateFrame("Button", nil, grp, "UIPanelButtonTemplate")
  grpPrev:SetSize(24, 22)
  grpPrev:SetPoint("RIGHT", grpPage, "LEFT", -6, 0)
  grpPrev:SetText("<")
  local CELL_GAP = 8
  local CELL_W = math.floor((RIGHT_W - (GRP_COLS - 1) * CELL_GAP) / GRP_COLS)
  local CELL_H = GRP_IMG_H + 2 * LINE_H + ZOOM_H + 12
  local cells = {}
  local fillGroup, closeGroup

  local function newCell(i)
    local c = CreateFrame("Frame", nil, grp)
    c:SetSize(CELL_W, CELL_H)
    c:SetPoint("TOPLEFT", ((i - 1) % GRP_COLS) * (CELL_W + CELL_GAP), -(32 + math.floor((i - 1) / GRP_COLS) * (CELL_H + CELL_GAP)))
    c.bg = W.Fill(c, 1, 1, 1, 0.05)
    c.img = ns.CreateStillModel(c, CELL_W, GRP_IMG_H)
    c.img:SetPoint("TOP")
    c.hover = CreateFrame("Frame", nil, c)
    c.hover:SetAllPoints(c.img)
    c.hover:EnableMouse(true)
    c.hover:SetScript("OnEnter", function(self)
      local cell = c
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(tostring(cell.disp or ""))
      for _, name in ipairs(cell.names or {}) do GameTooltip:AddLine(name, 1, 1, 1) end
      GameTooltip:Show()
    end)
    c.hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    c.num = W.Text(c, "GameFontHighlightSmall")
    c.num:SetPoint("TOPLEFT", c.img, "BOTTOMLEFT", 2, -4)
    c.count = W.Text(c, "GameFontHighlightSmall")
    c.count:SetPoint("TOPLEFT", c.num, "BOTTOMLEFT", 0, -2)
    c.release = CreateFrame("Button", nil, c, "UIPanelButtonTemplate")
    c.release:SetSize(64, ZOOM_H)
    c.release:SetPoint("TOPLEFT", c.count, "BOTTOMLEFT", -2, -4)
    c.release:SetText("Lösen")
    c.release:SetScript("OnClick", function()
      local cell = c
      ns.SafeCall("skins", function()
        grp.busy = true   -- SkinRelease zeichnet neu; die Ansicht folgt erst danach der neuen Haupt-Nummer
        local new = ns.SkinRelease(grp.main, cell.disp, grp.members)
        grp.busy = false
        if new then grp.main = new end
        fillGroup()
      end)
    end)
    c:Hide()
    return c
  end

  closeGroup = function()
    if not grp:IsShown() then return end
    for _, c in ipairs(cells) do
      c.img:Clear()
      c:Hide()
    end
    grp:Hide()
    grp.fam, grp.main, grp.members = nil, nil, nil
    wall:Show()
    title:Show()
  end
  grpBack:SetScript("OnClick", function() closeGroup() end)

  fillGroup = function()
    local merge = ns.skinMerge
    local f = grp.fam and ns.TrophyIndex().fams[grp.fam]
    local members = f and f.members[grp.main]
    if not (merge and merge.on and members and #members > 1) then closeGroup() return end
    grp.members = members
    local pages = math.ceil(#members / GRP_MAX)
    grp.page = math.max(1, math.min(grp.page, pages))
    grpTitle:SetText(("Gruppe %d – %d Skins"):format(grp.main, #members))
    grpPage:SetText(("Seite %d/%d"):format(grp.page, pages))
    grpPrev:SetShown(pages > 1)
    grpNext:SetShown(pages > 1)
    grpPage:SetShown(pages > 1)
    local dist = ns.SkinCamDist(grp.fam, grp.main)
    for i = 1, GRP_MAX do
      local d = members[(grp.page - 1) * GRP_MAX + i]
      local c = cells[i]
      if d and not c then
        c = newCell(i)
        cells[i] = c
      end
      if c and d then
        c.disp = d
        c.img:SetSkin(d, grp.fam, dist)
        c.names = {}
        for npc, own in pairs(f.own[grp.main] or {}) do
          if own == d then c.names[#c.names + 1] = ns.BeastName(npc) end
        end
        table.sort(c.names)
        local n = #c.names
        c.num:SetText(d == grp.main and ("|cffffd100Haupt|r " .. d) or tostring(d))
        c.count:SetText(n == 1 and "1 Tier" or (n .. " Tiere"))
        if d == grp.main then c.bg:SetColorTexture(1, 0.82, 0, 0.15) else c.bg:SetColorTexture(1, 1, 1, 0.05) end
        c:Show()
      elseif c then
        c.img:Clear()
        c:Hide()
      end
    end
  end
  grpPrev:SetScript("OnClick", function() grp.page = grp.page - 1 fillGroup() end)
  grpNext:SetScript("OnClick", function() grp.page = grp.page + 1 fillGroup() end)

  local function openGroup(fam, main)
    if page:IsShown() then page.onBack() end
    GameTooltip:Hide()
    grp.fam, grp.main, grp.page = fam, main, 1
    wall:Hide()
    title:Hide()   -- die Gruppenansicht hat ihren eigenen Kopf
    grp:Show()
    fillGroup()
  end

  -- Klick auf eine Familie links schließt die Tierseite (Change Request des Maintainers, 19.12.2026) und die Gruppe
  v.closePage = function()
    if page:IsShown() then page.onBack() end
    closeGroup()
  end
  -- Moduswechsel: Die Tierseite zeigte sonst ein Tier, das der Entdeckermodus noch nicht kennt (wie in „Fähigkeiten“)
  ns.OnModeChanged(function()
    if page:IsShown() then page.onBack() end
    closeGroup()
  end)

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
    -- Kameraabstand dieser Kachel, nur im Editiermodus (#298), zwischen Bild und Titel
    t.zoom = zoomRow(t)
    t.zoom:SetPoint("TOPLEFT", t.img, "BOTTOMLEFT", 0, -4)
    t.zoom:SetWidth(TILE_W - 2 * PAD)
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
    -- Zusammenlegen (nur mit /fhp skins edit): Klickfläche über dem Bild, über dem Tooltip-Rahmen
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
    -- Gruppe ansehen (nur im Editiermodus, bei mehr als einer Nummer, #298): oben rechts im Bild, über der Klickfläche
    t.group = CreateFrame("Button", nil, t, "UIPanelButtonTemplate")
    t.group:SetSize(72, ZOOM_H)
    t.group:SetPoint("TOPRIGHT", t.img, "TOPRIGHT", -2, -2)
    t.group:SetFrameLevel(t.pick:GetFrameLevel() + 1)
    t.group:SetScript("OnClick", function(self)
      if self.main then ns.SafeCall("trophies", openGroup, self.fam, self.main) end
    end)
    t.group:Hide()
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
        GameTooltip:SetText(W.HiddenBeasts(self.n))
        hint((self.n == 1 and L["Tame this beast or look at it with “%s”."]
          or L["Tame one of these beasts or look at it with “%s”."]):format(ns.BeastLoreName()))
      end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
      if self.open and self.npc then openPage(self.npc, self.disp) end   -- Verborgenes: ein Klick tut nichts
    end)
    return b
  end)

  -- Zeile unter einer Kachel; e = { npc, open, … } aus ns.TrophyView, nil für die n verborgenen Tiere zusammen
  local function line(tile, y, e, disp, discover, n)
    local b = lines:Get()
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", tile, "TOPLEFT", PAD, -y)
    b.npc, b.open, b.disp, b.n = e and e.npc, e ~= nil, disp, n
    if e then
      b.text:SetText((discover and MARK_OPEN or "") .. e.name)
      b.level:SetText(ns.LevelText(ns.BeastInfo(e.npc) or {}))
    else
      b.text:SetText(MARK_HIDDEN .. W.HiddenBeasts(n))
      b.level:SetText("")
    end
    return y + LINE_H
  end

  -- Eine Kachel füllen; liefert ihre Höhe
  local function fillTile(t, tile, fam, discover)
    t.tip = nil
    t.pick.tile = nil
    t.pick:Hide()
    t.zoom:Hide()
    t.group:Hide()
    local y = PAD + IMG_H + 4
    local title = ""
    if tile.unknown then
      -- Tiere, deren Skin noch nicht erfasst ist: ohne Bild, darunter die Tiere wie unter jeder Kachel (#294)
      t.img:SetSkin(nil)
      t.q:Hide()
      title = L["skin unknown"] .. "\n" .. (tile.n == 1 and L["1 beast, not recorded yet"]
        or (L["%d beasts, not recorded yet"]):format(tile.n))
      t.bg:SetColorTexture(1, 1, 1, 0.02)
    elseif tile.open then
      t.bg:SetColorTexture(1, 1, 1, 0.05)
      t.img:SetSkin(tile.disp, fam, (ns.SkinCamDist(fam, tile.disp)))
      t.q:Hide()
    else
      t.bg:SetColorTexture(1, 1, 1, 0.05)
      t.img:SetSkin(nil)
      t.q:Show()
      title = L["hidden skin"]
      t.tip = function()
        GameTooltip:SetText(L["hidden skin"])
        hint((L["Tame a beast with this skin or look at it with “%s”."]):format(ns.BeastLoreName()))
      end
    end
    local merge = ns.skinMerge
    local zoom = merge and merge.on and tile.open and not tile.unknown
    t.title:ClearAllPoints()
    t.title:SetPoint("TOPLEFT", t.img, "BOTTOMLEFT", 0, zoom and -(8 + ZOOM_H) or -4)
    if zoom then
      t.zoom:Set("skin", tile.disp, fam)
      y = y + ZOOM_H + 4
    end
    if merge and merge.on and not tile.unknown then   -- „Trophäe unbekannt“ hat keine Nummer zum Zusammenlegen
      t.pick.tile = tile
      t.pick:Show()
      local n = #(tile.members or {})
      if n > 1 then
        t.group.fam, t.group.main = fam, tile.disp
        t.group:SetText(("Gruppe %d"):format(n))
        t.group:Show()
      end
      local nums = table.concat(tile.members or { tile.disp }, " + ")
      if merge.first == tile.disp then
        nums = "|cffffd100bleibt|r " .. nums
        t.bg:SetColorTexture(1, 0.82, 0, 0.15)
      end
      title = title ~= "" and (title .. "\n" .. nums) or nums
    end
    t.title:SetText(title)
    if title ~= "" then y = y + math.max(LINE_H, math.ceil(t.title:GetStringHeight())) end
    local hidden = 0
    for _, e in ipairs(tile.beasts) do
      if e.open then y = line(t, y, e, e.disp or tile.disp, discover) else hidden = hidden + 1 end
    end
    -- alle verborgenen Tiere in einer Zeile, wie in „Fähigkeiten“ (#295)
    if hidden > 0 then y = line(t, y, nil, tile.disp, discover, hidden) end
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
      b.icon:SetFace((ns.FamilyIcon(fam)))
      b.name:SetText(ns.FamilyName(fam))
      local st = ns.TrophyStats(fam, set)
      -- im Komplettmodus steht die Zahl der Tiere schon in der zweiten Zeile
      b.count:SetText(ns.Discovering() and ns.TrophyCount(fam, set) or "")
      b.sub:SetText((st.skins == 1 and L["1 skin"] or (L["%d different skins"]):format(st.skins)) .. " "
        .. (st.total == 1 and L["from 1 known beast"] or (L["from %d known beasts"]):format(st.total)))
      b.sel:SetShown(fam == selected)
      y = y + FAM_ROW
    end
    none:SetShown(#fams == 0)
    famList:SetContentHeight(y)
  end

  local function drawWall()
    tiles:Reset()
    lines:Reset()
    local view = ns.TrophyView(selected, set)
    title:SetText(selected and ns.FamilyName(selected) or "")
    -- ohne Familie (Gebiet ohne Tiere) bleibt rechts alles leer; den Satz zeigt die Liste links
    count:SetShown(selected ~= nil)
    spec:SetShown(selected ~= nil)
    diet:SetShown(selected ~= nil)
    shared:SetShown(selected ~= nil)
    special:SetShown(selected ~= nil)
    -- nur Trophäen, keine Tiere: Die zählt der Reiter „Gebiet“ (Change Request des Maintainers, 19.12.2026)
    local text
    if view.discover then
      text = (L["%d of %d skins revealed"]):format(view.skinsOpen, view.skins)
    else
      text = view.skins == 1 and L["1 skin"] or (L["%d skins"]):format(view.skins)
    end
    count:SetText((set and zone) and (ns.ZoneName(zone) .. ": " .. text) or text)
    local info = ns.FamilyInfo and ns.FamilyInfo(selected) or {}
    spec:SetText(L["Specialization"] .. ": " .. (info.spec or L["unknown"]))
    diet:SetText(L["Diet"] .. ": " .. (info.diet or L["unknown"]))
    local both, only = ns.FamilyAbilities(selected)
    shared:SetText(L["Abilities"] .. ": " .. abilityNames(both))
    special:SetText(L["Special ability"] .. ": " .. abilityNames(only))
    -- Editiermodus: eine Zeile für den Abstand der Familie, der Kopf wird so viel höher (#298)
    local edit = ns.skinMerge and ns.skinMerge.on and selected ~= nil
    local headH = edit and (HEAD_H + ZOOM_H + 8) or HEAD_H
    famZoomLabel:SetShown(edit)
    if edit then famZoom:Set("fam", selected) else famZoom:Hide() end
    empty:ClearAllPoints()
    empty:SetPoint("TOPLEFT", 0, -headH)
    empty:SetShown(selected ~= nil and #view.tiles == 0)
    -- COLS je Reihe; eine Reihe so hoch wie ihre höchste Kachel
    local top, row = headH, {}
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
    followZone()
    set = ns.TrophyZoneSet(zone)
    fams = ns.TrophyFamilies(set)
    -- die gemerkte Familie, wenn das Gebiet sie hat, sonst die erste; gemerkt bleibt die gewählte
    selected = nil
    for _, fam in ipairs(fams) do if fam == ns.db.ui.trophyFam then selected = fam end end
    selected = selected or fams[1]
    drawFamilies()
    drawWall()
    -- offene Gruppenansicht: nachziehen; ohne Editiermodus oder mit nur einer Nummer schließt sie (#298)
    if grp:IsShown() and not grp.busy then fillGroup() end
    -- Skin-Nummern der Tiere ohne Nummer selbst lesen, solange der Reiter offen ist (#294, Core/Skins.lua)
    if ns.SkinLiveStart then ns.SkinLiveStart() end
  end

  -- neu zeichnen, wenn der Reiter zu sehen ist; sonst beim nächsten Öffnen. Die Tiere werden dabei neu geordnet (#294):
  -- Sichtungen, Zellen und Zähmungen anderer Spieler bringen neue Tiere auf die Wand.
  local function refresh()
    ns.ResetTrophies()
    if parent:IsVisible() then ns.SafeCall("trophies", v.Render, v) else v.stale = true end
  end
  ns.OnModeChanged(refresh)
  ns.OnShowConfChanged(refresh)   -- neue Zähmung, Wildtierkunde, Einstellungen
  ns.TrophiesChanged = refresh    -- Zusammenlegen (/fhp skins edit) und neue Skin-Nummern
  -- Kameraabstand geändert (#298): nur neu zeichnen, die Ordnung der Tiere bleibt; die Modelle behalten ihren Skin und
  -- bekommen den neuen Abstand
  ns.TrophiesRedraw = function()
    if parent:IsVisible() then ns.SafeCall("trophies", v.Render, v) else v.stale = true end
  end
  ns.On("ZONE_CHANGED_NEW_AREA", refresh)   -- „Aktuelles Gebiet“ folgt dem Spieler
  ns.On("PLAYER_ENTERING_WORLD", refresh)
  -- beim Öffnen immer neu: Was seit dem letzten Mal gesammelt oder geteilt wurde, steht dann auf der Wand (#294)
  parent:HookScript("OnShow", function()
    ns.ResetTrophies()
    ns.SafeCall("trophies", v.Render, v)
  end)
  parent:HookScript("OnHide", function()
    if ns.SkinLiveStop then ns.SkinLiveStop() end
    closeGroup()   -- gibt die Modelle der Gruppenansicht frei (#298)
  end)
  v.title, v.count, v.dd, v.none, v.page = title, count, dd, none, page   -- für die Prüfung ohne Spiel
  v.shared, v.special, v.tiles, v.famZoomLabel = shared, special, tiles, famZoomLabel
  v.famZoom, v.group, v.groupCells = famZoom, grp, cells
  v.stale = true
  return v
end
