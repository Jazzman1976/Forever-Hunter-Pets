-- Forever Hunter Pets · das Fenster: verschiebbar, merkt sich seine Position, schließt mit ESC
local _, ns = ...
local L = ns.L

local W, H = 900, 632
local PAD, TOP = 12, 44
ns.CONTENT_W, ns.CONTENT_H = W - 2 * PAD, H - TOP - PAD
local main

local function create()
  local f = CreateFrame("Frame", "ForeverHunterPetsFrame", UIParent)
  f:SetSize(W, H)
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  local pos = ns.db.ui.pos
  if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER") end
  f:SetScript("OnDragStart", function(self)
    if ns.OnFrameMoveStart then ns.OnFrameMoveStart() end
    self:StartMoving()
  end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.db.ui.pos = { p, rp, x, y }
    if ns.OnFrameMoved then ns.OnFrameMoved() end
  end)
  f:Hide()
  table.insert(UISpecialFrames, "ForeverHunterPetsFrame")

  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints()
  f.bg:SetColorTexture(0.06, 0.07, 0.09, 1)
  ns.W.Border(f)

  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(24, 24)
  f.icon:SetPoint("TOPLEFT", 12, -10)
  f.icon:SetTexture(ns.AddonIcon())
  f.icon:SetTexCoord(ns.AddonIconCoords(0.08))

  f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  f.close:SetPoint("TOPRIGHT", -2, -2)

  -- Zahnrad links neben dem Schließen-Knopf: öffnet die Einstellungen des Addons
  f.gear = CreateFrame("Button", nil, f)
  f.gear:SetSize(20, 20)
  f.gear:SetPoint("RIGHT", f.close, "LEFT", -2, 0)
  f.gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
  f.gear:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
  f.gear:SetScript("OnClick", function() ns.SafeCall("settings", ns.OpenSettings) end)
  f.gear:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(L["Settings"], 1, 1, 1)
    GameTooltip:Show()
  end)
  f.gear:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- vor dem Zahnrad: welcher Modus gilt (Wunsch des Nutzers); vor der Wahl im Startdialog nichts
  f.mode = ns.W.Text(f, "GameFontDisableSmall")
  f.mode:SetPoint("RIGHT", f.gear, "LEFT", -6, 0)
  local function showMode()
    f.mode:SetText(not ns.ModeChosen() and "" or ns.Discovering() and L["Explorer mode"] or L["Complete mode"])
  end
  showMode()
  ns.OnModeChanged(showMode)
  -- Hover erklärt den Modus und wirbt im Komplettmodus für den Entdeckermodus, ohne ihn zu empfehlen (#177);
  -- Klick öffnet die Einstellungen (#42). Die Schrift
  -- selbst empfängt keine Maus, deshalb ein unsichtbarer Knopf darüber; ohne Text (vor der Wahl) ist er 0 breit.
  f.modeHover = CreateFrame("Button", nil, f)
  f.modeHover:SetAllPoints(f.mode)
  f.modeHover:SetScript("OnClick", function() ns.SafeCall("settings", ns.OpenSettings) end)
  f.modeHover:SetScript("OnEnter", function(self)
    if not ns.ModeChosen() then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    if ns.Discovering() then
      GameTooltip:SetText(L["Explorer mode"], 1, 1, 1)
      GameTooltip:AddLine(L["You are in explorer mode. If you would rather see all details right away, switch explorer mode off in the settings."], 0.8, 0.8, 0.8, true)
    else
      GameTooltip:SetText(L["Complete mode"], 1, 1, 1)
      GameTooltip:AddLine(L["You are in complete mode. There are no challenges here and no hunt of your own, but you see all details. Why not give explorer mode a try?"], 0.8, 0.8, 0.8, true)
    end
    GameTooltip:AddLine(L["Click: open the settings"], 0.4, 0.8, 1)
    GameTooltip:Show()
  end)
  f.modeHover:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- Inhaltsbereich unter der Titelzeile, je Ansicht ein eigener Rahmen an derselben Stelle
  f.content = CreateFrame("Frame", nil, f)
  f.content:SetPoint("TOPLEFT", PAD, -TOP)
  f.content:SetPoint("BOTTOMRIGHT", -PAD, PAD)
  local function pane()
    local p = CreateFrame("Frame", nil, f.content)
    p:SetAllPoints()
    return p
  end
  local abilitiesPane, trainingPane, areaPane, trophiesPane, featsPane = pane(), pane(), pane(), pane(), pane()

  f.abilities = ns.BuildAbilities(abilitiesPane)
  f.training = ns.BuildTraining(trainingPane)
  f.area = ns.BuildArea(areaPane)
  f.trophies = ns.BuildTrophies(trophiesPane)
  f.feats = ns.BuildFeats(featsPane)

  -- Reiter links in der Titelzeile; die Filter gehören der Ansicht „Fähigkeiten“ und sitzen dort
  local tabs = {}
  local function show(key)
    -- „Jagderfolge“ gibt es nur im Entdeckermodus und mit der Einstellung (#184); gemerkt ist die Ansicht je Konto
    if key == "feats" and not ns.FeatsOn() then key = "abilities" end
    ns.db.ui.view = key
    abilitiesPane:SetShown(key == "abilities")
    trainingPane:SetShown(key == "training")
    areaPane:SetShown(key == "area")
    trophiesPane:SetShown(key == "trophies")
    featsPane:SetShown(key == "feats")
    for k, tab in pairs(tabs) do
      local on = k == key
      if on then tab.bg:SetColorTexture(0.62, 0.83, 0.37, 0.35) else tab.bg:SetColorTexture(1, 1, 1, 0.06) end
      if on then tab.label:SetTextColor(1, 1, 1) else tab.label:SetTextColor(1, 0.82, 0) end
      tab.bar:SetShown(on)
    end
    if key == "training" then f.training:Render() end
    if key == "area" then f.area:Render() end
    if key == "trophies" then f.trophies:Render() end
    if key == "feats" then f.feats:Open() end
  end
  local x = 8
  -- Reihenfolge: Fähigkeiten, Gebiet, Trophäen, Ausbildung (Wunsch des Nutzers, 16.10.2026; Trophäen seit #291),
  -- ganz rechts Jagderfolge (Maintainer, 26.12.2026, #184): So bleibt keine Lücke, wenn der Reiter fehlt
  for _, t in ipairs({ { "abilities", L["Abilities"] }, { "area", L["Zone"] }, { "trophies", L["Trophies"] },
    { "training", L["Training"] }, { "feats", L["Hunting feats"] } }) do
    local tab = CreateFrame("Button", nil, f)
    tab.bg = ns.W.Fill(tab, 1, 1, 1, 0.06)
    tab.hl = tab:CreateTexture(nil, "HIGHLIGHT")
    tab.hl:SetAllPoints()
    tab.hl:SetColorTexture(1, 1, 1, 0.08)
    -- der aktive Reiter trägt unten einen Balken: Form, nicht nur Farbe (#59)
    tab.bar = tab:CreateTexture(nil, "ARTWORK")
    tab.bar:SetColorTexture(1, 1, 1, 1)
    tab.bar:SetHeight(2)
    tab.bar:SetPoint("BOTTOMLEFT")
    tab.bar:SetPoint("BOTTOMRIGHT")
    tab.bar:Hide()
    tab.label = ns.W.Text(tab, "GameFontNormal")
    tab.label:SetPoint("CENTER")
    tab.label:SetText(t[2])
    tab:SetSize(tab.label:GetStringWidth() + 28, 24)
    tab:SetPoint("LEFT", f.icon, "RIGHT", x, 0)
    tab:SetScript("OnClick", function() show(t[1]) end)
    tabs[t[1]] = tab
    x = x + tab:GetWidth() + 4
  end

  f:SetScript("OnShow", function()
    if trainingPane:IsShown() then f.training:Render() end
    if trophiesPane:IsShown() then f.trophies:Render() end
    if areaPane:IsShown() then f.area:Render() end
    if featsPane:IsShown() then f.feats:Open() end
  end)
  -- Entdeckermodus oder „Jagderfolge“ umgeschaltet: Reiter zeigen bzw. verbergen; war er offen, weiter zu „Fähigkeiten“
  local function featsTab()
    tabs.feats:SetShown(ns.FeatsOn())
    if featsPane:IsShown() and not ns.FeatsOn() then show("abilities") end
  end
  ns.OnModeChanged(featsTab)

  -- für die Tour (UI/Tour.lua, #178): Reiter umschalten und auf ihre Knöpfe zeigen
  f.ShowView, f.tabs = show, tabs

  local view = ns.db.ui.view
  show((view == "training" or view == "area" or view == "trophies" or view == "feats") and view or "abilities")
  featsTab()
  return f
end

-- Öffnet das Fenster mit dieser Ansicht, für Klicks auf Banner (UI/FeatAlert.lua, UI/LearnAlert.lua), die Zeile im
-- Begleiterfenster (UI/PetWindow.lua) und den Hinweis in „Ausbildung“ (UI/Training.lua); während der Tour bleibt deren Ansicht
function ns.OpenView(key)
  if not (ns.frame and ns.frame:IsShown()) then ns.Toggle() end
  if ns.frame and ns.frame:IsShown() and not (ns.TourStep and ns.TourStep()) then ns.frame.ShowView(key) end
end

-- „Fähigkeiten“ mit diesem Rang öffnen (#349)
function ns.OpenRank(a, r)
  ns.OpenView("abilities")
  if ns.frame and ns.frame:IsShown() and ns.db.ui.view == "abilities" then ns.frame.abilities:ShowRank(a, r) end
end

function ns.Toggle()
  -- ein Charakter ohne gewählten Modus wird erst gefragt (UI/ModeDialog.lua), damit nichts spoilert
  if not ns.ModeChosen() then
    ns.ShowModeDialog(ns.Toggle)
    return
  end
  if not main then
    main = create()
    ns.frame = main
  end
  main:SetShown(not main:IsShown())
  -- beim ersten Öffnen im Entdeckermodus die Tour (#178), auch gleich nach der Wahl in der Startansicht
  if main:IsShown() and ns.MaybeTour then ns.SafeCall("tour", ns.MaybeTour) end
  -- nach einem Update einmal je Konto „Neue Version“ (#242), über dem Fenster; nicht, solange die Tour läuft
  if main:IsShown() and ns.MaybeNews then ns.SafeCall("news", ns.MaybeNews) end
end
