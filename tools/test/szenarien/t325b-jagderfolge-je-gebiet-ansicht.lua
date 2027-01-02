-- #325: Reiter „Jagderfolge“ mit denen je Gebiet. Zeilen der Gebietskarte mit Titel, Satz und Stand; einzelne Tiere ohne
-- Stand und Balken; Übersicht mit dem Gebiet; „Bald geschafft“ ohne einzelne Tiere; neue Gebiete zur Wahl.
-- lädt: UI/Widgets.lua UI/Feats.lua UI/Main.lua
local here = 1426
C_Map = { GetMapInfo = function(id) return { name = "Zone " .. id } end, GetBestMapForUnit = function() return here end }
date = os.date
GameTooltip = setmetatable({}, { __index = function() return function() end end })
-- Texte und Knöpfe mitlesen: alles, was gezeichnet und sichtbar ist
local texts, buttons = {}, {}
local plain = CreateFrame
function CreateFrame(kind, ...)
  local f = plain(kind, ...)
  buttons[#buttons + 1] = f   -- auch die Karten, die keine Knöpfe sind (#338)
  f.CreateFontString = function() local t = plain(); t.owner = f; texts[#texts + 1] = t; return t end
  f.SetHeight = function(self, h) self.height = h end
  f.parentFrame = select(2, ...)
  return f
end
local function visible(f)
  while f do
    if f.shown == false then return false end
    f = f.owner or f.parentFrame
  end
  return true
end
local featsPane
local function shown()
  local out = {}
  for _, t in ipairs(texts) do
    local p, inside = t.owner, false
    while p do if p == featsPane then inside = true end p = p.parentFrame end
    if inside and visible(t) and t.text and t.text ~= "" then out[#out + 1] = tostring(t.text) end
  end
  return table.concat(out, "\n")
end
local function has(s) return shown():find(s, 1, true) ~= nil end
local function count(s)
  local n, i = 0, 1
  local all = shown()
  while true do
    local a, b = all:find(s, i, true)
    if not a then return n end
    n, i = n + 1, b + 1
  end
end

NS.BuildAbilities = function() return { Render = function() end } end
NS.BuildTraining = function() return { Render = function() end } end
NS.BuildTrophies = function() return { Render = function() end } end
NS.BuildArea = function() return { Render = function() end } end
local build = NS.BuildFeats
NS.BuildFeats = function(parent)
  featsPane = parent
  parent.IsVisible = function(self) return self.shown ~= false end
  return build(parent)
end

ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = {}, seenIn = {}, lore = {} }
Login({ loc = {}, seenIn = {}, lore = {}, tourSeen = true })
RunTimers()
NS.db.ui.view = "abilities"
NS.Toggle()
local f = NS.frame
f.ShowView("feats")
local feats = f.feats
local dd, zdd = feats.filterDD, feats.zoneDD

-- die Karte eines Gebiets und ihre sichtbaren Zeilen
local function card(map)
  for _, b in ipairs(buttons) do
    if b.goals and b.map == map and b.shown ~= false then
      local rows = {}
      for _, r in ipairs(b.goals) do if r.shown ~= false then rows[#rows + 1] = r.name.text end end
      return b, table.concat(rows, ",")
    end
  end
end
local function cardCount()
  local n = 0
  for _, b in ipairs(buttons) do if b.goals and b.shown ~= false then n = n + 1 end end
  return n
end
local function only(open, done)
  for key, on in pairs({ open = open, done = done }) do
    dd:SetChecked(key, on)
    feats:SetShow(key, on)
  end
end
-- ein Eintrag der Gebietsauswahl: Aufschrift und Klick
local function option(value)
  for _, b in ipairs(buttons) do
    if b.option and b.option.value == value and b.shown ~= false then return b end
  end
end
local function pick(value) option(value).scripts.OnClick(option(value)) end


local function row(map, title)
  local b = card(map)
  for _, r in ipairs(b and b.goals or {}) do if r.shown ~= false and r.name.text == title then return r end end
end

-- ---- Übersicht: leerer Charakter ----
ok(has("Bald geschafft") and not has("Gesucht: "), "„Bald geschafft“ ohne einzelne Tiere")

-- ---- Gebietskarte ----
feats:Select("zones")
pick(1426)
local b, rows = card(1426)
ok(rows == "Kundschafter,Revierkenner,Schneeballschlacht,Bärendienst,Auf dem Holzweg,Von allen guten Geistern,Maniküre gefällig?",
  "Reihenfolge: " .. tostring(rows))
ok(b.height == 24 + 7 * 44 + 4, "Höhe für sieben Zeilen: " .. tostring(b.height))
ok(row(1426, "Kundschafter").sub.text == "Finde 12 Tiere in diesem Gebiet · 0 von 12", "Kundschafter: " .. row(1426, "Kundschafter").sub.text)
local group, single = row(1426, "Schneeballschlacht"), row(1426, "Bärendienst")
ok(group.sub.text == "Finde 3 verschiedene Schneeleoparden · 0 von 3" and group.bar.shown ~= false, "Gruppe: Satz, Stand, Balken")
ok(single.sub.text == "Gesucht: Bjarn" and single.bar.shown == false and single.shield.points.text == 3, "einzelnes Tier: nur der Satz")
ok(zdd.label.text == "Zone 1426 0/7", "Stand in der Auswahl: " .. tostring(zdd.label.text))

-- ---- eben geschafft ----
NS.char.featsDone = { ["beast.1426.1130"] = NOW .. ";1", ["group.1443.carrionBirds"] = (NOW - 60) .. ";3" }
local function find(npc, map) for _, db in ipairs({ NS.char, NS.db }) do db.loc[npc] = { [map] = "AA" } end end
find(3809, 1440); find(3810, 1440)
feats:Render()
local day = os.date("%d.%m.%Y", NOW)
ok(row(1426, "Bärendienst").sub.text == "Gesucht: Bjarn · |cff5fd35fGeschafft am " .. day .. "|r", "mit Datum: " .. row(1426, "Bärendienst").sub.text)
feats:Select("overview")
ok(has("Bärendienst") and has("Gesucht: Bjarn · Zone 1426 · |cff5fd35fGeschafft am "), "Übersicht nennt das Gebiet")
ok(has("Finde 3 verschiedene Aasvögel · Zone 1443 · |cff5fd35fGeschafft am "), "auch bei der Gruppe")
ok(has("Ein Bär kommt selten allein") and has("Finde 3 verschiedene Bären · Zone 1440 · 2 von 3"), "fast voll: unter „Bald geschafft“")
ok(count("Gesucht: ") == 1, "offene einzelne Tiere stehen dort nicht")

-- ---- neue Gebiete ----
feats:Select("zones")
pick(1443)
b, rows = card(1443)
ok(rows == "Schreck, lass nach" and b.height == 72, "neues Gebiet nur mit dem eigenen Jagderfolg")
ok(option(1443).label.text:find("ReadyCheck%-Ready.*Zone 1443 1/1$"), "alles geschafft: Haken")
pick("all")
ok(cardCount() == 35, "35 Gebiete: " .. cardCount())
