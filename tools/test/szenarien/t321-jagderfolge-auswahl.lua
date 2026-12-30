-- #321: Reiter „Jagderfolge“, die beiden Auswahlen. „Anzeigen“ (offen, geschafft) in Gruppen, Gebieten und Übersicht;
-- Gebietsauswahl nur in „Gebiete“; Karte mit beliebig vielen Zeilen; Zähler ungefiltert; „Filter merken“; „neu“ bleibt,
-- solange es ausgeblendet ist.
-- lädt: UI/Widgets.lua UI/Feats.lua UI/Main.lua
-- Nur die beiden Ziele je Gebiet; mit denen aus #325 siehe t325b
for map in pairs(NS.ZONE_FEATS) do NS.ZONE_FEATS[map] = nil end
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

-- ---- Gruppen links: Reihenfolge und Namen ----
local s, last = shown(), 0
for _, name in ipairs({ "Übersicht", "Gefundene Tiere", "Studierte Tiere", "Besondere Tiere", "Fähigkeiten", "Gebiete" }) do
  local at = s:find("\n" .. name .. "\n", 1, true)
  ok(at and at > last, "Reihenfolge links: " .. name)
  last = at or last
end
local seen, groups = {}, {}
for _, x in ipairs(NS.Feats()) do if not seen[x.group] then seen[x.group] = true; groups[#groups + 1] = x.group end end
for i, g in ipairs(NS.FEAT_GROUPS) do ok(groups[i] == g.key, "die Liste folgt derselben Reihenfolge: " .. g.key) end

-- ---- Vorauswahl ----
ok(dd.label.text == "Anzeigen: alle", "„Anzeigen: alle“: " .. tostring(dd.label.text))
ok(zdd.shown == false, "Übersicht ohne Gebietsauswahl")
feats:Select("studied")
ok(zdd.shown == false, "Gruppe „Studierte Tiere“ ohne Gebietsauswahl")

-- ---- „Anzeigen“ in einer Gruppe ----
NS.char.featsDone = { ["studied.owner"] = "100;1", ["scout.1426"] = "200;12", ["scout.1436"] = "0;10", ["ranger.1436"] = "300;10" }
NS.char.featsNew = { ["scout.1436"] = true }
feats:Render()
ok(has("Tierbesitzer") and has("Tierfreund"), "beide Haken: alles")
only(true, false)
ok(dd.label.text == "Anzeigen: 1 von 2", "Knopf nennt die Haken: " .. tostring(dd.label.text))
ok(not has("Tierbesitzer") and has("Tierfreund"), "nur „offen“")
ok(has("1 von 6 Jagderfolgen geschafft, 1 von 16 Jagdpunkten") and has("1 / 6"), "Summe und Zähler bleiben ungefiltert")
only(false, true)
ok(has("Tierbesitzer") and not has("Tierfreund"), "nur „geschafft“")
ok(has("1 von 6 Jagderfolgen geschafft, 1 von 16 Jagdpunkten") and has("1 / 6"), "Summe und Zähler auch hier gleich")
only(false, false)
ok(not has("Tierbesitzer") and not has("Tierfreund") and has("Zu dieser Auswahl gibt es nichts."), "kein Haken: Hinweis")
feats:Select("prey")
only(false, true)
ok(has("Zu dieser Auswahl gibt es nichts."), "Gruppe ohne Geschafftes: Hinweis")

-- ---- „Anzeigen“ in der Übersicht ----
feats:Select("overview")
ok(has("Dein Jägerrang") and has("4 von 58 Jagderfolgen geschafft"), "Jägerrang und Gesamtstand bleiben")
ok(has("Zuletzt geschafft") and not has("Bald geschafft"), "ohne „offen“ kein „Bald geschafft“")
only(true, false)
ok(not has("Zuletzt geschafft") and has("Bald geschafft"), "ohne „geschafft“ kein „Zuletzt geschafft“")
ok(count("Studiere ") + count("Finde ") + count("Entdecke ") + count("Schaffe ") == 6, "dafür sechs offene")
only(false, false)
ok(has("Dein Jägerrang") and has("Zu dieser Auswahl gibt es nichts."), "kein Haken: Hinweis unter dem Jägerrang")

-- ---- Vorauswahl der Gebiete ----
only(true, true)
feats:Select("zones")
ok(zdd.shown ~= false and zdd.label.text == "Aktuelles Gebiet: Zone 1426 1/2" and cardCount() == 1 and card(1426),
  "„Aktuelles Gebiet“ ist vorgewählt, wie in „Gebiet“ und „Trophäen“: " .. tostring(zdd.label.text))
only(true, false)   -- vor „Alle Gebiete“: Zone 1436 soll noch niemand gesehen haben
pick("all")

-- ---- Karten ----
feats:Select("zones")
local b, rows = card(1426)
ok(rows == "Revierkenner" and b.height == 72, "eine Zeile: " .. tostring(rows) .. ", " .. tostring(b.height))
ok(not card(1436) and cardCount() == 16, "alles geschafft: Karte fehlt")
ok(NS.char.featsNew["scout.1436"], "Ausgeblendetes wird nicht angesehen")
feats:Select("overview")
ok(NS.char.featsNew["scout.1436"], "und bleibt „neu“")
only(true, true)
feats:Select("zones")
b, rows = card(1426)
ok(rows == "Kundschafter,Revierkenner" and b.height == 116, "zwei Zeilen: " .. tostring(b.height))
ok(cardCount() == 17 and has("Weitere Gebiete folgen") and has("Herr der Reviere"), "beide Haken: wie bisher")
local listFeats = NS.Feats
NS.Feats = function()
  local out = listFeats()
  out[#out + 1] = { id = "extra.1426", group = "zones", title = "Dritter: Zone 1426", what = "zoneFound", at = 3, points = 1, map = 1426, label = "Dritter" }
  return out
end
feats:Render()
b, rows = card(1426)
ok(rows == "Kundschafter,Revierkenner,Dritter" and b.height == 160 and cardCount() == 17, "drei Zeilen, auch wenn die dritte nicht dahinter steht: " .. tostring(rows))
ok(option(1426).label.text == "Zone 1426 1/3", "Stand zählt mit: " .. tostring(option(1426).label.text))
NS.Feats = listFeats
feats:Render()
b, rows = card(1426)
ok(rows == "Kundschafter,Revierkenner" and b.height == 116, "wieder zwei Zeilen, die dritte ist versteckt")

-- ---- Gebietsauswahl ----
ok(zdd.shown ~= false and zdd.label.text == "Alle Gebiete 3/36", "„Alle Gebiete“ mit der Zahl wie links: " .. tostring(zdd.label.text))
ok(has("3 / 36"), "links dieselbe Zahl")
ok(option(1426).label.text == "Zone 1426 1/2", "Gebiet mit Stand: " .. tostring(option(1426).label.text))
ok(option(1436).label.text:find("ReadyCheck%-Ready.*Zone 1436 2/2$"), "alles geschafft: Haken: " .. tostring(option(1436).label.text))
ok(not option(1453), "Gebiete ohne Jagderfolge stehen nicht zur Wahl")
pick(1436)
ok(cardCount() == 1 and card(1436), "festes Gebiet: nur seine Karte")
ok(has("Herr der Reviere") and has("Fürst der Reviere"), "was zu keinem Gebiet gehört, bleibt stehen")
ok(not has("Weitere Gebiete folgen"), "ohne den Satz zu weiteren Gebieten")
ok(has("3 von 36 Jagderfolgen geschafft") and has("3 / 36"), "Summe und Zähler ungefiltert")
only(true, false)
ok(cardCount() == 0 and has("Fürst der Reviere") and not has("Zu dieser Auswahl gibt es nichts."), "mit „offen“ bleiben die beiden Reviere")
NS.char.featsDone["zones.lord"], NS.char.featsDone["zones.prince"] = "100;5", "100;10"
feats:Render()
ok(cardCount() == 0 and not has("Fürst der Reviere") and has("Zu dieser Auswahl gibt es nichts."), "auch die geschafft: Hinweis")
NS.char.featsDone["zones.lord"], NS.char.featsDone["zones.prince"] = nil, nil
only(true, true)
feats:Select("prey")
ok(zdd.shown == false and has("Starke Beute"), "andere Gruppe: Auswahl weg, das Gebiet wirkt dort nicht")
feats:Select("zones")
ok(cardCount() == 1 and card(1436), "zurück: das Gebiet ist noch gewählt")
pick("current")
ok(zdd.label.text == "Aktuelles Gebiet: Zone 1426 1/2" and cardCount() == 1 and card(1426), "aktuelles Gebiet: " .. tostring(zdd.label.text))
here = 1453
FireEvent("ZONE_CHANGED_NEW_AREA")
ok(zdd.label.text == "Aktuelles Gebiet: Zone 1453" and cardCount() == 0 and has("Fürst der Reviere")
  and has("In diesem Gebiet gibt es noch keine Jagderfolge."), "Gebietswechsel in ein Gebiet ohne Jagderfolge, die Reviere bleiben: " .. tostring(zdd.label.text))
here = nil
FireEvent("ZONE_CHANGED_NEW_AREA")
ok(zdd.label.text == "Aktuelles Gebiet: Zone 1453", "ohne Karte bleibt das letzte Gebiet")
here = 1436
FireEvent("ZONE_CHANGED_NEW_AREA")
ok(card(1436) and cardCount() == 1, "und wieder in eins mit Jagderfolgen")
pick("all")
here = 1426
FireEvent("ZONE_CHANGED_NEW_AREA")
ok(cardCount() == 17, "„Alle Gebiete“ folgt dem Spieler nicht")

-- ---- „Filter merken“ ----
only(true, false)
ok(NS.char.filters.feats.done == false and NS.char.filters.feats.open == nil, "gemerkt wird nur Abgewähltes")
local again = build(CreateFrame("Frame"))
ok(again.show.open and not again.show.done and again.filterDD.label.text == "Anzeigen: 1 von 2", "nächste Sitzung: wieder da")
NS.char.filters = { show = {} }   -- so setzt „Fähigkeiten“ beim Aufbau zurück, wenn „Filter merken“ aus ist
again = build(CreateFrame("Frame"))
ok(again.show.open and again.show.done and again.filterDD.label.text == "Anzeigen: alle", "„Filter merken“ aus: alles angehakt")
