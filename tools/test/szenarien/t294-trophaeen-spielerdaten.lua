-- #294: Die Trophäenwand nimmt auch Tiere außerhalb der Stammdaten, aus denselben Quellen und mit denselben Schwellen wie
-- der Reiter „Gebiet“: eigene Sichtung sofort, fremde ab 3 Meldern (mit „Unsichere Angaben zeigen“ ab 2), eigene
-- Fundort-Zelle, Fährte, eigene Zähmung; nur mit Familie, nicht gesperrt. Ohne Skin-Nummer stehen sie unter „Trophäe
-- unbekannt“, und zwar mit Namen wie unter jeder Kachel. Neue Sichtungen kommen beim nächsten Öffnen dazu.
-- Schritt 2: Solange der Reiter offen ist, liest das Addon die Skin-Nummern dieser Tiere selbst, mit einem einzigen
-- Rahmen, jedes Tier zweimal gesetzt, nur der zweite Wert zählt, nicht 0 und nicht die Nummer des vorigen Tiers.
-- Seit #305 braucht eine Sichtung oder Fährte dazu einen Nachweis (Zähmung oder Fundort-Zelle), seit #323 zählt fremder
-- Nachweis erst ab derselben Schwelle wie im Reiter „Gebiet“: 3 Melder über zwei Absender, je Karte bzw. Zähmungen für sich.
-- lädt: UI/Widgets.lua UI/MapCanvas.lua UI/Trophies.lua
local FRAMES = {}
local plainCreateFrame = CreateFrame
local READERS = {}   -- Modellrahmen, in denen SetCreature aufgerufen wurde, und die Aufrufe
function CreateFrame(kind, ...)
  local f = plainCreateFrame(kind, ...)
  FRAMES[#FRAMES + 1] = f
  if kind == "PlayerModel" then
    local set = f.SetCreature
    f.SetCreature = function(self, id)
      READERS[self] = READERS[self] or {}
      table.insert(READERS[self], id)
      return set(self, id)
    end
  end
  return f
end

local OWN, FOREIGN, NOFAM, CELL, TRACK, TAMED, BLOCKED, LATE = 990001, 990002, 990003, 990004, 990005, 990006, 990007, 990008
local ONLYSEEN, ONLYTRACK, RAWCELL = 990011, 990012, 990013   -- ohne Nachweis; eine unbestätigte fremde Zelle
local RAWTAME, SCATTER, LORE, BARE = 990014, 990015, 990016, 990017   -- eine fremde Zähmung; je Karte ein Melder; Wildtierkunde; nur Stammdaten
local t = 1792000000
local function sight(npc, level, fam, name, rep)
  t = t + 1
  return ("%d;%d;0;%d;deDE;%s;%d;%s"):format(npc, level, fam, name, t, rep)
end
local function tame(npc, rep) return ("%d;12;;2.0;%d;d000000%d"):format(npc, t, rep) end
Login({
  sights = {
    sight(OWN, 12, 7, "Eigener Geier", ""),
    sight(FOREIGN, 20, 7, "Fremder Kondor", "a0000001"),
    sight(FOREIGN, 20, 7, "Fremder Kondor", "a0000002"),
    sight(BLOCKED, 15, 7, "Wachgeier", ""),
    sight(ONLYSEEN, 10, 8, "Stallkrebs", ""),
    sight(RAWCELL, 10, 8, "Uferkrebs", ""),
    sight(RAWTAME, 10, 8, "Zahmkrebs", ""),
    sight(SCATTER, 10, 8, "Streukrebs", ""),
    sight(LORE, 10, 8, "Kundekrebs", ""),
  },
  -- Nachweis: fremde Zähmungen von drei Meldern
  obs = (function()
    local l = { tame(RAWTAME, 1) }
    for _, npc in ipairs({ OWN, FOREIGN, TRACK, LATE }) do
      for rep = 1, 3 do l[#l + 1] = tame(npc, rep) end
    end
    return l
  end)(),
  locIn = {
    [RAWCELL] = { [1413] = { e0000001 = "QQ" } },
    [SCATTER] = { [1411] = { e0000001 = "QQ" }, [1412] = { e0000002 = "QQ" }, [1413] = { e0000003 = "QQ" } },
  },
  seenIn = { [NOFAM] = "1413", [TRACK] = "1440", [ONLYTRACK] = "1440" },
  trackNames = { [TRACK] = "7;Ferner Bussard", [ONLYTRACK] = "7;Käfigbussard" },
  loc = { [CELL] = { [1413] = "PP" } },
  tameFams = { [TAMED] = 4 },
  owned = { [BLOCKED] = { name = "Wachgeier", maps = { [1413] = 1792000000 } } },
})
NS.ViaDistinct = function() return true end   -- Absender spielen hier keine Rolle
NS.CONTENT_W, NS.CONTENT_H = 876, 576
local D = NS.Data
for k in pairs(D.beasts) do D.beasts[k] = nil end
for k in pairs(D.coords) do D.coords[k] = nil end
D.sameSkin = nil
D.beasts[1] = { fam = 7, de = "Bussard", min = 10, cls = 0, disp = 388, zones = { 1413 } }
D.coords[1] = { [1413] = "500500" }
NS.char.modeChosen, NS.char.discover = true, false
NS.db.ui.showUncertain = false
NS.SightingsChanged()
NS.ResetTrophies()

local all = NS.TrophyIndex().all
ok(all[1], "Tier der Stammdaten bleibt")
ok(all[OWN], "eigene Sichtung: auf der Wand")
ok(not all[FOREIGN], "fremde Sichtung mit 2 Meldern: fehlt")
ok(not all[NOFAM], "Fährte ohne Familie: fehlt")
ok(not all[CELL], "eigene Zelle ohne Familie: fehlt")
ok(all[TRACK], "Fährte mit Familie (Name von weitem): auf der Wand")
ok(all[TAMED], "eigene Zähmung: auf der Wand")
ok(not all[BLOCKED], "gesperrtes Tier: fehlt, auch mit eigener Sichtung")

ok(not all[ONLYSEEN], "nur gesichtet, ohne Zähmung und Fundort: fehlt")
ok(not all[ONLYTRACK], "nur Fährte, ohne Zähmung und Fundort: fehlt")

-- Schwelle für fremden Nachweis (#323), wie im Reiter „Gebiet“
local function wall(npc, uncertain)
  NS.db.ui.showUncertain = uncertain or false
  NS.ResetTrophies()
  local on = NS.TrophyIndex().all[npc] == true
  NS.db.ui.showUncertain = false
  return on
end
ok(not wall(RAWCELL) and not wall(RAWCELL, true), "eine fremde Zelle: fehlt, auch mit „Unsichere Angaben zeigen“")
ok(not wall(RAWTAME) and not wall(RAWTAME, true), "eine fremde Zähmung: fehlt, auch mit „Unsichere Angaben zeigen“")
ok(not wall(SCATTER) and not wall(SCATTER, true), "drei Melder auf drei Karten: fehlt, gezählt wird je Karte")
NS.db.locIn[RAWCELL][1413].e0000002 = "QR"
NS.AddObservation(tame(RAWTAME, 2))
ok(not wall(RAWCELL) and wall(RAWCELL, true), "zwei Melder der Karte: nur mit „Unsichere Angaben zeigen“")
ok(not wall(RAWTAME) and wall(RAWTAME, true), "zwei fremde Zähmungen: nur mit „Unsichere Angaben zeigen“")
ok((NS.BeastsIn(1413)[RAWCELL] ~= nil) == wall(RAWCELL), "„Gebiet“ und Wand sind sich einig")
NS.db.locIn[RAWCELL][1413].e0000003 = "RQ"
NS.AddObservation(tame(RAWTAME, 3))
ok(wall(RAWCELL) and NS.BeastsIn(1413)[RAWCELL], "drei Melder der Karte: auf der Wand und in „Gebiet“")
ok(wall(RAWTAME), "drei fremde Zähmungen: auf der Wand")
local distinct = NS.ViaDistinct
NS.ViaDistinct = function() return false end
ok(not wall(RAWCELL, true) and not wall(RAWTAME, true), "drei Melder über einen einzigen Absender: fehlt")
NS.ViaDistinct = distinct
ok(not wall(LORE), "nur gesehen: fehlt")
local finds = NS.Finds()
finds.lore = finds.lore or {}
finds.lore[LORE] = 1
ok(wall(LORE), "selbst mit Wildtierkunde studiert: sofort auf der Wand, auch ohne eigenen Fundort")
finds.lore[LORE] = nil
D.beasts[BARE] = { fam = 8, de = "Datenkrebs", min = 10, cls = 0 }
ok(wall(BARE), "Tier der Stammdaten: immer da, auch ohne jeden Nachweis im Spielstand")
D.beasts[BARE] = nil
for i = #NS.db.obs, 1, -1 do if NS.db.obs[i]:find("^" .. RAWTAME .. ";") then table.remove(NS.db.obs, i) end end
NS.ObservationsChanged()
NS.db.loc[ONLYSEEN] = { [1440] = "RR" }
NS.ResetTrophies()
ok(NS.TrophyIndex().all[ONLYSEEN], "mit dem ersten Fundort: von selbst auf der Wand")
NS.db.loc[ONLYSEEN], NS.db.locIn[RAWCELL], NS.db.locIn[SCATTER] = nil, nil, nil
NS.db.sights = (function(l) local o = {} for _, s in ipairs(l) do if not s:find("krebs", 1, true) then o[#o + 1] = s end end return o end)(NS.db.sights)
NS.SightingsChanged()
NS.ResetTrophies()

-- „Unsichere Angaben zeigen“: fremde ab 2 Meldern, unsicher
NS.db.ui.showUncertain = true
NS.ResetTrophies()
ok(NS.TrophyIndex().all[FOREIGN], "mit „Unsichere Angaben zeigen“: ab 2 Meldern da")
NS.db.ui.showUncertain = false
NS.AddSighting(sight(FOREIGN, 21, 7, "Fremder Kondor", "a0000003"))
NS.ResetTrophies()
ok(NS.TrophyIndex().all[FOREIGN], "fremde Sichtung mit 3 Meldern: da")

-- Familie aus einer Sichtung macht auch das Tier mit eigener Zelle zum Trophäentier
NS.AddSighting(sight(CELL, 18, 7, "Zellgeier", "c0000001"))
NS.AddSighting(sight(CELL, 18, 7, "Zellgeier", "c0000002"))
NS.AddSighting(sight(CELL, 18, 7, "Zellgeier", "c0000003"))
NS.ResetTrophies()
ok(NS.TrophyIndex().all[CELL], "eigene Zelle, Familie aus fremden Sichtungen: da")

-- Gebiet: Zelle zählt in ihrer Zone, die Fährte eines Tiers ohne Fundort dort, wo man sie hat
local set = NS.TrophyZoneSet(1413)
ok(set[CELL] and set[1] and not set[OWN], "Brachland: Tier der Daten und Tier mit Zelle, Sichtung ohne Ort nicht")
ok(NS.TrophyZoneSet(1440)[TRACK], "Eschental: Tier nur mit Fährte")
local fams = NS.TrophyFamilies(NS.TrophyZoneSet(1440))
ok(#fams == 1 and fams[1] == 7, "Eschental: nur die Familie des Fährten-Tiers")

-- „Trophäe unbekannt“ trägt die Tiere ohne Skin-Nummer
local v = NS.TrophyView(7, nil)
local last = v.tiles[#v.tiles]
ok(last and last.unknown and last.n == 4 and #last.beasts == 4, "unbekannt: 4 Tiere ohne Nummer, mit Liste ("
  .. tostring(last and last.n) .. ")")
local names = {}
for _, e in ipairs(last.beasts) do names[e.npc] = e.name end
ok(names[OWN] == "Eigener Geier" and names[TRACK] == "Ferner Bussard", "Namen aus Sichtung und Fährte")
ok(v.skins == 1 and v.total == 5, "eine Trophäe (Bussard), fünf Tiere")
ok(NS.TrophyView(7, NS.TrophyZoneSet(1413)).tiles[2].n == 1, "Brachland: unbekannt nur mit dem Tier der Zone")

-- Ansicht: Zeilen unter „Trophäe unbekannt“ mit Namen; Entdeckermodus verbirgt Ungelerntes
GameTooltip = GameTooltip or CreateFrame()
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function() return nil end
NS.ZoneName = function(z) return "Zone " .. z end
NS.db.ui.trophyFam = 7
local parent = CreateFrame()
local view = NS.BuildTrophies(parent)
view:Render()
for _, f in ipairs(FRAMES) do
  if f.option and f.option.value == "all" then f.scripts.OnClick(f) end
end
local function shownLine(npc)
  for _, f in ipairs(FRAMES) do
    if f.npc == npc and f.text and f.shown ~= false then return f end
  end
end
local l = shownLine(OWN)
ok(l and l.open and l.text.text == "Eigener Geier", "Komplettmodus: Tier ohne Nummer mit Namen: " .. tostring(l and l.text.text))
ok(l.level.text == "12", "mit Stufe aus der Sichtung: " .. tostring(l.level.text))
l.scripts.OnClick(l)
ok(view.page:IsShown(), "Klick öffnet die Tierseite, auch ohne Skin-Nummer")
-- kein Fundort (nur Sichtung): Weltkarte mit „Fundort unbekannt“ darauf, wie bei Instanzen (Maintainer, 20.12.2026)
local hintShown = false
for _, f in ipairs(FRAMES) do
  if f.text == "Fundort unbekannt" then hintShown = true end
end
ok(hintShown and view.page.info.text == "", "Tierseite ohne Fundort: Satz auf der Karte, nicht darunter")
view.page.onBack()

NS.char.discover = true
NS.Studied = function(npc) return npc == TAMED or npc == OWN end
view:Render()
l = shownLine(OWN)
ok(l and l.open and l.text.text:find("Eigener Geier", 1, true), "Entdeckermodus: studiertes Tier mit Namen")
ok(shownLine(TRACK) == nil, "Entdeckermodus: nicht studiertes Tier ohne Namen")
NS.char.discover = false

-- neue Sichtung kommt beim nächsten Öffnen dazu
NS.AddSighting(sight(LATE, 25, 7, "Später Geier", ""))
view:Render()
ok(shownLine(LATE) == nil, "noch nicht neu geordnet: fehlt")
parent.scripts.OnShow(parent)
ok(shownLine(LATE) ~= nil, "beim Öffnen des Reiters: neu auf der Wand")

-- ---- Schritt 2: Skin-Nummern zur Laufzeit lesen ----
local skins = NS.db.skins or {}
NS.db.skins = skins
parent.scripts.OnHide(parent)   -- Reiter zu: Lesen hält an
RunTimers(); RunTimers(); RunTimers()   -- angefangene Versuche verfallen
for k in pairs(READERS) do READERS[k] = nil end
local function readers()
  local n, f = 0, nil
  for x in pairs(READERS) do n, f = n + 1, x end
  return n, f
end
CREATURES[OWN] = 2001
parent.scripts.OnShow(parent)   -- Reiter offen: Lesen beginnt beim kleinsten Tier ohne Nummer
local n, reader = readers()
ok(n == 1 and READERS[reader][1] == OWN, "ein Rahmen, erstes Tier gesetzt")
RunTimers()   -- nach 5 s: zweiter Versuch
ok(#READERS[reader] == 2 and READERS[reader][2] == OWN, "dasselbe Tier ein zweites Mal gesetzt")
ok(skins[OWN] == nil, "nach dem ersten Versuch nichts gespeichert")
LoadModels()
RunTimers()   -- nach weiteren 5 s: lesen
ok(skins[OWN] == 2001, "zweiter Wert gespeichert: " .. tostring(skins[OWN]))
ok(#NS.BeastSkins(OWN) == 1, "Wand kennt die Nummer")
NS.ResetTrophies()
local tile
for _, t in ipairs(NS.TrophyView(7, nil).tiles) do if t.disp == 2001 then tile = t end end
ok(tile and tile.beasts[1].npc == OWN, "Tier steht auf eigener Kachel")

-- nächstes Tier (FOREIGN) kennt der Client erst nach dem ersten Versuch: Der erste Wert ist der des vorigen Tiers
RunTimers()   -- nächstes Tier
ok(READERS[reader][3] == FOREIGN, "nächstes Tier im selben Rahmen: " .. tostring(READERS[reader][3]))
CREATURES[FOREIGN] = 2002   -- jetzt im Cache
RunTimers()   -- zweiter Versuch
LoadModels()
RunTimers()
ok(skins[FOREIGN] == 2002, "unbekanntes Tier: zweiter Wert zählt, nicht der stehen gebliebene: " .. tostring(skins[FOREIGN]))
ok(readers() == 1, "weiter nur ein Rahmen")

-- Tier, das gar nicht lädt (CELL): der Rahmen zeigt weiter 2002, das zählt nicht
RunTimers()
ok(READERS[reader][5] == CELL, "drittes Tier: " .. tostring(READERS[reader][5]))
RunTimers(); LoadModels(); RunTimers()
ok(skins[CELL] == nil, "stehen gebliebene Nummer des vorigen Tiers wird nicht gespeichert")

-- Kampf: Lesen ruht
local combat = true
InCombatLockdown = function() return combat end
local before = #READERS[reader]
RunTimers(); RunTimers()
ok(#READERS[reader] == before, "im Kampf kein neuer Versuch")
combat = false
RunTimers()
ok(#READERS[reader] == before + 1, "nach dem Kampf geht es weiter")

-- Reiter zu: hält an, kein weiterer Versuch
parent.scripts.OnHide(parent)
local stopped = #READERS[reader]
for _ = 1, 5 do RunTimers() end
ok(#READERS[reader] == stopped, "Reiter zu: kein weiterer Versuch")
ok(reader.shown == false, "Rahmen versteckt")

-- wieder offen: CELL kommt nach den anderen noch einmal dran, mit anderem Modell im Rahmen
CREATURES[TRACK], CREATURES[TAMED], CREATURES[LATE], CREATURES[CELL] = 2005, 2006, 2008, 2004
parent.scripts.OnShow(parent)
for _ = 1, 30 do RunTimers(); LoadModels() end
ok(skins[TRACK] == 2005 and skins[TAMED] == 2006 and skins[LATE] == 2008, "übrige Tiere gelesen")
ok(skins[CELL] == 2004, "zweiter Durchgang für das Tier mit stehen gebliebener Nummer: " .. tostring(skins[CELL]))
ok(readers() == 1, "für alle Tiere ein einziger Rahmen")
ok(reader.shown == false, "fertig: Rahmen versteckt")
