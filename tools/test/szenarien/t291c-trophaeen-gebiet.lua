-- #291, Change Request vom 19.12.2026: Gebietsauswahl im Reiter „Trophäen“ wie im Reiter „Gebiet“. Geprüft: die Tiere
-- einer Zone (komplette Daten, in jedem Modus), Familien ohne Tier dort fallen weg, Zähler und Kacheln nur der Zone,
-- Kacheln ohne Tier fallen weg; die Ansicht folgt der aktuellen Zone, „Alle Gebiete“ zeigt alles, eine Zone ohne Tiere
-- zeigt den Satz aus dem Reiter „Gebiet“, die gemerkte Familie bleibt gemerkt.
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
for k in pairs(D.coords) do D.coords[k] = nil end
D.sameSkin = nil
local function beast(id, fam, name, min, disp, zones)
  D.beasts[id] = { fam = fam, de = name, min = min, cls = 0, disp = disp, zones = zones }
  local c = {}
  for _, z in ipairs(zones) do c[z] = "500500" end
  D.coords[id] = c
end
beast(1, 7, "Bussard", 20, 388, { 1413 })
beast(2, 7, "Geier", 30, 388, { 1413, 1440 })
beast(3, 7, "Kondor", 40, 490, { 1440 })
beast(4, 4, "Bär", 10, 820, { 1440 })
NS.ResetTrophies()
NS.char.modeChosen, NS.char.discover = true, false

