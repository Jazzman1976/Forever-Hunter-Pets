-- #300: W.BeastIcon – rundes Icon mit feinem Rand, dazu der Drache des Clients je Einstufung. Geprüft werden die
-- Wahl des Rahmens, die Wiederverwendung (kein Drache vom vorigen Tier) und Clients ohne Maske oder ohne den Atlas.
-- lädt: UI/Widgets.lua
-- Dazu W.AbilityIcon: eckig, derselbe Rand, abgerundete Ecken nur, wenn der Client die Maske kennt.
local W = NS.W
local SILVER = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver-Winged"
local GOLD = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold"
local SIZES = { [SILVER] = { 99, 83 }, [GOLD] = { 80, 79 }, [GOLD .. "-Winged"] = { 99, 81 } }

-- Rahmen, der seine Texturen mitschreibt. opt.noMask: Client ohne Masken; opt.noAtlas: Client ohne diese Atlanten
local function parent(opt)
  local p = { made = {} }
  local function texture()
    local t = { shown = true, w = 0, h = 0 }
    function t:SetTexture(f) self.file = f end
    function t:SetSize(w, h) self.w, self.h = w, h end
    function t:GetWidth() return self.w end
    function t:GetHeight() return self.h end
    function t:SetAtlas(a)
      if opt.noAtlas then self.w, self.h = 0, 0 return end
      self.atlas, self.w, self.h = a, SIZES[a][1], SIZES[a][2]
    end
    function t:Show() self.shown = true end
    function t:Hide() self.shown = false end
    function t:SetShown(v) self.shown = v and true or false end
    function t:SetPoint(...) self.point = { ... } end
    function t:ClearAllPoints() self.point = nil end
    function t:SetAllPoints() end
    function t:SetTexCoord(l) self.crop = l end
    function t:SetVertexColor(c) self.color = c end
    function t:SetDrawLayer() end
    function t:AddMaskTexture(m) self.mask = m end
    p.made[#p.made + 1] = t
    return t
  end
  function p:CreateTexture() return texture() end
  function p:CreateMaskTexture()
    if opt.noMask then error("keine Masken") end
    return texture()
  end
  return p
end
local function build(opt)
  local p = parent(opt or {})
  local icon = W.BeastIcon(p, 20)
  local rim, dragon, mark
  for _, t in ipairs(p.made) do
    if t ~= icon and t ~= icon.mask and t.file == W.DISK then rim = t end
  end
  for _, t in ipairs(p.made) do
    if t ~= icon and t ~= icon.mask and tostring(t.file):find("QuestionMark", 1, true) then mark = t end
    if t ~= icon and t ~= icon.mask and not t.file then dragon = t end
  end
  return icon, rim, dragon, mark
end

local icon, rim, dragon, mark = build()
ok(icon.mask ~= nil and rim ~= nil and dragon ~= nil, "rund ausgeschnitten, mit Rand")
ok(rim.w == 23 and rim.h == 23 and rim.point[1] == "CENTER" and rim.point[2] == icon and not rim.point[4],
  "Rand: um dieselbe Mitte, rundum gleich breit")
ok(not dragon.shown, "ohne Einstufung kein Drache")
ok(icon.crop < 0.08 and mark.crop == 0.08, "das Tierbild weiter herausgezoomt, das Fragezeichen wie bisher")
icon:SetClass(0)
ok(rim.shown and not dragon.shown, "normales Tier: nur der Rand")
for cls, want in pairs({ [1] = GOLD, [2] = SILVER, [3] = GOLD .. "-Winged", [4] = SILVER }) do
  icon:SetClass(cls)
  ok(dragon.shown and dragon.atlas == want and rim.shown, "Einstufung " .. cls .. ": " .. tostring(dragon.atlas))
  local w = dragon.w
  icon:SetClass(cls)
  ok(dragon.w == w and math.abs(w - SIZES[want][1] * 20 / 54) < 0.001, "zweimal gesetzt, gleich groß: " .. w)
end
icon:SetClass(nil)
ok(rim.shown and not dragon.shown, "wiederverwendet für ein normales Tier: Drache weg")
icon:SetClass(4)
icon:SetClass(false)
ok(not rim.shown and not dragon.shown, "false: gar kein Rahmen (Kachel „+n“)")
icon:SetClass(0)
ok(rim.shown, "danach wieder mit Rand")

-- Fragezeichen: ganz im Kreis (kleiner, auf dunklem Grund), danach wieder ein Bild in voller Größe
icon:SetFace(nil)
ok(icon.file == W.DISK and icon.color < 0.1 and mark.shown and mark.w < 16, "Fragezeichen kleiner auf dunklem Grund")
ok(mark.mask == icon.mask and mark.point[4] > 0 and mark.point[5] < 0, "nach rechts unten in die Mitte gerückt")
ok(icon.w == 20, "der Kreis bleibt gleich groß")
icon:SetClass(false)
ok(not mark.shown, "Kachel „+n“: auch kein Fragezeichen")
icon:SetFace("Bild")
ok(icon.file == "Bild" and icon.color == 1 and not mark.shown, "wiederverwendet: Bild in voller Größe")

icon, rim = build({ noMask = true })
icon:SetClass(4)
icon:SetFace(nil)
ok(icon.w == 20 and icon.file:find("QuestionMark", 1, true), "ohne Masken: Fragezeichen in voller Größe")
ok(rim == nil and icon.mask == nil, "Client ohne Masken: eckiges Icon, kein Rahmen, kein Fehler")
icon, rim, dragon = build({ noAtlas = true })
icon:SetClass(4)
ok(rim.shown and not dragon.shown, "Client ohne den Atlas: nur der Rand")

-- ---- Fähigkeiten: eckig ----
local function square(known)
  C_Texture = { GetAtlasInfo = function(a) return known and a == "UI-HUD-ActionBar-IconFrame-Mask" and {} or nil end }
  SIZES["UI-HUD-ActionBar-IconFrame-Mask"] = { 64, 64 }
  return W.AbilityIcon(parent({}), 22)
end
local a = square(true)
ok(a.w == 22 and a.rim.w == 25 and a.rim.point[1] == "CENTER" and a.rim.point[2] == a, "eckig: Rand rundum gleich breit")
ok(a.mask and a.rim.mask and a.mask ~= a.rim.mask and a.mask.w < a.rim.mask.w, "abgerundete Ecken für Bild und Rand")
ok(math.abs(a.mask.w - 22 * 64 / 45) < 0.001, "Maske im Verhältnis der Aktionsleiste")
a = square(false)
ok(a.mask == nil and a.rim.mask == nil and a.rim.shown, "Client ohne die Maske: gerade Ecken, Rand bleibt")
C_Texture = nil
ok(W.AbilityIcon(parent({}), 22).rim, "Client ohne C_Texture: kein Fehler")
