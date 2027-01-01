-- Forever Hunter Pets · Zeile im Begleiterfenster (#347): „Ausbildungspunkte: 22 · 10 Fähigkeiten lernbar“ über der
-- EP-Leiste; ein Klick öffnet den Reiter „Ausbildung“.
--
-- Ein eigenes Element: Am Fenster des Spiels wird nichts verändert. Es ist ein Kind von PaperDollPetLevelInfo, das genau
-- dann zu sehen ist, wenn die Seite des Pets offen ist, und wird an der EP-Leiste nur ausgerichtet: Die blendet das Spiel
-- aus, wenn es keine EP mehr gibt (docs/technik/api-befunde.md). Kennt der Client das Fenster nicht, gibt es keine Zeile.
local _, ns = ...
local L = ns.L
local W = ns.W

local MIN_W, LINE_H, PAD = 257, 20, 12   -- so breit wie die EP-Leiste, breiter nur, wenn der Text es braucht
local line

local function update()
  if not line then return end
  local free = ns.HasBeastTraining() and ns.PetFamily() and ns.ShownPoints((ns.FreePoints()))
  line:SetShown(free and true or false)
  if not free then return end
  local text, n = (L["Training points: %d"]):format(free), ns.LearnCount()
  if n > 0 then
    text = text .. " · |cff40ff40" .. (n == 1 and L["1 ability learnable"] or (L["%d abilities learnable"]):format(n)) .. "|r"
  end
  line.text:SetText(text)
  line:SetWidth(math.max(MIN_W, line.text:GetStringWidth() + 2 * PAD))
end

local function build()
  local page, bar = PaperDollPetLevelInfo, PetPaperDollFrameExpBar
  if line or not (page and bar) then return end
  local holder = CreateFrame("Frame", nil, page)
  holder:SetAllPoints()
  holder:SetFrameStrata("HIGH")   -- über dem Modell des Pets
  local b = CreateFrame("Button", nil, holder)
  b:SetSize(MIN_W, LINE_H)
  b:SetPoint("BOTTOM", bar, "TOP", 0, 6)
  W.Fill(b, 0.05, 0.05, 0.05, 0.85)
  W.Border(b, { 0.43, 0.33, 0.15 }, 1)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.08)
  b.text = W.Text(b, "GameFontHighlightSmall")
  b.text:SetPoint("CENTER")
  b:SetScript("OnClick", function() ns.SafeCall("petwindow", ns.OpenView, "training") end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["Training"], 1, 1, 1)
    GameTooltip:AddLine(L["Click to see what your pet can learn."], 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  holder:SetScript("OnShow", function() ns.SafeCall("petwindow", update) end)
  line = b
  ns.PetWindowLine = b   -- für die Prüfung ohne Spiel
  update()
end

ns.On("PLAYER_LOGIN", function() ns.SafeCall("petwindow", build) end)
ns.OnUpgradesChanged(update)   -- Stufe, Punkte, Pet, Lernstand (Core/Upgrades.lua)