local set = NS.TrophyZoneSet(1413)
ok(set[1] and set[2] and not set[3] and not set[4], "Brachland: Bussard und Geier")
ok(NS.TrophyZoneSet(nil) == nil, "alle Gebiete: keine Menge")
local fams = NS.TrophyFamilies(set)
ok(#fams == 1 and fams[1] == 7, "nur die Familie mit Tieren dort")
ok(#NS.TrophyFamilies() == 2, "alle Gebiete: beide Familien")
local v = NS.TrophyView(7, set)
ok(v.total == 2 and v.skins == 1 and #v.tiles == 1 and #v.tiles[1].beasts == 2, "eine Kachel, zwei Tiere; der Kondor fällt weg")
ok(NS.TrophyCount(7, set) == "1", "Zähler der Zone (Komplettmodus): Trophäen")
NS.char.discover = true
NS.Studied = function(npc) return npc == 2 end
ok(NS.TrophyCount(7, set) == "1 / 1", "Zähler der Zone (Entdeckermodus): aufgedeckte von allen Trophäen")
v = NS.TrophyView(7, NS.TrophyZoneSet(1440))
ok(v.total == 2 and v.skins == 2 and v.skinsOpen == 1, "Eschental: Geier offen, Kondor verborgen")

-- Ansicht: folgt der aktuellen Zone
local here = 1413
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function() return here end
NS.ZoneName = function(z) return "Zone " .. z end
local view = NS.BuildTrophies(CreateFrame())
view:Render()
local function count() return view.count.shown ~= false and view.count.text or "" end
ok(count() == "Zone 1413: 1 von 2 Tieren studiert · 1 von 1 Trophäen", "Kopf mit Gebiet und Zählern der Zone: " .. count())
ok(view.dd.label.text:find("^Aktuelles Gebiet: |T.-ReadyCheck%-Ready:14:14|t Zone 1413 1/1$") ~= nil,
  "Auswahl zeigt „Aktuelles Gebiet: …“ mit Stand, alles offen mit Haken: " .. tostring(view.dd.label.text))
ok(view.title.text == NS.FamilyName(7), "Titel der Familie in der Kopfzeile: " .. tostring(view.title.text))

here = 1440
view:Render()
ok(count():find("Zone 1440: 1 von 2 Tieren studiert", 1, true) ~= nil, "Zonenwechsel: folgt dem Spieler")

-- „Alle Gebiete“ über die Auswahl
NS.db.ui.trophyFam = 4
view:Render()
ok(view.title.text == NS.FamilyName(4), "gemerkte Familie gewählt, wenn das Gebiet sie hat")
-- „Alle Gebiete“ in der Liste anklicken: kein Gebiet im Kopf, alle Tiere der Familie
for _, f in ipairs(FRAMES) do
  if f.option and f.option.value == "all" then f.scripts.OnClick(f) end
end
ok(count() == "0 von 1 Tieren studiert · 0 von 1 Trophäen", "Alle Gebiete: Bär ohne Gebiet im Kopf: " .. count())
here = 1453
view:Render()
ok(count():find("Zone", 1, true) == nil, "Alle Gebiete folgt dem Spieler nicht")
for _, f in ipairs(FRAMES) do
  if f.option and f.option.value == "current" then f.scripts.OnClick(f) end
end
here = 1413
view:Render()
ok(view.title.text == NS.FamilyName(7) and NS.db.ui.trophyFam == 4, "Gebiet ohne Bären: erste Familie gezeigt, gemerkt bleibt der Bär")

-- Zone ohne Tiere: der Satz aus dem Reiter „Gebiet“
here = 1453
view:Render()
ok(view.none.shown ~= false and view.none.text == "Noch kein Tier in diesem Gebiet bekannt.", "Hauptstadt: kein Tier bekannt")
ok(view.count.shown == false, "rechts kein Zähler")

-- Familienzeilen wie im Reiter „Gebiet“: zweite Zeile mit Trophäen und Tieren des Gebiets, Zähler rechts nur im
-- Entdeckermodus (Change Request vom 19.12.2026)
here = 1440
view:Render()
local function row(fam)
  for _, f in ipairs(FRAMES) do
    if f.fam == fam and f.sub and f.shown ~= false then return f end
  end
end
local r7, r4 = row(7), row(4)
ok(r7 and r7.sub.text == "2 verschiedene Trophäen aus 2 bekannten Tieren", "Mehrzahl: " .. tostring(r7 and r7.sub.text))
ok(r4 and r4.sub.text == "1 Trophäe aus 1 bekannten Tier", "Einzahl: " .. tostring(r4 and r4.sub.text))
ok(r7.count.text == "1 / 2" and r4.count.text == "0 / 1", "Entdeckermodus: studierte rechts")
NS.char.discover = false
view:Render()
ok(row(7).count.text == "" and row(7).sub.text == "2 verschiedene Trophäen aus 2 bekannten Tieren", "Komplettmodus: nur die zweite Zeile")
local st = NS.TrophyStats(7, nil)
ok(st.total == 3 and st.skins == 2 and st.studied == 1 and st.skinsOpen == 1, "TrophyStats ohne Gebiet")

-- Klick auf eine Familie schließt eine offene Tierseite, die Wand der Familie erscheint (Change Request, 19.12.2026)
local function beastRow()
  for _, f in ipairs(FRAMES) do
    if f.open and f.npc and f.shown ~= false and f.scripts.OnClick then return f end
  end
end
GameTooltip = GameTooltip or CreateFrame()
local br = beastRow()
ok(br ~= nil, "eine offene Tierzeile")
br.scripts.OnClick(br)
ok(view.page:IsShown() and view.title.shown == false, "Klick aufs Tier: Tierseite offen")
local r = row(4)
r.scripts.OnClick(r)
ok(not view.page:IsShown() and view.title.shown ~= false and NS.db.ui.trophyFam == 4, "Klick auf eine Familie: Tierseite zu, Wand der Familie")

-- Stand je Gebiet in der Auswahl (Change Request, 19.12.2026): Trophäen aller Familien zusammen, offene von allen
local per, all = NS.TrophyZoneTallies()
ok(per[1413] and per[1413].total == 1 and per[1440] and per[1440].total == 3 and all.total == 3,
  "Brachland 1 Trophäe (388), Ashenvale 3 (388, 490, 820), zusammen 3")
ok(per[1440].open <= per[1440].total and all.open <= all.total, "offen nie mehr als alle")
NS.char.discover = true
view:Render()
ok(view.dd.label.text:find("%d+/%d+") ~= nil, "Entdeckermodus: Stand an der Auswahl: " .. tostring(view.dd.label.text))
NS.char.discover = false
view:Render()
ok(view.dd.label.text:find("%d+/%d+") == nil, "Komplettmodus: kein Stand: " .. tostring(view.dd.label.text))
