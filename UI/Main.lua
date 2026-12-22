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

  -- Jägerrang vor der Modusanzeige, in Gold (#181): nur im Entdeckermodus, aus den gefundenen Tieren über alle Zonen
  -- (ns.ZoneTallies, dieselbe Summe wie die Gesamtzeile im Reiter „Gebiet“). Gezählt wird beim Öffnen des Fensters
  -- und beim Zeichnen des Reiters „Gebiet“ (der reicht seine Summe herein), nie im Hintergrund. Kein Hinweis im Chat
  -- beim Aufstieg, das gehört zu den Erfolgen (#184).
  f.rank = ns.W.Text(f, "GameFontNormalSmall")
  f.rank:SetPoint("RIGHT", f.mode, "LEFT", -12, 0)
  local rankFound
  function ns.ShowHunterRank(total)
    if not ns.Discovering() then
      rankFound = nil
      f.rank:SetText("")
      return
    end
    if not total then total = select(2, ns.ZoneTallies()) end
    rankFound = total.found
    f.rank:SetText(L[ns.HunterRank(rankFound).name])
  end
  f.rankHover = CreateFrame("Frame", nil, f)
  f.rankHover:SetAllPoints(f.rank)
  f.rankHover:EnableMouse(true)
  f.rankHover:SetScript("OnEnter", function(self)
    if not rankFound then return end
    local rank, nextRank = ns.HunterRank(rankFound)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:SetText((L["Hunter rank: %s"]):format(L[rank.name]), 1, 1, 1)
    GameTooltip:AddLine(rankFound == 1 and L["You have found 1 beast."]
      or (L["You have found %d beasts."]):format(rankFound), 0.8, 0.8, 0.8, true)
    if nextRank then
      GameTooltip:AddLine((L["Next rank: %s from %d beasts found."]):format(L[nextRank.name], nextRank.at),
        0.8, 0.8, 0.8, true)
    else
      GameTooltip:AddLine(L["Highest rank reached."], 0.8, 0.8, 0.8, true)
    end
    GameTooltip:Show()
  end)
  f.rankHover:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- Inhaltsbereich unter der Titelzeile, je Ansicht ein eigener Rahmen an derselben Stelle
  f.content = CreateFrame("Frame", nil, f)
  f.content:SetPoint("TOPLEFT", PAD, -TOP)
  f.content:SetPoint("BOTTOMRIGHT", -PAD, PAD)
  local function pane()
    local p = CreateFrame("Frame", nil, f.content)
    p:SetAllPoints()
    return p
  end
  local abilitiesPane, trainingPane, areaPane, trophiesPane = pane(), pane(), pane(), pane()

  f.abilities = ns.BuildAbilities(abilitiesPane)
  f.training = ns.BuildTraining(trainingPane)
  f.area = ns.BuildArea(areaPane)
  f.trophies = ns.BuildTrophies(trophiesPane)

  -- Reiter links in der Titelzeile; die Filter gehören der Ansicht „Fähigkeiten“ und sitzen dort
  local tabs = {}
  local function show(key)
    ns.db.ui.view = key
    abilitiesPane:SetShown(key == "abilities")
    trainingPane:SetShown(key == "training")
    areaPane:SetShown(key == "area")
    trophiesPane:SetShown(key == "trophies")
    for k, tab in pairs(tabs) do
      local on = k == key
      if on then tab.bg:SetColorTexture(0.62, 0.83, 0.37, 0.35) else tab.bg:SetColorTexture(1, 1, 1, 0.06) end
      if on then tab.label:SetTextColor(1, 1, 1) else tab.label:SetTextColor(1, 0.82, 0) end
      tab.bar:SetShown(on)
    end
    if key == "training" then f.training:Render() end
    if key == "area" then f.area:Render() end
    if key == "trophies" then f.trophies:Render() end
  end
  local x = 8
  -- Reihenfolge: Fähigkeiten, Gebiet, Trophäen, Ausbildung (Wunsch des Nutzers, 16.10.2026; Trophäen seit #291)
  for _, t in ipairs({ { "abilities", L["Abilities"] }, { "area", L["Zone"] }, { "trophies", L["Trophies"] },
    { "training", L["Training"] } }) do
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
    -- der Reiter „Gebiet“ zählt ohnehin und setzt dabei den Jägerrang (#181); sonst einmal hier zählen
    if areaPane:IsShown() then f.area:Render() else ns.ShowHunterRank() end
  end)
  -- Moduswechsel bei offenem Fenster: Rang zeigen bzw. verbergen; ist „Gebiet“ zu sehen, zeichnet der neu und setzt ihn
  ns.OnModeChanged(function()
    if f:IsShown() and not areaPane:IsShown() then ns.ShowHunterRank() end
  end)

  -- für die Tour (UI/Tour.lua, #178): Reiter umschalten und auf ihre Knöpfe zeigen
  f.ShowView, f.tabs = show, tabs

  local view = ns.db.ui.view
  show((view == "training" or view == "area" or view == "trophies") and view or "abilities")
  return f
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
