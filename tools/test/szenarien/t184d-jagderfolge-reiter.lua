-- #184: Reiter „Jagderfolge“. Sichtbar nur im Entdeckermodus und mit der Einstellung, ganz rechts; verschwindet er
-- offen oder ist er als letzte Ansicht gemerkt, kommt „Fähigkeiten“. Übersicht mit dem Jägerrang, „Zuletzt geschafft“
-- (nur mit Datum) und „Bald geschafft“; Gruppen; Klick auf ein Gebiet; „neu“ bis zum ersten Ansehen.
-- lädt: UI/Widgets.lua UI/Feats.lua UI/Main.lua
local D = NS.Data
C_Map = { GetMapInfo = function(id) return { name = "Zone " .. id } end }
date = os.date
GameTooltip = setmetatable({}, { __index = function() return function() end end })
-- Texte und Knöpfe mitlesen: alles, was gezeichnet und sichtbar ist
local texts, buttons = {}, {}
local plain = CreateFrame
function CreateFrame(kind, ...)
  local f = plain(kind, ...)
  if kind == "Button" then buttons[#buttons + 1] = f end
  f.CreateFontString = function() local t = plain(); t.owner = f; texts[#texts + 1] = t; return t end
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
local zone
NS.BuildArea = function() return { Render = function() end, ShowZone = function(_, map) zone = map end } end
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
ok(f.tabs.feats.shown, "Entdeckermodus: Reiter zu sehen")
ok(f.rank == nil and NS.ShowHunterRank == nil, "kein Jägerrang mehr in der Titelzeile")

-- ---- leerer Charakter ----
f.ShowView("feats")
ok(NS.db.ui.view == "feats" and featsPane.shown, "Reiter offen")
ok(has("0\nDein Jägerrang\nFährtenleser\nNächster Rang: Pirschjäger ab 15 Jagdpunkten."), "Jägerrang als Einleitung")
ok(has("0 von 119 Jagderfolgen geschafft") and has("0 von 245 Jagdpunkten"), "Gesamtstand")
ok(not has("Zuletzt geschafft") and has("Bald geschafft"), "ohne Datum kein „Zuletzt geschafft“")
ok(has("Finde ein Tier · 0 von 1") and has("Studiere ein Tier · 0 von 1") and has("Finde ein rares Tier · 0 von 1") and not has("350") and count(" · 0 von ") == 6, "sechs offene")
ok(has("0 / 97") and has("0 von 185 Jagdpunkten"), "Zähler der Gruppe „Gebiete“")

-- ---- Nachgetragenes ----
local list = {}
for npc, zones in pairs(D.coords) do
  local map = next(zones)
  if D.beasts[npc] and D.beasts[npc].cls == 0 and not NS.Blocked(npc, map) then list[#list + 1] = { npc, map } end
end
table.sort(list, function(x, y) return x[1] < y[1] end)
for i = 1, 40 do
  local npc, map = list[i][1], list[i][2]
  for _, db in ipairs({ NS.char, NS.db }) do db.loc[npc] = { [map] = "AA" }; db.lore[npc] = true end
end
local feats = f.feats
feats:Open()
ok(NS.FeatDone("studied.friend").time == 0, "beim Öffnen geprüft und nachgetragen")
local points = NS.FeatPoints()
local r, nx = NS.HunterRank(points)
ok(points > 0 and has(points .. "\nDein Jägerrang\n" .. NS.L[r.name] .. "\nNächster Rang: " .. NS.L[nx.name] .. " ab " .. nx.at),
  "Jagdpunkte im Wappen, Rang und nächster Rang: " .. points)
ok(not has("Zuletzt geschafft"), "Nachgetragenes steht nicht unter „Zuletzt geschafft“")
ok(count(" von ") >= 6 and NS.char.featsNew["studied.friend"], "die Übersicht nimmt das „neu“ nicht weg")
feats:Select("studied")
ok(has("Studierte Tiere") and has("2 von 6 Jagderfolgen geschafft, 2 von 16 Jagdpunkten"), "Gruppe mit eigenem Stand")
ok(has("Studiere 20 Tiere · |cff5fd35fGeschafft|r |cffff9c3aneu|r"), "geschafft, neu, ohne Datum")
ok(has("Studiere 50 Tiere · 40 von 50"), "offen mit Stand")
feats:Render()
ok(has("neu"), "bleibt „neu“, solange man es ansieht")
feats:Select("found")
ok(not NS.char.featsNew["studied.friend"], "danach nicht mehr neu")
ok(has("Scharfes Auge") and has("neu"), "Gruppe „Gefundene Tiere“")
featsPane.scripts.OnHide(featsPane)
feats:Select("found")
ok(not has("neu"), "auch nach dem Schließen nicht mehr")

-- ---- eben geschafft: Datum und „Zuletzt geschafft“ ----
for i = 41, 50 do NS.StudyByLore(list[i][1], list[i][2], "AA") end
RunTimers()
feats:Select("overview")
local today = os.date("%d.%m.%Y", NOW)
ok(has("Zuletzt geschafft") and has("Studiere 50 Tiere · |cff5fd35fGeschafft am " .. today .. "|r"), "mit Datum: " .. today)
local s = shown()
ok(s:find("Zuletzt geschafft.*Bald geschafft"), "zuerst die zuletzt geschafften")
-- höchstens drei zuletzt, zusammen sechs
for i, id in ipairs({ "prey.sight", "prey.seeker", "prey.legend", "zones.lord" }) do NS.char.featsDone[id] = (NOW + i) .. ";1" end
feats:Render()
ok(count("Geschafft am ") == 3 and has("Herr der Reviere") and not has("Tierkenner"), "höchstens drei, die neuesten")
ok(count("Studiere ") + count("Finde ") + count("Entdecke ") + count("Schaffe ") == 6, "zusammen sechs")
-- ein geschaffter nennt die Zahl von damals
NS.char.featsDone["prey.legend"] = "0;12"
feats:Select("prey")
ok(has("Finde 12 rare Tiere · |cff5fd35fGeschafft"), "Zahl von damals")

-- ---- Gebiete ----
feats:Select("zones")
ok(count("Kundschafter") == 17 and count("Revierkenner") - count("„Revierkenner“") == 17 and has("Zone 1436"), "17 Gebiete mit beiden Zielen")
ok(has("Weitere Gebiete folgen"), "Hinweis auf weitere Gebiete")
ok(has("Schaffe „Revierkenner“ in 10 Gebieten"), "die beiden Reviere nennen den Jagderfolg beim Namen")
-- der Name der Gruppe hängt am Reiter selbst, nicht im Bildlauf
local function titleOwner(text)
  for _, t in ipairs(texts) do if t.text == text and t.owner == featsPane and visible(t) then return true end end
  return false
end
ok(not titleOwner("Gebiete"), "„Gebiete“ ohne Überschrift, dort steht die Auswahl (#321)")
feats:Select("abilities")
ok(titleOwner("Fähigkeiten"), "Überschrift rollt nicht mit")
feats:Select("overview")
ok(not titleOwner("Fähigkeiten"), "Übersicht ohne diese Überschrift")
feats:Select("zones")
ok(has("Finde 10 Tiere in diesem Gebiet · ") and has("Studiere 10 Tiere in diesem Gebiet · "), "Satz und Stand je Ziel (#325)")
NS.char.featsDone["scout.1436"] = "0;8"
feats:Render()
ok(has("Finde 8 Tiere in diesem Gebiet · |cff5fd35fGeschafft"), "geschafft: die Zahl von damals")
local card
for _, b in ipairs(buttons) do if b.map == 1436 and b.goals and b.shown ~= false then card = b end end
card.scripts.OnClick(card)
ok(zone == 1436 and NS.db.ui.view == "area" and not featsPane.shown, "Klick öffnet das Gebiet im Reiter „Gebiet“")

-- ---- Sichtbarkeit ----
f.ShowView("feats")
NS.char.feats = false
NS.ModeChanged()
ok(not f.tabs.feats.shown and NS.db.ui.view == "abilities" and not featsPane.shown, "Einstellung aus: Reiter weg, „Fähigkeiten“")
f.ShowView("feats")
ok(NS.db.ui.view == "abilities", "lässt sich dann nicht öffnen")
NS.char.feats = true
NS.ModeChanged()
ok(f.tabs.feats.shown and NS.db.ui.view == "abilities", "wieder an: Reiter da, Ansicht bleibt")
f.ShowView("feats")
NS.char.discover = false
NS.ModeChanged()
ok(not f.tabs.feats.shown and NS.db.ui.view == "abilities", "Komplettmodus: Reiter weg")
NS.char.discover = true
NS.ModeChanged()
-- der letzte Rang
for i, at in ipairs({ 0, 1, 2, 3, 4, 5 }) do NS.HUNTER_RANKS[i].at = at end
f.ShowView("feats")
feats:Select("overview")
ok(has("Meister der Wildnis\nHöchster Rang erreicht."), "höchster Rang")
