-- #185: Gleiches Aussehen. Mehrere Skin-Nummern zeigen oft dasselbe Modell. Die Stammdaten geben eine Gruppierung vor
-- (Standard, unveränderlich); eine eigene Gruppierung (/fhp skins edit) ersetzt ihn ganz, /fhp skins standard stellt
-- ihn wieder her, /fhp skins edit reset löst alle Gruppen auf. Geprüft: ns.SkinMain (Standard, eigene Gruppierung ohne Mischung, Ketten, Schleife), eine Kachel je
-- Aussehen, Zählung, Sicherheitsabfrage beim ersten edit (Kopie des Standards), Zusammenlegen per Klick, Abwählen,
-- Trennen, reset und standard mit Warnung, ein Probelauf der Ansicht und die Familienliste nach jedem Klick.
-- lädt: UI/Widgets.lua UI/MapCanvas.lua UI/Trophies.lua
local FRAMES = {}
local plainCreateFrame = CreateFrame
function CreateFrame(...)
  local f = plainCreateFrame(...)
  FRAMES[#FRAMES + 1] = f
  return f
end
Login()
NS.CONTENT_W, NS.CONTENT_H = 876, 576
local D = NS.Data
for k in pairs(D.beasts) do D.beasts[k] = nil end
local function beast(id, name, min, disp) D.beasts[id] = { fam = 7, de = name, min = min, cls = 0, disp = disp } end
beast(1, "Mesabussard", 34, 388)
beast(2, "Fleischreißer", 16, 1105)
beast(3, "Riesenbussard", 39, 1106)
beast(4, "Bergbussard", 15, 410)
beast(5, "Doppelter", 20, { 1105, 1106 })
D.sameSkin = { [1106] = 1105 }
NS.ResetTrophies()
NS.char.modeChosen, NS.char.discover = true, false

-- ns.SkinMain: Standard oder eigene Gruppierung, nie gemischt
ok(NS.SkinMain(388) == 388, "ohne Angabe: die Nummer selbst")
ok(NS.SkinMain(1106) == 1105, "Standard: 1106 wie 1105")
NS.db.skinSame = { [1105] = 388 }
ok(NS.SkinMain(1105) == 388 and NS.SkinMain(1106) == 1106, "eigene Gruppierung ersetzt den Standard ganz")
NS.db.skinSame = { [1106] = 1105, [1105] = 388 }
ok(NS.SkinMain(1106) == 388, "Kette: 1106 → 1105 → 388")
NS.db.skinSame = {}
ok(NS.SkinMain(1106) == 1106, "leere eigene Gruppierung: jede Nummer einzeln")
NS.db.skinSame = { [388] = 410, [410] = 388 }
local s = NS.SkinMain(388)
ok(s == 388 or s == 410, "Schleife endet")
NS.db.skinSame = nil

-- eine Kachel je Aussehen
local function tiles()
  local out = {}
  for i, t in ipairs(NS.TrophyView(7).tiles) do
    local b = {}
    for j, e in ipairs(t.beasts) do b[j] = e.npc .. ":" .. e.disp end
    out[i] = t.disp .. "[" .. table.concat(t.members, "+") .. "] " .. table.concat(b, ",")
  end
  return table.concat(out, " | ")
end
ok(tiles() == "388[388] 1:388 | 410[410] 4:410 | 1105[1105+1106] 2:1105,5:1105,3:1106",
  "1105 und 1106 eine Kachel, Tier mit beiden Nummern einmal: " .. tiles())
ok(NS.TrophyView(7).skins == 3, "3 Trophäen statt 4 Nummern")

local function tile(d)
  for _, t in ipairs(NS.TrophyView(7).tiles) do if t.disp == d then return t end end
end
local DLG = "FOREVERHUNTERPETS_SKIN_GROUPS"
local function popups() local n = 0 for _, p in ipairs(POPUPS) do if p == DLG then n = n + 1 end end return n end

-- aus: ein Klick tut nichts
NS.SkinMergeClick(tile(388))
ok(NS.db.skinSame == nil, "aus: ein Klick tut nichts")

-- erstes /fhp skins edit: Sicherheitsabfrage, erst „Ja“ verlässt den Standard
local redraws = 0
NS.TrophiesChanged = function() redraws = redraws + 1 end
NS.SkinSurvey("skins edit")
ok(popups() == 1 and not NS.skinMerge.on and NS.db.skinSame == nil, "erst die Sicherheitsabfrage, noch nichts geändert")
ok(StaticPopupDialogs[DLG].text:find("/fhp skins standard", 1, true) ~= nil, "die Abfrage nennt den Weg zurück")
StaticPopupDialogs[DLG].OnAccept()
ok(NS.skinMerge.on and redraws == 1, "nach „Ja“: Zusammenlegen an, neu gezeichnet")
ok(NS.db.skinSame and NS.db.skinSame[1106] == 1105, "eigene Gruppierung beginnt als Kopie des Standards")
NS.SkinSurvey("skins edit")
ok(not NS.skinMerge.on, "edit schaltet aus")
NS.SkinSurvey("skins edit")
ok(popups() == 1 and NS.skinMerge.on, "mit eigener Gruppierung keine Abfrage mehr")

-- Zusammenlegen per Klick
NS.SkinMergeClick(tile(388))
ok(NS.skinMerge.first == 388, "erster Klick wählt die Trophäe, die bleibt")
NS.SkinMergeClick(tile(388))
ok(NS.skinMerge.first == nil, "zweiter Klick auf dieselbe hebt die Wahl auf")
NS.SkinMergeClick(tile(388))
NS.SkinMergeClick(tile(1105))
ok(NS.db.skinSame[1105] == 388 and NS.db.skinSame[1106] == 388, "alle Nummern der zweiten Kachel zeigen auf 388")
ok(D.sameSkin[1106] == 1105 and D.sameSkin[1105] == nil, "der Standard bleibt unverändert")
ok(NS.skinMerge.first == 388, "die Wahl bleibt für weitere")
ok(tiles() == "388[388+1105+1106] 2:1105,5:1105,1:388,3:1106 | 410[410] 4:410", "zusammengelegt: " .. tiles())
ok(NS.TrophyView(7).skins == 2, "2 Trophäen")

-- Trennen: die Nummern stehen einzeln, auch die aus der Kopie des Standards
NS.SkinMergeClick(tile(388), true)
ok(NS.db.skinSame[1105] == nil and NS.db.skinSame[1106] == nil, "getrennt: keine Angabe mehr")
ok(NS.skinMerge.first == nil, "die getrennte Kachel ist nicht mehr gewählt")
ok(NS.TrophyView(7).skins == 4, "4 Trophäen, auch 1106 einzeln")

-- /fhp skins edit reset: Warnung, dann alle Gruppen aufgelöst, Zusammenlegen an
NS.SkinMergeClick(tile(388))
NS.SkinMergeClick(tile(410))
local n = popups()
NS.SkinSurvey("skins edit reset")
ok(popups() == n + 1 and NS.db.skinSame[410] == 388, "reset: erst die Warnung, noch nichts aufgelöst")
ok(StaticPopupDialogs[DLG].text:find("auflösen", 1, true) ~= nil, "die Warnung nennt das Auflösen")
StaticPopupDialogs[DLG].OnAccept()
ok(NS.db.skinSame and next(NS.db.skinSame) == nil and NS.skinMerge.on, "reset: leer, jede Nummer einzeln, Zusammenlegen an")
ok(NS.TrophyView(7).skins == 4, "nach reset 4 Trophäen, auch gegen den Standard")

-- /fhp skins standard: Warnung, dann eigene Gruppierung weg, Standard gilt wieder
n = popups()
NS.SkinSurvey("skins standard")
ok(popups() == n + 1 and NS.db.skinSame ~= nil, "standard: erst die Warnung, noch nichts gelöscht")
ok(StaticPopupDialogs[DLG].text:find("zum Standard", 1, true) ~= nil, "die Warnung nennt den Wechsel zum Standard")
StaticPopupDialogs[DLG].OnAccept()
ok(NS.db.skinSame == nil and not NS.skinMerge.on, "standard: eigene Gruppierung gelöscht, Zusammenlegen aus")
n = popups()
NS.SkinSurvey("skins standard")
ok(popups() == n, "schon im Standard: keine Warnung")
ok(NS.TrophyView(7).skins == 3, "wieder 3 Trophäen nach dem Standard")

-- „Nein“ in der Abfrage: nichts passiert
n = popups()
NS.SkinSurvey("skins edit")
ok(popups() == n + 1 and NS.db.skinSame == nil and not NS.skinMerge.on, "ohne „Ja“ bleibt der Standard")

-- Ansicht: mit Zusammenlegen die Nummern im Titel und eine Klickfläche, ohne nicht
StaticPopupDialogs[DLG].OnAccept()
NS.ResetTrophies()
local view = NS.BuildTrophies(CreateFrame())
view:Render()
NS.SkinMergeClick(tile(1105))
view:Render()
local found, picks = false, 0
for _, f in ipairs(FRAMES) do
  if f.pick and f.pick.shown ~= false and f.pick.tile then picks = picks + 1 end
  if f.title and f.title.text and f.title.text:find("bleibt") and f.title.text:find("1105 %+ 1106") then found = true end
end
ok(picks == 3, "drei Klickflächen: " .. picks)
ok(found, "gewählte Kachel: „► bleibt“ und ihre Nummern")
NS.SkinSurvey("skins edit")
ok(not NS.skinMerge.on and NS.skinMerge.first == nil, "zweites /fhp skins edit schaltet aus")

-- Familienliste links folgt jedem Klick (Maintainer, 19.12.2026): der sichtbare Reiter zeichnet nach dem
-- Zusammenlegen und Trennen sofort neu, ohne /reload
NS.SkinSurvey("skins standard")
StaticPopupDialogs[DLG].OnAccept()
local pane = CreateFrame()
pane.IsVisible = function() return true end
local live = NS.BuildTrophies(pane)
live:Render()
local function lastSub()
  local text
  for _, f in ipairs(FRAMES) do if f.fam == 7 and f.sub and f.shown ~= false then text = f.sub.text end end
  return text
end
ok(lastSub() == "3 verschiedene Trophäen aus 5 bekannten Tieren", "vorher: " .. tostring(lastSub()))
NS.SkinSurvey("skins edit")
StaticPopupDialogs[DLG].OnAccept()
NS.SkinMergeClick(tile(388))
NS.SkinMergeClick(tile(410))
ok(lastSub() == "2 verschiedene Trophäen aus 5 bekannten Tieren", "nach dem Zusammenlegen sofort: " .. tostring(lastSub()))
NS.SkinMergeClick(tile(1105), true)
ok(lastSub() == "3 verschiedene Trophäen aus 5 bekannten Tieren", "nach dem Trennen sofort: " .. tostring(lastSub()))
NS.SkinSurvey("skins standard")
StaticPopupDialogs[DLG].OnAccept()
ok(lastSub() == "3 verschiedene Trophäen aus 5 bekannten Tieren", "nach standard sofort: " .. tostring(lastSub()))
