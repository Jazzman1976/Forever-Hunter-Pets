-- #338: Die Karten im Reiter „Jagderfolge“ reagieren nicht auf Maus und Klick, weder in „Gebiete“ noch in der
-- Übersicht; der Sprung in den Reiter „Gebiet“ ist weg. Dazu die Zeile zum Zähmen (#332): Satz ohne Stand und Balken,
-- nie unter „Bald geschafft“.
-- lädt: UI/Widgets.lua UI/Feats.lua UI/Main.lua
C_Map = { GetMapInfo = function(id) return { name = "Zone " .. id } end, GetBestMapForUnit = function() return 1433 end }
date = os.date
-- Karten sind alles mit einem Wappen, dazu die Karte eines Gebiets mit ihren Zeilen (goals)
local frames = {}
local plain = CreateFrame
function CreateFrame(kind, ...)
  local f = plain(kind, ...)
  f.kind, f.parentFrame = kind, (select(2, ...))
  f.EnableMouse = function(self, on) self.mouse = on end
  frames[#frames + 1] = f
  return f
end
NS.BuildAbilities = function() return { Render = function() end } end
NS.BuildTraining = function() return { Render = function() end } end
NS.BuildTrophies = function() return { Render = function() end } end
NS.BuildArea = function() return { Render = function() end } end

ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = {}, seenIn = {}, lore = {} }
Login({ loc = {}, seenIn = {}, lore = {}, tourSeen = true })
RunTimers()
NS.db.ui.view = "abilities"
NS.Toggle()
NS.frame.ShowView("feats")
local feats = NS.frame.feats
NS.char.featsDone = { ["group.1417.carrionBirds"] = NOW .. ";3", ["tame.1433.428"] = (NOW - 60) .. ";1" }

local function visible(f)
  while f do
    if f.shown == false then return false end
    f = f.parentFrame
  end
  return true
end
local function cards()
  local out = {}
  for _, f in ipairs(frames) do if (f.goals or f.shield and f.sub) and visible(f) then out[#out + 1] = f end end
  return out
end
local function quiet()
  local list = cards()
  for _, c in ipairs(list) do
    local s = c.scripts
    assert(c.kind == "Frame" and not c.mouse and not c.hl, "Karte ist ein Knopf oder leuchtet auf")
    assert(not (s.OnClick or s.OnEnter or s.OnLeave or s.OnMouseDown or s.OnMouseUp or s.OnMouseWheel), "Karte reagiert auf die Maus")
  end
  return #list
end

feats:Select("overview")
local n = quiet()
local tame
for _, c in ipairs(cards()) do if c.name and c.name.text == "Umwerfend" then tame = c end end
ok(n >= 6 and tame, "Übersicht: kein Klick, kein Tooltip, auch bei Jagderfolgen eines Gebiets (" .. n .. ")")
ok(tame.sub.text:find("^Zähme: Terrorkondor · Zone 1433 · |cff5fd35fGeschafft am "), "Übersicht nennt das Gebiet: " .. tame.sub.text)
feats:Select("zones")
n = quiet()
ok(n > 0, "„Gebiete“, aktuelles Gebiet: kein Klick, kein Tooltip (" .. n .. ")")
feats.zoneDD:SetValue("all")
for _, f in ipairs(frames) do if f.option and f.option.value == "all" then f.scripts.OnClick(f) end end
local m = quiet()
ok(m > n + 30, "„Gebiete“, alle Gebiete ebenso (" .. m .. ")")
ok(NS.db.ui.view == "feats", "der Reiter bleibt offen")

-- ---- Zeile zum Zähmen ----
NS.char.featsDone = {}
feats:Render()
local row
for _, c in ipairs(cards()) do if c.name and c.name.text == "Umwerfend" then row = c end end
ok(row and row.sub.text == "Zähme: Terrorkondor" and row.bar.shown == false and row.shield.points.text == 1,
  "offen: nur der Satz, ohne Stand und Balken")
feats:Select("overview")
local near = false
for _, c in ipairs(cards()) do if c.name and c.name.text == "Umwerfend" then near = true end end
ok(not near, "nie unter „Bald geschafft“")

-- ---- Der Sprung ist weg ----
ok(NS.ShowZone == nil and NS.Locales.deDE["Click: show this zone"] == nil, "ns.ShowZone und der Text entfallen")
