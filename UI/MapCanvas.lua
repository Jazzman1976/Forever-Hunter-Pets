-- Forever Hunter Pets · eigene Karte: Kacheln des Clients mit den Fundorten darauf, und die
-- Kartenseite eines Tiers für die Detailspalte. Die Weltkarte des Spiels bleibt unberührt.
local _, ns = ...
local L = ns.L
local W = ns.W
local D = ns.Data

local MAX_PINS = 150
local WORLD_MAP = 947   -- Azeroth: zeigt das Spiel in einer Instanz (#231, api-befunde.md)
local DISK = W.DISK   -- weiße Kreisscheibe, wird eingefärbt (auch der Punkt im Kästchen, #174)

-- ---- die Karte selbst ----
function ns.CreateMapCanvas(parent, width, height)
  local c = CreateFrame("Frame", nil, parent)
  c:SetSize(width, height)
  if c.SetClipsChildren then c:SetClipsChildren(true) end   -- die Randkacheln ragen über das Kartenbild hinaus
  W.Fill(c, 0.03, 0.03, 0.04, 1)
  c.tiles = {}
  c.msg = W.Text(c, "GameFontDisable", true)
  c.msg:SetPoint("CENTER")
  c.msg:SetWidth(width - 40)
  c.msg:SetJustifyH("CENTER")

  local pinLayer = CreateFrame("Frame", nil, c)
  pinLayer:SetAllPoints()
  pinLayer:SetFrameLevel(c:GetFrameLevel() + 2)
  local pins = W.Pool(function()
    local p = CreateFrame("Frame", nil, pinLayer)
    p:SetSize(7, 7)
    p:EnableMouse(true)
    -- runder Punkt mit dunklem Rand, damit er sich von der Karte abhebt
    p.rim = p:CreateTexture(nil, "BORDER")
    p.rim:SetAllPoints()
    p.rim:SetTexture(DISK)
    p.rim:SetVertexColor(0, 0, 0, 0.9)
    p.dot = p:CreateTexture(nil, "ARTWORK")
    p.dot:SetPoint("TOPLEFT", 1, -1)
    p.dot:SetPoint("BOTTOMRIGHT", -1, 1)
    p.dot:SetTexture(DISK)
    p:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(ns.Decimal(self.x) .. " / " .. ns.Decimal(self.y), 1, 1, 1)
      GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return p
  end)

  -- Hinweisfläche (#175): ein halb durchsichtiger dunkler Rahmen in der Mitte, darin ein Satz, umbrechend. Der
  -- Reiter „Gebiet“ setzt ihn im Entdeckermodus, solange die Karte für das gewählte Tier keinen Fundort zeigt.
  local HINT_PAD = 14
  local hint = CreateFrame("Frame", nil, c)
  hint:SetPoint("CENTER")
  hint:SetFrameLevel(c:GetFrameLevel() + 4)
  local rim = hint:CreateTexture(nil, "BORDER")
  rim:SetAllPoints()
  rim:SetColorTexture(1, 1, 1, 0.25)
  local inner = hint:CreateTexture(nil, "ARTWORK")
  inner:SetPoint("TOPLEFT", 1, -1)
  inner:SetPoint("BOTTOMRIGHT", -1, 1)
  inner:SetColorTexture(0, 0, 0, 0.75)
  local hintText = W.Text(hint, "GameFontHighlight", true)
  hintText:SetDrawLayer("OVERLAY")
  hintText:SetPoint("CENTER")
  hintText:SetWidth(math.floor(width * 0.7))
  hintText:SetJustifyH("CENTER")
  hint:Hide()
  -- text = nil oder "" blendet die Fläche aus
  function c:SetHint(text)
    if not text or text == "" then hint:Hide() return end
    hintText:SetText(text)
    hint:SetSize(math.floor(width * 0.7) + 2 * HINT_PAD, hintText:GetStringHeight() + 2 * HINT_PAD)
    hint:Show()
  end

  -- Erkundete Gebiete: der Client liefert je Gebiet ein Bild, zerlegt in Kacheln von 256 Pixeln.
  -- Die letzte Kachel einer Reihe oder Spalte zeigt nur den Rest, ihre Datei ist aber auf die
  -- nächste Zweierpotenz aufgefüllt – daher der Ausschnitt über SetTexCoord.
  local EXPLORED_TILE = 256
  local explored = W.Pool(function() return c:CreateTexture(nil, "ARTWORK", nil, 1) end)
  local function split(total)
    local n = math.ceil(total / EXPLORED_TILE)
    local rest = total % EXPLORED_TILE
    if rest == 0 then rest = EXPLORED_TILE end
    local file = 16
    while file < rest do file = file * 2 end
    return n, rest, file
  end
  local function drawExplored(mapID, scale, ox, oy)
    for _, e in ipairs(ns.MapExplored(mapID) or {}) do
      local w, h, files = tonumber(e.textureWidth), tonumber(e.textureHeight), e.fileDataIDs
      -- Stücke, die die Weltkarte nur unter dem Mauszeiger aufleuchten lässt, gehören nicht dazu
      if w and h and w > 0 and h > 0 and type(files) == "table" and not e.isShownByMouseOver then
        local cols, restW, fileW = split(w)
        local rows, restH, fileH = split(h)
        for row = 1, rows do
          local ph = row < rows and EXPLORED_TILE or restH
          for col = 1, cols do
            local file = files[(row - 1) * cols + col]
            if file then
              local pw = col < cols and EXPLORED_TILE or restW
              local t = explored:Get()
              t:SetTexture(file)
              t:SetTexCoord(0, col < cols and 1 or pw / fileW, 0, row < rows and 1 or ph / fileH)
              t:SetSize(pw * scale, ph * scale)
              t:ClearAllPoints()
              t:SetPoint("TOPLEFT", ox + ((e.offsetX or 0) + (col - 1) * EXPLORED_TILE) * scale,
                -(oy + ((e.offsetY or 0) + (row - 1) * EXPLORED_TILE) * scale))
            end
          end
        end
      end
    end
  end

  -- Zeigt die Karte mit den Punkten { {x, y}, … } in Prozent. Liefert false, wenn der Client kein Kartenbild hat.
  function c:Show_(mapID, pts, rare)
    hint:Hide()   -- ein Hinweis gehört zur vorigen Karte; wer einen braucht, setzt ihn danach (SetHint)
    for _, t in ipairs(self.tiles) do t:Hide() end
    explored:Reset()
    pins:Reset()
    local a = ns.MapArt(mapID)
    if not a then
      self.msg:SetText(L["The client has no map for this zone."])
      self.msg:Show()
      return false
    end
    self.msg:Hide()
    -- Kartenbild einpassen und mittig setzen
    local scale = math.min(width / a.w, height / a.h)
    local ox, oy = (width - a.w * scale) / 2, (height - a.h * scale) / 2
    for i, file in ipairs(a.textures) do
      local t = self.tiles[i]
      if not t then
        t = self:CreateTexture(nil, "ARTWORK")
        self.tiles[i] = t
      end
      local col, row = (i - 1) % a.cols, math.floor((i - 1) / a.cols)
      t:SetTexture(file)
      t:SetSize(a.tw * scale, a.th * scale)
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", ox + col * a.tw * scale, -(oy + row * a.th * scale))
      t:Show()
    end
    drawExplored(mapID, scale, ox, oy)
    for _, pt in ipairs(pts) do
      local p = pins:Get()
      p.x, p.y = pt[1], pt[2]
      if rare then p.dot:SetVertexColor(1, 0.82, 0, 1) else p.dot:SetVertexColor(0.68, 0.07, 0.05, 1) end   -- das dunkle Rot der Standardknöpfe
      p:ClearAllPoints()
      p:SetPoint("CENTER", self, "TOPLEFT", ox + a.w * scale * pt[1] / 100, -(oy + a.h * scale * pt[2] / 100))
    end
    return true
  end

  -- Instanz (#231): Das Spiel hat keine Karte und das Addon keine Fundorte darin. Wie das Spiel drinnen zeigt die
  -- Fläche die Welt (Azeroth), ohne Pins, mit dem Namen der Instanz und einem kurzen Satz darauf. Gleich in beiden
  -- Reitern (Gebiet, Tierseite unter Fähigkeiten).
  function c:ShowInstance(zone)
    if not self:Show_(WORLD_MAP, {}, false) then self.msg:Hide() end
    self:SetHint(ns.ZoneName(zone) .. "\n" .. L["No map and no spawn points: the game does not reveal them in instances."])
  end

  -- Kein Fundort bekannt (#294, etwa ein Tier nur aus Sichtungen): dieselbe Weltkarte wie bei Instanzen, ohne Pins,
  -- darauf der Text, damit die Tierseite immer gleich aussieht
  function c:ShowNowhere(text)
    if not self:Show_(WORLD_MAP, {}, false) then self.msg:Hide() end
    self:SetHint(text)
  end

  return c
end

-- ---- 3D-Modell eines Tiers ----
-- Der Client zeichnet es selbst (PlayerModel). Erst über die Skin-Nummer (displayID, #289), dann über die
-- NPC-ID; lädt beides nicht, bleibt das Familien-Icon stehen. Ziehen mit der Maus dreht das Modell.
-- Kommt man von einer Trophäe (#290), zeigt es genau deren Skin und nur über die Skin-Nummer: Über die NPC-ID käme bei
-- einem Tier mit mehreren Skins womöglich ein anderer.
-- Jedes Tier und jeder Skin bekommt einen eigenen PlayerModel-Rahmen (#131): Steht ein Tier noch nicht im Kreaturen-Cache des
-- Clients, lädt SetCreature nichts, und ein schon benutzter Rahmen zeigte dann weiter das Modell des vorigen
-- Tiers (ClearModel räumt es nicht weg). Ein frischer Rahmen bleibt in dem Fall leer; das Addon zeigt das
-- Familien-Icon und fragt RETRY_FOR Sekunden lang alle RETRY_EVERY Sekunden nach, bis der Client das Tier kennt.
-- Die Rahmen bleiben bis zum /reload (WoW gibt Rahmen nicht frei); versteckt kosten sie keine Zeichenzeit.
local RETRY_EVERY, RETRY_FOR = 1, 6
local function createModel(parent, size)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(size, size)
  W.Fill(holder, 0, 0, 0, 0.25)
  holder.icon = W.Icon(holder, math.floor(size * 0.4))
  holder.icon:SetPoint("CENTER")
  holder.icon:SetAlpha(0.6)
  holder.models = {}   -- NPC-ID (ohne Skin-Nummer) bzw. „NPC-ID:Skin“ -> eigener PlayerModel-Rahmen
  local m              -- der Rahmen des gerade gezeigten Tiers
  local facing = -0.5
  local function now() return GetTime and GetTime() or 0 end
  local function fileId()
    if not (m and m.GetModelFileID) then return nil end
    local ok, file = pcall(m.GetModelFileID, m)
    file = ok and ns.clean(file) or nil
    if file == 0 then return nil end
    return file
  end
  local function modelFor(key)
    if holder.models[key] then return holder.models[key] end
    local ok, f = pcall(CreateFrame, "PlayerModel", nil, holder)
    if not (ok and f) then return nil end
    f:SetAllPoints()
    if f.EnableMouse then f:EnableMouse(false) end   -- die Maus gehört dem Rahmen darunter (Drehen)
    holder.models[key] = f
    return f
  end
  local function showIcon(self, on)
    if on and self.hasIcon then self.icon:Show() else self.icon:Hide() end
  end

  function holder:Next()
    self.step = self.step + 1
    local try = self.tries[self.step]
    if not try then
      -- alle Wege versucht: in RETRY_EVERY Sekunden von vorn, solange RETRY_FOR nicht um ist
      self.checkAt = nil
      if now() < self.retryUntil then self.retryAt = now() + RETRY_EVERY end
      return
    end
    pcall(m[try[1]], m, try[2])
    pcall(m.SetFacing, m, facing)
    self.checkAt, self.checks = now() + 0.4, 0
  end

  -- disp: Skin-Nummer der Trophäe, von der man kommt (#290); ohne die erste aus den Daten, sonst die NPC-ID
  function holder:SetBeast(npcId, disp)
    if type(disp) ~= "number" then disp = nil end
    local skin = disp or ns.BeastSkins(npcId)[1]
    -- Das Icon erscheint nur, solange der eigene Rahmen des Tiers leer ist; ohne Icon (die eigenen Daten
    -- kennen keins) bleibt der Bereich dann leer
    local icon, fallback = ns.FamilyIcon(ns.BeastFamily(npcId))
    self.hasIcon = not fallback
    if self.hasIcon then self.icon:SetTexture(icon) end
    showIcon(self, false)
    if m then m:Hide() end
    m = modelFor(skin and (npcId .. ":" .. skin) or npcId)
    self.checkAt, self.retryAt = nil, nil
    if not m then showIcon(self, true) return end
    m:Show()
    facing = -0.5
    pcall(m.SetFacing, m, facing)
    if fileId() then return end   -- schon geladen: sofort da
    self.tries = {}
    if skin then self.tries[#self.tries + 1] = { "SetDisplayInfo", skin } end
    if not disp then self.tries[#self.tries + 1] = { "SetCreature", npcId } end
    self.step, self.retryUntil = 0, now() + RETRY_FOR
    self:Next()
  end

  holder:EnableMouse(true)
  holder:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
  holder:SetScript("OnMouseUp", function(self) self.dragX = nil end)
  holder:SetScript("OnHide", function(self) self.dragX = nil end)
  holder:SetScript("OnUpdate", function(self)
    if not m then return end
    -- Solange das Icon steht, in jedem Frame schauen, ob das Modell da ist, damit nie beides zugleich zu sehen ist
    if self.icon:IsShown() and fileId() then showIcon(self, false) end
    -- geladen? Sonst Icon, nach ein paar Blicken den nächsten Weg versuchen, zuletzt nach einer Pause von vorn
    if self.checkAt and now() >= self.checkAt then
      if fileId() then
        self.checkAt, self.retryAt = nil, nil
        showIcon(self, false)
        pcall(m.SetFacing, m, facing)
      else
        showIcon(self, true)
        self.checks = self.checks + 1
        if self.checks >= 4 then self:Next() else self.checkAt = self.checkAt + 0.5 end
      end
    elseif self.retryAt and now() >= self.retryAt then
      self.retryAt, self.step = nil, 0
      self:Next()
    end
    if self.dragX then
      local x = GetCursorPosition()
      facing = facing + (x - self.dragX) * 0.012
      self.dragX = x
      pcall(m.SetFacing, m, facing)
    end
  end)
  return holder
end
ns.CreateBeastModel = createModel   -- für die Prüfung ohne Spiel (tools/test/szenarien/t131-modell.lua)

-- ---- Ruhendes Modell für die Kacheln der Trophäenwand (#291) ----
-- Das ganze Tier als angehaltenes Modell (Probe E, api-befunde.md): SetDisplayInfo mit der Skin-Nummer (braucht keinen
-- Kreaturen-Cache), unsichtbar (Alpha 0), bis der Client es geladen hat (OnModelLoaded); dann 50 Grad gedreht, Kamera
-- auf den Abstand der Familie, angehalten und erst danach eingeblendet. So erscheint es gleich fertig; bis dahin steht
-- das Familien-Icon. Nicht drehbar.
-- Ein Rahmen je Kachel, der den Skin wechselt (Befund vom 19.12.2026): Jeder PlayerModel-Rahmen hält eine eigene
-- Render-Fläche im Grafikspeicher, auch versteckt, und WoW gibt Rahmen nie frei. Mit einem Rahmen je Kachel und Skin
-- liefen beim Zusammenlegen über alle Familien rund 2400 Flächen mit 1,5 GB auf, bis der Client mit „OutOfMemory“
-- abstürzte (gx.log). Die Regel aus #131 (nie einen Rahmen für ein anderes Modell) gilt für SetCreature, das bei einem
-- unbekannten Tier nichts lädt und das alte Modell stehen lässt. Hier schützt Alpha 0: Eingeblendet wird erst, wenn
-- der Rahmen die gewünschte Nummer geladen hat (GetDisplayInfo), sonst bleibt das Icon.
local STILL_FACING, STILL_DIST = 0.87, 1.6
local function pose(m)
  pcall(m.SetFacing, m, STILL_FACING)
  pcall(m.SetCamDistanceScale, m, m.dist or STILL_DIST)
  pcall(m.FreezeAnimation, m, 0, 0, 0)
  pcall(m.SetPaused, m, true)
end

-- hat der Rahmen die gewünschte Nummer geladen? Ohne GetDisplayInfo zählt das Laden selbst
local function hasSkin(m, disp)
  if not m.GetDisplayInfo then return true end
  local ok, d = pcall(m.GetDisplayInfo, m)
  return ok and ns.clean(d) == disp
end

function ns.CreateStillModel(parent, width, height)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(width, height)
  W.Fill(holder, 0, 0, 0, 0.25)
  holder.icon = W.Icon(holder, math.floor(math.min(width, height) * 0.4))
  holder.icon:SetPoint("CENTER")
  holder.icon:SetAlpha(0.6)
  local m   -- der eine Rahmen dieser Kachel, erst beim ersten Skin angelegt

  local function show()
    pose(m)
    m:SetAlpha(1)
    holder.icon:Hide()
  end

  -- disp: Skin-Nummer oder nil (dann bleibt die Fläche leer); fam: Familie fürs Icon; dist: Kameraabstand
  function holder:SetSkin(disp, fam, dist)
    local icon = ns.FamilyIcon(fam)
    self.icon:SetTexture(icon)
    self.icon:SetShown(disp ~= nil)
    if not disp then
      if m then m:Hide() end
      return
    end
    if not m then
      local ok, f = pcall(CreateFrame, "PlayerModel", nil, self)
      if not (ok and f) then return end
      m = f
      m:SetAllPoints()
      if m.EnableMouse then m:EnableMouse(false) end
      m:SetScript("OnModelLoaded", function(s)
        if s.want and hasSkin(s, s.want) then show() end   -- ein verspätetes Laden des vorigen Skins zählt nicht
      end)
      -- Der Client setzt die Kamera eines Modellrahmens beim Einblenden manchmal zurück: Das Tier erscheint dann viel zu
      -- nah, bis das Fenster neu geöffnet wird (Befund des Maintainers, 20.12.2026). Deshalb die Pose bei jedem
      -- Einblenden neu setzen, sofort und noch einmal kurz danach, falls der Client erst nach OnShow zurücksetzt.
      m:SetScript("OnShow", function(s)
        if s:GetAlpha() == 0 then return end
        pose(s)
        if ns.After then ns.After(0.05, function() if s:IsVisible() and s:GetAlpha() > 0 then pose(s) end end) end
      end)
    end
    m.dist = dist
    m:Show()
    if m.want == disp and hasSkin(m, disp) then show() return end   -- derselbe Skin, schon geladen
    m.want = disp
    m:SetAlpha(0)
    pcall(m.SetDisplayInfo, m, disp)
    -- falls OnModelLoaded ausbleibt (das Modell war schon im Speicher): kurz danach selbst nachsehen
    if ns.After then
      ns.After(0.5, function()
        if m.want == disp and m:GetAlpha() == 0 and hasSkin(m, disp) then show() end
      end)
    end
  end
  -- Modell entladen und ausblenden (Gruppenansicht der Trophäenwand, #298): gibt den Grafikspeicher frei; der nächste
  -- SetSkin lädt neu
  function holder:Clear()
    self.icon:Hide()
    if not m then return end
    pcall(m.ClearModel, m)
    m.want = nil
    m:SetAlpha(0)
    m:Hide()
  end
  holder.Model = function() return m end   -- für die Prüfung ohne Spiel

  return holder
end

-- ---- Tierseite: Zurück, Name, Modell, Steckbrief, Zonen-Umschalter, Karte, Fundortzeile ----
-- Eine Seite für die Reiter „Fähigkeiten“, „Trophäen“ (#290) und „Gebiet“ (#337), für jedes Tier, auch eines, das
-- nichts lehrt. Links neben dem Modell der Name, darunter „Stufe · Familie · Status“ und der Steckbrief:
-- Spezialisierung und Ernährung der Familie (ns.FamilyInfo, #292; „unbekannt“, solange niemand sie kennt) und „Lehrt“
-- mit allen Rängen wie im Tooltip des Reiters „Gebiet“ (ns.TeachInfo), mit „! hat dein Pet“ hinter dem Rang (#278). Bis #290 nannte die Unterzeile den
-- Rang, über den man kam.
local MODEL, FACT_W = 130, 100
local STUDIED_MARK = "|TInterface\\RAIDFRAME\\ReadyCheck-Ready:14:14|t "   -- Haken wie bei „alles gefunden“ (#180)

-- „Lehrt“: Fähigkeit · Rang mit „?“ bzw. „!“, „lehrt nichts“ oder „Keine Daten“; Entdeckermodus nur studiert (#169).
-- Eine Zeile je Fähigkeit (Maintainer, 19.12.2026); in den Daten lehrt ein Tier höchstens drei.
function ns.TeachLine(npc)
  local info = ns.TeachInfo(npc, ns.Discovering())
  if not info then return ns.NoData() end
  if #info == 0 then return L["teaches nothing"] .. ns.ConfMark(info.conf) end
  local parts = {}
  for _, e in ipairs(info) do
    local rank = ns.RankLabel(e.a, e.r)
    parts[#parts + 1] = ("|T%s:14:14|t %s"):format(ns.AbilityIcon(e.a), ns.AbilityName(e.a))
      .. (rank ~= "" and (" · " .. rank) or "") .. ns.TeachMark(e.a, e.r, e.conf)
      .. (ns.PetAhead(e.a, e.r) and ("  " .. ns.PetAheadMark(L["your pet has it"])) or "")
  end
  return table.concat(parts, "\n")
end

-- Kopfzeile unter dem Namen: Stufe · Familie · Status (Status nur im Entdeckermodus, dort ist die Seite erst ab
-- „Tier studiert“ offen)
function ns.BeastHeadLine(npc)
  local b = ns.BeastInfo(npc) or {}
  local parts = { (L["Level %s"]):format(ns.LevelText(b)), ns.BeastFamilyText(npc) }
  if ns.Discovering() and ns.Studied(npc) then parts[#parts + 1] = STUDIED_MARK .. ns.StatusWord("known") end
  return table.concat(parts, " · ")
end

function ns.BuildBeastPage(parent, width, height)
  local page = CreateFrame("Frame", nil, parent)
  page:SetSize(width, height)
  page:Hide()

  local model = createModel(page, MODEL)
  model:SetPoint("TOPRIGHT")

  local back = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
  back:SetSize(90, 22)
  back:SetPoint("TOPLEFT")
  back:SetText("< " .. L["Back"])
  back:SetScript("OnClick", function() if page.onBack then page.onBack() end end)

  -- Name, Unterzeile und Steckbrief stehen links neben dem Modell und brechen davor um
  local TEXT_W = width - MODEL - 10
  local name = W.Text(page, "GameFontNormalLarge", true)
  name:SetPoint("TOPLEFT", 0, -32)
  name:SetWidth(TEXT_W)
  local sub = W.Text(page, "GameFontHighlightSmall", true)
  sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -5)
  sub:SetWidth(TEXT_W)
  local facts = {}
  for i, label in ipairs({ "Specialization", "Diet", "Teaches" }) do
    local f = { label = W.Text(page, "GameFontNormalSmall"), value = W.Text(page, "GameFontHighlightSmall", true) }
    f.label:SetWidth(FACT_W)
    f.label:SetText(L[label])
    f.value:SetWidth(TEXT_W - FACT_W)
    facts[i] = f
  end
  page.name, page.sub, page.facts, page.model = name, sub, facts, model   -- für die Prüfung ohne Spiel (t290)

  local mapH = math.floor(width * 668 / 1002)
  local canvas = ns.CreateMapCanvas(page, width, mapH)
  local info = W.Text(page, "GameFontHighlightSmall", true)
  info:SetWidth(width)
  local note = W.Text(page, "GameFontDisableSmall", true)
  note:SetWidth(width)
  note:SetText(L["Spawn points as players have seen them; they show the area, not the exact spot."])
  page.info = info   -- für die Prüfung ohne Spiel (t294)

  local tabs = W.Pool(function()
    -- eigener flacher Knopf: beim Standardknopf sähe die gewählte Zone ausgegraut aus
    local b = CreateFrame("Button", nil, page)
    b:SetHeight(22)
    b.bg = W.Fill(b, 1, 1, 1, 0.08)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.08)
    b.label = W.Text(b, "GameFontHighlightSmall")
    b.label:SetPoint("CENTER")
    b:SetScript("OnClick", function(self) page:ShowZone(self.zone) end)
    return b
  end)

  function page:ShowZone(zoneId)
    self.zone = zoneId
    for i = 1, tabs.used do
      local b = tabs.items[i]
      local on = b.zone == zoneId
      if on then b.bg:SetColorTexture(0.62, 0.83, 0.37, 0.45) else b.bg:SetColorTexture(1, 1, 1, 0.08) end
      if on then b.label:SetTextColor(1, 1, 1) else b.label:SetTextColor(0.7, 0.7, 0.7) end
    end
    if ns.IsInstanceZone(zoneId) then   -- Weltkarte mit Kasten wie im Reiter „Gebiet“ (#231)
      canvas:ShowInstance(zoneId)
      info:SetText(ns.ZoneName(zoneId))
      return
    end
    local pts = ns.Coords(self.npc, zoneId)
    local shown = ns.Sample(pts, MAX_PINS)
    local ok = canvas:Show_(ns.MapForZone(zoneId), shown, ns.IsRare(ns.BeastInfo(self.npc) or { cls = 0 }))
    local text = (#pts == 1 and L["%s: 1 spawn point"] or L["%s: %d spawn points"]):format(ns.ZoneName(zoneId), #pts)
    if ok and #shown < #pts then text = text .. " · " .. (L["%d of them drawn"]):format(#shown) end
    if not ok then
      -- keine Karte: wenigstens ein paar Koordinaten als Text
      local list = {}
      for i, pt in ipairs(ns.Sample(pts, 12)) do list[i] = ns.Decimal(pt[1]) .. " / " .. ns.Decimal(pt[2]) end
      text = text .. "\n" .. table.concat(list, " · ")
    end
    info:SetText(text)
  end

  -- npc: NPC-ID; opts.disp: Skin-Nummer der Trophäe, von der man kommt (#290), sonst zeigt das Modell den ersten Skin;
  -- opts.zone: Gebiet, dessen Karte zuerst erscheint, wenn das Tier dort Fundorte hat (#337), sonst das mit den meisten
  function page:Open(npc, opts)
    self.npc = npc
    local b = ns.BeastInfo(npc) or {}
    name:SetText(ns.BeastName(npc))
    sub:SetText(ns.BeastHeadLine(npc))
    local fam = ns.FamilyInfo and ns.FamilyInfo(ns.BeastFamily(npc)) or {}
    local values = { fam.spec or L["unknown"], fam.diet or L["unknown"], ns.TeachLine(npc) }
    -- unter Name und Unterzeile, je Zeile so hoch wie ihr Wert; was länger ist als das Modell, schiebt die Karte
    local top = 32 + math.ceil(name:GetStringHeight()) + 5 + math.ceil(sub:GetStringHeight()) + 10
    for i, f in ipairs(facts) do
      f.value:SetText(values[i])
      f.label:ClearAllPoints()
      f.label:SetPoint("TOPLEFT", 0, -top)
      f.value:ClearAllPoints()
      f.value:SetPoint("TOPLEFT", FACT_W, -top)
      top = top + math.max(12, math.ceil(f.value:GetStringHeight())) + 4
    end

    -- Zonen mit Fundorten, die mit den meisten Punkten zuerst
    local zones = {}
    for z, n in pairs(ns.ZoneCounts(npc)) do zones[#zones + 1] = { id = z, n = n } end
    table.sort(zones, function(x, y)
      if x.n ~= y.n then return x.n > y.n end
      return x.id < y.id
    end)

    model:SetBeast(npc, opts and opts.disp)

    tabs:Reset()
    local y = math.max(MODEL, top) + 8   -- alles Weitere beginnt unter Modell und Steckbrief
    if #zones > 1 then
      local x = 0
      for _, z in ipairs(zones) do
        local tab = tabs:Get()
        tab.zone = z.id
        tab.label:SetText(ns.ZoneName(z.id) .. " (" .. z.n .. ")")
        tab:SetWidth(tab.label:GetStringWidth() + 20)
        if x > 0 and x + tab:GetWidth() > width then x = 0; y = y + 26 end
        tab:ClearAllPoints()
        tab:SetPoint("TOPLEFT", x, -y)
        x = x + tab:GetWidth() + 4
      end
      y = y + 30
    end

    canvas:ClearAllPoints()
    canvas:SetPoint("TOPLEFT", 0, -y)
    info:ClearAllPoints()
    info:SetPoint("TOPLEFT", canvas, "BOTTOMLEFT", 0, -8)
    note:ClearAllPoints()
    note:SetPoint("TOPLEFT", info, "BOTTOMLEFT", 0, -6)

    canvas:Show()
    note:SetShown(#zones > 0)
    if #zones > 0 then
      local first = zones[1].id
      for _, z in ipairs(zones) do
        if opts and z.id == opts.zone then first = z.id end
      end
      self:ShowZone(first)
    else
      -- kein Fundort: Weltkarte mit dem Satz darauf, wie bei Instanzen (Maintainer, 20.12.2026, #294)
      local where = {}
      for i, z in ipairs(ns.BeastZones(npc)) do where[i] = ns.ZoneName(z) end
      if #where == 0 and b.zoneText and b.zoneText ~= "" then where[1] = b.zoneText end
      canvas:ShowNowhere(L["Spawn point unknown"] .. (#where > 0 and ("\n" .. table.concat(where, ", ")) or ""))
      info:SetText("")
    end
    self:Show()
  end

  return page
end
