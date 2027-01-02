-- Forever Hunter Pets · EP-Leiste und Stufe am Pet-Rahmen des Clients (#120)
-- Eine schmale EP-Leiste direkt unter dem Pet-Rahmen und die Stufe des Pets in einem kleinen Kreis unten links.
-- Beides sind eigene Rahmen des Addons, an PetFrame gehängt; am PetFrame selbst wird nichts verändert (keine
-- Methoden ersetzt, keine Skripte überschrieben, Lehre aus #5). Verbirgt der Client den Pet-Rahmen, verschwinden
-- beide mit ihm. Fehlt PetFrame oder GetPetExperience (anderes Unit-Frame-Addon, API fehlt), passiert nichts.
-- Nur über Ereignisse, kein OnUpdate.
-- Am Kreis sitzt höchstens ein Zeichen (Core/Upgrades.lua): grüner Pfeil „höherer Rang lernbar“, gelbes Plus „neue
-- Fähigkeit lernbar“ (#347), blauer Pfeil „höherer Rang fehlt dir“ (#340); was genau, sagt der Tooltip des Pets. Alle drei gehen
-- aus, sobald man die Ausbildung geöffnet hat (#349).
local _, ns = ...
local L = ns.L

local BAR_H = 7
local INSET_L, INSET_R = 3, 4          -- Einrückung gegenüber dem Rahmen der Fokusleiste, siehe createBar
local CELLS = 5                        -- Zellen der Leiste: ein Trennstrich alle 20 % (Wunsch des Maintainers, 07.11.2026)
local XP_COLOR = { 0.76, 0.2, 0.73 }   -- Lila nach der EP-Leiste des Spielers ohne Erholung (0,58 / 0 / 0,55), heller
                                        -- (Wunsch des Maintainers im Abschlusstest von #130, 07.11.2026: Blau hob sich zu
                                        -- wenig vom Hintergrund ab, das Lila des Spiels war zu dunkel)
local EDGE = { 0.60, 0.48, 0.32 }      -- Goldton des Pet-Rahmens, aus dem Screenshot gemessen; für Rand und Trennstriche

local function num(v) return tonumber(ns.clean(v)) end

local function call(fn, ...)
  if not fn then return nil end
  local ok, a, b = pcall(fn, ...)
  if not ok then return nil end
  return a, b
end

-- Zahl mit Tausenderpunkten, wie der Client sie schreibt
local function big(n)
  if BreakUpLargeNumbers then
    local s = call(BreakUpLargeNumbers, n)
    if type(s) == "string" then return s end
  end
  return tostring(n)
end

-- Stand des Pets: nil ohne Pet, sonst { level, cur, max, full }. Fehlt ein Wert (geheim oder nicht da), ist er
-- nil; full heißt Höchststufe: Der Client meldet keine EP mehr bis zur nächsten Stufe, oder das Pet hat die
-- Stufe des Jägers erreicht und kann nicht weiter steigen.
function ns.PetXPState()
  if not (UnitExists and ns.clean(call(UnitExists, "pet"))) then return nil end
  local level = UnitLevel and num(call(UnitLevel, "pet"))
  local cur, max = call(GetPetExperience)
  cur, max = num(cur), num(max)
  if not (level or cur) then return nil end
  local hunter = UnitLevel and num(call(UnitLevel, "player"))
  local full = (max ~= nil and max <= 0) or (level ~= nil and hunter ~= nil and level >= hunter)
  return { level = level, cur = cur, max = max, full = full }
end

-- Zeilen für den Tooltip der Leiste
function ns.PetXPTooltip(st)
  if not st then return {} end
  if st.full then
    return { st.level and (L["Level %d – Max"]):format(st.level) or L["Max"] }
  end
  if not (st.cur and st.max and st.max > 0) then return {} end
  local pct = math.floor(st.cur / st.max * 100)
  local out = {}
  if st.level then
    out[1] = (L["Level %d – %s / %s XP (%d%%)"]):format(st.level, big(st.cur), big(st.max), pct)
    out[2] = (L["%s XP to level %d"]):format(big(st.max - st.cur), st.level + 1)
  else
    out[1] = (L["%s / %s XP (%d%%)"]):format(big(st.cur), big(st.max), pct)
  end
  return out
end

-- Was zu zeigen ist, nach Stand und Einstellungen: { bar = bool, fill = 0..1, level = Zahl oder nil }
function ns.PetXPView()
  local ui = (ns.db and ns.db.ui) or {}
  local st = ui.petFrame ~= false and ns.PetXPState() or nil
  local view = { bar = false, fill = 0, level = nil, state = st }
  if not st then return view end
  if ui.petFrameLevel ~= false then view.level = st.level end
  if ui.petFrameXP ~= false and (st.full or (st.cur and st.max and st.max > 0)) then
    view.bar = true
    view.fill = st.full and 1 or math.min(1, math.max(0, st.cur / st.max))
  end
  return view
end

-- ---- Rahmen ----
local bar, badge

-- Wie die EP-Leiste des Spielers: eigener Rahmen, Trennstriche, hier alle 20 % (CELLS Zellen)
local function line(parent, r, g, b, a)
  local t = parent:CreateTexture(nil, "OVERLAY")
  t:SetColorTexture(r, g, b, a)
  return t
end

-- Rahmen aus vier Linien, off px außerhalb der Leiste, 1 px dick
local function border(b, off, r, g, bl, a)
  local top, bottom, left, right = line(b, r, g, bl, a), line(b, r, g, bl, a), line(b, r, g, bl, a), line(b, r, g, bl, a)
  top:SetPoint("TOPLEFT", b, "TOPLEFT", -off, off); top:SetPoint("TOPRIGHT", b, "TOPRIGHT", off, off); top:SetHeight(1)
  bottom:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", -off, -off); bottom:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", off, -off)
  bottom:SetHeight(1)
  left:SetPoint("TOPLEFT", b, "TOPLEFT", -off, off); left:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", -off, -off); left:SetWidth(1)
  right:SetPoint("TOPRIGHT", b, "TOPRIGHT", off, off); right:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", off, -off)
  right:SetWidth(1)
end

-- Trennstriche nach der Breite setzen. Beim Anlegen ist die Breite oft noch 0; deshalb auch bei jeder
-- Aktualisierung und wenn sich die Größe ändert
local function placeTicks(b)
  local w = b:GetWidth()
  if not (w and w > 0) or b.ticksFor == w then return end
  b.ticksFor = w
  for i, t in ipairs(b.ticks) do
    local x = math.floor(w * i / CELLS + 0.5)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", b, "TOPLEFT", x, 0)
    t:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", x, 0)
  end
end

local function createBar()
  local b = CreateFrame("StatusBar", nil, PetFrame)
  b:SetHeight(BAR_H)
  -- unter der Mana- bzw. Fokusleiste des Pets, die Füllung so breit wie die sichtbare Füllung darüber; der eigene
  -- Rand liegt 2 px außen wie der Rand der Leisten darüber, deshalb 4 px Abstand nach oben. Der Rahmen der
  -- Fokusleiste ist breiter als das, was man sieht: im Spiel gemessen (07.11.2026, #120) links 139,5 bis rechts 216,5,
  -- die sichtbare Füllung (wie die Lebensleiste) 142,5 bis 212,5 – also 3 Einheiten links, 4 rechts einrücken
  local mana = PetFrameManaBar
  if mana then
    b:SetPoint("TOPLEFT", mana, "BOTTOMLEFT", INSET_L, -4)
    b:SetPoint("TOPRIGHT", mana, "BOTTOMRIGHT", -INSET_R, -4)
  else
    b:SetWidth(70)
    b:SetPoint("TOPLEFT", PetFrame, "BOTTOMLEFT", 46, 8)
  end
  b:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  b:SetStatusBarColor(XP_COLOR[1], XP_COLOR[2], XP_COLOR[3])
  b:SetMinMaxValues(0, 1)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.bg:SetColorTexture(0, 0, 0, 0.6)
  -- eigener Rand, 2 px außerhalb der Füllung wie bei den Leisten darüber: innen schwarz, außen im Goldton des Pet-Rahmens
  border(b, 1, 0, 0, 0, 1)
  border(b, 2, EDGE[1], EDGE[2], EDGE[3], 1)
  -- Trennstriche zwischen den Zellen
  b.ticks = {}
  for i = 1, CELLS - 1 do
    local t = line(b, EDGE[1], EDGE[2], EDGE[3], 1)
    t:SetWidth(1)
    b.ticks[i] = t
  end
  b:SetScript("OnSizeChanged", placeTicks)
  placeTicks(b)
  b:EnableMouse(true)
  b:SetScript("OnEnter", function(self)
    local lines = ns.PetXPTooltip(ns.PetXPState())
    if #lines == 0 then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(lines[1], 1, 1, 1)
    for i = 2, #lines do GameTooltip:AddLine(lines[i], 0.8, 0.8, 0.8) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:Hide()
  return b
end

-- Kreis aus denselben Texturen wie der Knopf an der Minikarte (UI/Settings.lua), verkleinert
local function createBadge()
  local f = CreateFrame("Frame", nil, PetFrame)
  f:SetSize(32, 32)
  f:SetScale(0.8)   -- nach dem Test größer: bei 0,7 war die Zahl schlecht lesbar (#120)
  f:SetPoint("CENTER", PetFrame, "BOTTOMLEFT", 14, 12)
  f:SetFrameLevel((PetFrame:GetFrameLevel() or 0) + 5)
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  f.bg:SetSize(22, 22)
  f.bg:SetPoint("CENTER")
  f.border = f:CreateTexture(nil, "OVERLAY")
  f.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  f.border:SetSize(54, 54)
  f.border:SetPoint("TOPLEFT")
  f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.text:SetPoint("CENTER", 0, 0)
  -- unten rechts am Kreis, so wenig wie möglich über der Zahl (#340)
  f.arrow = ns.CreateUpgradeArrow(f, 18)
  f.arrow:SetPoint("CENTER", 15, -9)
  f:Hide()
  return f
end

function ns.UpdatePetXP()
  if not bar then return end
  local view = ns.PetXPView()
  if view.bar then
    placeTicks(bar)
    bar:SetValue(view.fill)
    bar:Show()
  else
    bar:Hide()
  end
  if view.level then
    badge.text:SetText(tostring(view.level))
    ns.SetUpgradeArrow(badge.arrow, ns.UpgradeSummary())
    badge:Show()
  else
    badge:Hide()
  end
end

local function build()
  if bar or not (PetFrame and GetPetExperience) then return end
  bar, badge = createBar(), createBadge()
  ns.UpdatePetXP()
end

-- für die Prüfung ohne Spiel (tools/test/szenarien/t120-pet-ep.lua)
function ns.PetXPFrames() return bar, badge end

local function update() ns.SafeCall("petxp", ns.UpdatePetXP) end
ns.OnUpgradesChanged(update)   -- höherer Rang (#340)

-- einmal außerhalb des Kampfs erzeugen; nach einem /reload im Kampf, sobald er vorbei ist
ns.On("PLAYER_LOGIN", function()
  if ns.InCombat() then return end
  ns.SafeCall("petxp", build)
end)
ns.On("PLAYER_REGEN_ENABLED", function() if not bar then ns.SafeCall("petxp", build) end end)
ns.On("PLAYER_ENTERING_WORLD", update)
ns.On("PET_UI_UPDATE", update)
ns.On("PLAYER_LEVEL_UP", update)
ns.On("UNIT_PET_EXPERIENCE", update)
ns.On("UNIT_PET", function(unit) if ns.clean(unit) == "player" then update() end end)
ns.On("UNIT_LEVEL", function(unit)
  unit = ns.clean(unit)
  if unit == "pet" or unit == "player" then update() end
end)
