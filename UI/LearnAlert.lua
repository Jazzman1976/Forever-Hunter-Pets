-- Forever Hunter Pets · Meldung beim Aufstieg des Pets (#347): ein Banner mit allem, was es lernen könnte, und eine
-- Chatzeile. Bei jeder neuen Stufe und Treuestufe, solange es etwas zu zeigen gibt (ns.LearnList, Core/Upgrades.lua), nie
-- im Kampf und ohne Ton, denn den hat der Aufstieg schon.
--
-- Auslöser ist der Vergleich desselben gerufenen Pets: Stufe oder Treuestufe sind gestiegen. Die Ausbildungspunkte taugen
-- dafür nicht: Den Punkt für eine neue Stufe schreibt das Spiel erst deutlich später gut, das sah wie eine neue
-- Treuestufe aus (Test am 01.01.2027, docs/technik/api-befunde.md). Der erste Stand nach dem Rufen ist nur der
-- Ausgangswert, deshalb wird nichts gespeichert, und beim Rufen, Wechseln und Einloggen kommt kein Banner.
-- Mit jedem Aufstieg kommt auch das gelbe Plus am Pet-Rahmen wieder, selbst wenn die Meldung ausgeschaltet ist.
--
-- Das Banner nutzt die Warteschlange der Spielmeldungen (W.AlertQueue) mit eigener Vorlage (UI/LearnAlert.xml). Geht das in
-- einem Client nicht, bleibt die Chatzeile.
local _, ns = ...
local L = ns.L
local W = ns.W

-- ---- Banner ----
local TEMPLATE = "ForeverHunterPetsLearnAlertTemplate"
local DURATION = 8
local LEFT, TOP = 94, 12          -- linke Kante der Texte und Symbole, rechts neben dem Bild des Pets
local ICON, STEP, PER_ROW = 30, 40, 7
local ROWS_Y, ROW_H = 54, 42      -- obere Kante der Symbole, Höhe einer Reihe samt Platz für die Zeichen
local EDGE = { 0.66, 0.52, 0.24 }

local function onClick(self, button, down)
  if AlertFrame_OnClick and AlertFrame_OnClick(self, button, down) then return end   -- Rechtsklick schließt
  ns.SafeCall("learn", ns.OpenView, "training")
end

-- Symbol einer Fähigkeit mit seinem Zeichen. Ein eigener Knopf, weil der Tooltip sagt, was das Zeichen heißt. Liegt die
-- Maus darauf, hat sie für den Client das Banner verlassen: Es soll trotzdem stehen bleiben
local function createIcon(f)
  local b = CreateFrame("Button", nil, f)
  b:SetSize(ICON + 3, ICON + 3)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.icon = W.AbilityIcon(b, ICON)
  b.icon:SetPoint("CENTER")
  b.sign = ns.CreateUpgradeArrow(b, 18)
  b.sign:SetPoint("CENTER", b, "BOTTOMRIGHT", -2, 3)
  b:SetScript("OnClick", function(_, button, down) onClick(f, button, down) end)
  b:SetScript("OnEnter", function(self)
    if AlertFrame_PauseOutAnimation then AlertFrame_PauseOutAnimation(f) end
    local text, red, green, blue = ns.UpgradeText(self.u.a, self.u)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.u.name, 1, 1, 1)
    GameTooltip:AddLine(text, red, green, blue)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function()
    GameTooltip:Hide()
    if AlertFrame_ResumeOutAnimation then AlertFrame_ResumeOutAnimation(f) end
  end)
  return b
end

-- in den Brauntönen der Spielmeldungen, mit goldenem Rahmen
local function build(f)
  local bg = W.Fill(f, 0.2, 0.15, 0.08, 1)
  pcall(function()
    bg:SetColorTexture(1, 1, 1, 1)
    bg:SetGradient("VERTICAL", CreateColor(0.12, 0.09, 0.05, 1), CreateColor(0.29, 0.23, 0.12, 1))
  end)
  W.Border(f, EDGE, 3)
  f.face = W.BeastIcon(f, 64)
  f.face:SetClass(nil)
  f.face:SetPoint("LEFT", 16, 0)
  f.head = W.Text(f, "GameFontHighlightSmall")
  f.head:SetPoint("TOPLEFT", LEFT, -TOP)
  f.name = W.Text(f, "GameFontNormalLarge")
  f.name:SetPoint("TOPLEFT", LEFT, -TOP - 15)
  f.name:SetPoint("RIGHT", -12, 0)
  f.icons = W.Pool(function() return createIcon(f) end)
end

