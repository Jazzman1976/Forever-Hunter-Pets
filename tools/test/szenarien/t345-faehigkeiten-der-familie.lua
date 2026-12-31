-- #345: Kopf der Trophäenwand mit „Fähigkeiten“ (auch andere Familien lernen sie) und „Besondere Fähigkeit“ (nur diese
-- Familie). Geprüft: Zuordnung ohne Tierausbilder und Angriffstempo, alphabetisch mit Icon und ohne Rang; eine zweite
-- Familie macht eine besondere Fähigkeit erst dann zur gemeinsamen, wenn sie belegt ist; Unsicheres nur mit Schalter und
-- „?“; beide Modi gleich; ohne Familie leer; die Kacheln beginnen unter dem Kopf, auch im Editiermodus.
-- lädt: UI/Widgets.lua UI/MapCanvas.lua UI/Trophies.lua
local FRAMES = {}
local plainCreateFrame = CreateFrame
function CreateFrame(...)
  local f = plainCreateFrame(...)
  FRAMES[#FRAMES + 1] = f
  f.SetPoint = function(self, ...) self.point = { ... } end   -- letzte Lage, für den Beginn der Kacheln
  return f
end
GameTooltip = GameTooltip or CreateFrame()
Login({ ui = { share = true } })
NS.CONTENT_W, NS.CONTENT_H = 876, 576
local de = NS.Locales.deDE
local D = NS.Data

-- Testdaten, unabhängig vom Stand der Stammdaten (#264): wenige echte Fähigkeiten, deren Familien hier feststehen.
-- NEU ist eine erfundene Familie, die in den Stammdaten sicher keine Fähigkeit hat.
local SPIDER, BEAR, NEU = 3, 4, 901
local FAMS = {
  ["Spurt"] = { SPIDER, BEAR }, ["Beißen"] = { SPIDER, BEAR }, ["Ducken"] = { SPIDER, BEAR }, ["Klaue"] = { BEAR, 2 },
  ["Gespinst"] = { SPIDER }, ["Prankenhieb"] = { BEAR },
}
local by, keep, trainer, trait = {}, {}, 0, 0
for _, a in ipairs(D.abilities) do
  if FAMS[a.de] then
    a.families = FAMS[a.de]
    by[a.de] = a
    keep[#keep + 1] = a
  elseif a.kind == "general" then trainer = trainer + 1; keep[#keep + 1] = a
  elseif a.kind == "trait" then trait = trait + 1; keep[#keep + 1] = a end
end
for i = #D.abilities, 1, -1 do D.abilities[i] = nil end
for i, a in ipairs(keep) do D.abilities[i] = a end
ok(by["Gespinst"] and by["Prankenhieb"] and trainer > 0 and trait > 0, "Fähigkeiten stehen in den Daten")

D.families[NEU] = { de = "Testspinne", en = "Test Spider" }
for k in pairs(D.beasts) do D.beasts[k] = nil end
local function beast(id, fam, disp) D.beasts[id] = { fam = fam, de = "Tier " .. id, min = 10, cls = 0, disp = disp } end
beast(1, SPIDER, 382)
beast(2, BEAR, 820)
beast(3, NEU, 990)
NS.char.modeChosen, NS.char.discover = true, false
NS.ResetTrophies()

local view = NS.BuildTrophies(CreateFrame())
-- Text ohne Icons und wie viele Icons darin stehen
local function plain(f)
  local s, n = (f.text or ""):gsub("|T.-|t ", "")
  return s, n
end
local function head(fam)
  NS.db.ui.trophyFam = fam
  view:Render()
  return plain(view.shared), plain(view.special)
end
local A, S, NONE = de["Abilities"] .. ": ", de["Special ability"] .. ": ", de["unknown"]
ok(S == "Besondere Fähigkeit: ", "deutscher Text")

-- ---- Zuordnung ----
local a, s = head(SPIDER)
ok(a == A .. "Beißen, Ducken, Spurt", "Spinne, gemeinsame alphabetisch, ohne Tierausbilder und Tempo: " .. a)
ok(s == S .. "Gespinst", "Spinne, besondere: " .. s)
ok(select(2, plain(view.shared)) == 3 and select(2, plain(view.special)) == 1, "je Fähigkeit ein Icon")
ok(view.shared.shown ~= false and view.special.shown ~= false, "beide Zeilen sichtbar")
a, s = head(BEAR)
ok(a == A .. "Beißen, Ducken, Klaue, Spurt" and s == S .. "Prankenhieb", "Bär: " .. a .. " / " .. s)
a, s = head(NEU)
ok(a == A .. NONE and s == S .. NONE, "nichts bekannt: beide „unbekannt“")

-- im Entdeckermodus dasselbe, auch ohne ein studiertes Tier
NS.char.discover = true
a, s = head(SPIDER)
ok(a == A .. "Beißen, Ducken, Spurt" and s == S .. "Gespinst", "Entdeckermodus: dasselbe")
NS.char.discover = false

-- zwei Fähigkeiten, die nur diese Familie lernt: beide in der Zeile
by["Klaue"].families = { BEAR }
a, s = head(BEAR)
ok(s == S .. "Klaue, Prankenhieb", "zwei besondere: beide, alphabetisch: " .. s)
by["Klaue"].families = FAMS["Klaue"]

-- ---- Eine zweite Familie, von anderen Spielern gemeldet ----
local web = by["Gespinst"].ranks[1]
web.tp, web.level = 10, 5   -- fester Preis und Pet-Stufe, unabhängig von den Stammdaten
local function receive(rep, sender)
  FireEvent("CHAT_MSG_ADDON", "FHPets",
    ("L1;%d;%d:a:%d:%d;%d;%s"):format(NEU, web.id, web.tp, web.level, NOW - 100, rep), "WHISPER", sender)
  for _ = 1, 50 do RunTimers() end
end
receive("a1000001", "Bote Eins")
receive("a1000002", "Bote Zwei")
ok(NS.FamilyConf(by["Gespinst"], NEU) == NS.CONF_UNSURE, "2 Melder: unsicher")
a = head(NEU)
ok(a == A .. NONE, "unsicher, ohne Schalter: nicht gezeigt")
NS.db.ui.showUncertain = true
a, s = head(NEU)
ok(a == A .. "Gespinst?" and s == S .. NONE, "unsicher, mit Schalter: gemeinsam mit „?“: " .. a)
a, s = head(SPIDER)
ok(s == S .. "Gespinst" and not a:find("Gespinst", 1, true), "bei der Spinne bleibt es die besondere")
NS.db.ui.showUncertain = false
receive("a1000003", "Bote Zwei")
ok(NS.FamilyConf(by["Gespinst"], NEU) == NS.CONF_SURE, "3 Melder: belegt")
a, s = head(NEU)
ok(a == A .. "Gespinst" and s == S .. NONE, "belegt: gemeinsam, ohne „?“")
a, s = head(SPIDER)
ok(a == A .. "Beißen, Ducken, Gespinst, Spurt" and s == S .. NONE, "bei der Spinne jetzt auch gemeinsam: " .. a)

-- ---- Lage: Die Kacheln beginnen unter der letzten Zeile des Kopfs ----
local function top(f) return -f.point[#f.point] end
local function firstTile() return top(view.tiles.items[1]) end
ok(top(view.special) > top(view.shared), "„Besondere Fähigkeit“ unter „Fähigkeiten“")
local plainTop = firstTile()
ok(plainTop >= top(view.special) + 16, "Kacheln unter dem Kopf: " .. plainTop)
NS.db.skinSame = {}   -- eigene Gruppierung vorhanden: ohne Sicherheitsabfrage
NS.SkinSurvey("skins edit")
view:Render()
ok(NS.skinMerge.on, "Editiermodus an")
ok(top(view.famZoomLabel) >= top(view.special) + 16 and firstTile() > top(view.famZoomLabel) + 16,
  "Editiermodus: Zoom-Zeile unter dem Kopf, Kacheln darunter")
NS.SkinSurvey("skins edit")
view:Render()
ok(firstTile() == plainTop, "Editiermodus aus: wieder wie vorher")

-- ---- ohne Familie (Gebiet ohne Tiere) ----
for k in pairs(D.beasts) do D.beasts[k] = nil end
NS.ResetTrophies()
view:Render()
ok(view.shared.shown == false and view.special.shown == false, "ohne Familie: beide Zeilen weg")
local x, y = NS.FamilyAbilities(nil)
ok(#x == 0 and #y == 0, "ohne Familie: leere Listen")
