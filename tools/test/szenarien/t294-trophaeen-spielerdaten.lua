-- #294: Die Trophäenwand nimmt auch Tiere außerhalb der Stammdaten, aus denselben Quellen und mit denselben Schwellen wie
-- der Reiter „Gebiet“: eigene Sichtung sofort, fremde ab 3 Meldern (mit „Unsichere Angaben zeigen“ ab 2), eigene
-- Fundort-Zelle, Fährte, eigene Zähmung; nur mit Familie, nicht gesperrt. Ohne Skin-Nummer stehen sie unter „Trophäe
-- unbekannt“, und zwar mit Namen wie unter jeder Kachel. Neue Sichtungen kommen beim nächsten Öffnen dazu.
-- lädt: UI/Widgets.lua UI/MapCanvas.lua UI/Trophies.lua
local FRAMES = {}
local plainCreateFrame = CreateFrame
function CreateFrame(...)
  local f = plainCreateFrame(...)
  FRAMES[#FRAMES + 1] = f
  return f
end

local OWN, FOREIGN, NOFAM, CELL, TRACK, TAMED, BLOCKED, LATE = 990001, 990002, 990003, 990004, 990005, 990006, 990007, 990008
local t = 1792000000
local function sight(npc, level, fam, name, rep)
  t = t + 1
  return ("%d;%d;0;%d;deDE;%s;%d;%s"):format(npc, level, fam, name, t, rep)
end
Login({
  sights = {
    sight(OWN, 12, 7, "Eigener Geier", ""),
    sight(FOREIGN, 20, 7, "Fremder Kondor", "a0000001"),
    sight(FOREIGN, 20, 7, "Fremder Kondor", "a0000002"),
    sight(BLOCKED, 15, 7, "Wachgeier", ""),
  },
  seenIn = { [NOFAM] = "1413", [TRACK] = "1440" },
  trackNames = { [TRACK] = "7;Ferner Bussard" },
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