-- a: { head, name, list }; der Client verwendet die Rahmen wieder
local function fill(f, a)
  if not f.icons then build(f) end
  W.PetFace(f.face)
  f.head:SetText(a.head)
  f.name:SetText(a.name)
  f.icons:Reset()
  for i, u in ipairs(a.list) do
    local b = f.icons:Get()
    b.u = u
    b.icon:SetTexture(ns.AbilityIcon(u.a))
    ns.SetUpgradeArrow(b.sign, u.state)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", LEFT + (i - 1) % PER_ROW * STEP, -ROWS_Y - math.floor((i - 1) / PER_ROW) * ROW_H)
  end
  f:SetHeight(ROWS_Y + math.ceil(#a.list / PER_ROW) * ROW_H + 8)
  f.duration = DURATION
  f:SetScript("OnClick", onClick)
end

local banner = W.AlertQueue("learn", TEMPLATE, fill)

-- ---- Chatzeile ----
-- Ein Spruch zur Stimmung, im Wechsel, dann die Fähigkeiten beim Namen. Die Sprüche müssen zu jeder Familie passen und
-- ohne „er“ oder „sie“ auskommen. %s ist der Name des Pets
local LINES = {
  loyalty = {
    L["%s trusts you more now. Time for a new trick!"],
    L["%s listens to you now. Mostly."],
    L["%s has decided to keep you."],
  },
  level = {
    L["%s can do more than just look good."],
    L["%s has grown stronger and is looking for a new challenge."],
    L["%s is getting bored of growling."],
  },
}
local turn = {}
local function nextLine(kind)
  local list = LINES[kind]
  turn[kind] = (turn[kind] or math.random(#list)) % #list + 1
  return list[turn[kind]]
end

local PARTS = { { "new", L["New to learn:"] }, { "ok", L["Higher rank:"] }, { "lacking", L["You still lack:"] } }
local function namesText(list)
  local parts = {}
  for _, p in ipairs(PARTS) do
    local names = {}
    for _, u in ipairs(list) do
      if u.state == p[1] then names[#names + 1] = u.name end
    end
    if #names > 0 then parts[#parts + 1] = "|cff9a9fa7" .. p[2] .. "|r " .. table.concat(names, ", ") .. "." end
  end
  return table.concat(parts, " ")
end

-- kind: "level" oder "loyalty". false, wenn es nichts zu zeigen gibt
function ns.AnnounceLearn(kind)
  ns.UpdateUpgrades()   -- Stufe und Punkte sind eben erst gestiegen
  local list = ns.LearnList()
  if #list == 0 then return false end
  local name = ns.PetName() or L["Your pet"]
  local level = kind == "level" and ns.PetLevel()
  banner({
    head = level and (L["New level: %d"]):format(level) or L["New loyalty level"],
    -- fehlen nur Ränge, stimmt „kann“ erst, wenn der Jäger sie selbst hat
    name = (ns.LearnCount() > 0 and L["%s can learn something"] or L["%s could learn more"]):format(name),
    list = list,
  })
  ns.Print(nextLine(kind):format(name) .. "\n" .. namesText(list))
  return true
end

-- ---- Auslöser ----
local WAIT = 1.5     -- Stufe, Treue und Punkte kommen als mehrere Ereignisse: zusammen nur ein Banner
local SETTLE = 5     -- nach dem Rufen können die Werte noch nachkommen; so lange gilt jeder Stand als Ausgangswert
-- { guid, level, loyal, total, settled, owed } des gerufenen Pets; owed: Anlass eines Aufstiegs, zu dem es nichts zu zeigen
-- gab. Reichen die Punkte erst, wenn sie nachkommen, wird er dann gemeldet
local watch
local waiting = false

local function note(level, loyal, total)
  watch.level, watch.loyal, watch.total = level or watch.level, loyal or watch.loyal, total or watch.total
end

-- true, wenn es etwas zu zeigen gab
local function advanced(kind)
  ns.UpdateUpgrades()
  ns.ForgetLearnSeen()
  if ns.db and ns.db.ui.petAlert == false then return true end
  return ns.AnnounceLearn(kind)
end

local function rose(new, old) return new ~= nil and old ~= nil and new > old end

local function look()
  local okE, exists = pcall(UnitExists, "pet")
  if not (okE and ns.clean(exists)) then watch = nil; return end
  local okG, guid = pcall(UnitGUID, "pet")
  guid = okG and ns.clean(guid)
  if not guid then return end   -- geheim: nichts vergleichen
  local level, loyal, total = ns.PetLevel(), select(2, ns.PetLoyalty()), (select(2, ns.FreePoints()))
  if not watch or watch.guid ~= guid then
    local w = { guid = guid, level = level, loyal = loyal, total = total, settled = false }
    watch = w
    ns.After(SETTLE, function()
      if watch ~= w then return end
      ns.SafeCall("learn", look)
      w.settled = true
    end)
    return
  end
  if not watch.settled then note(level, loyal, total); return end
  if ns.InCombat() then return end   -- PLAYER_REGEN_ENABLED holt nach, verglichen wird mit dem Stand davor
  local kind = rose(level, watch.level) and "level" or rose(loyal, watch.loyal) and "loyalty"
    or rose(total, watch.total) and watch.owed
  note(level, loyal, total)
  if kind then watch.owed = not advanced(kind) and kind or nil end
end

local function soon()
  if waiting then return end
  waiting = true
  ns.After(WAIT, function()
    waiting = false
    ns.SafeCall("learn", look)
  end)
end
ns.On("UNIT_PET", function(unit) if ns.clean(unit) == "player" then soon() end end)
ns.On("UNIT_LEVEL", function(unit) if ns.clean(unit) == "pet" then soon() end end)
ns.On("UNIT_PET_TRAINING_POINTS", soon)
ns.On("PLAYER_REGEN_ENABLED", soon)
ns.On("PLAYER_ENTERING_WORLD", function() watch = nil; soon() end)

-- Entwicklerbefehl /fhp lernen: das Banner mit den echten Daten des gerufenen Pets, ohne auf einen Aufstieg zu warten;
-- abwechselnd als neue Treuestufe und als neue Stufe, auch bei ausgeschalteter Einstellung; holt wie ein Aufstieg das Plus
-- zurück
local testKind
function ns.LearnTest()
  testKind = testKind == "loyalty" and "level" or "loyalty"
  ns.ForgetLearnSeen()
  if ns.AnnounceLearn(testKind) then return end
  ns.Print(not ns.PetLevel() and "Kein Pet gerufen."
    or not ns.HasBeastTraining() and "Ohne Wildtierausbildung gibt es keine Meldung."
    or "Für dieses Pet gibt es gerade nichts zu zeigen.")
end
