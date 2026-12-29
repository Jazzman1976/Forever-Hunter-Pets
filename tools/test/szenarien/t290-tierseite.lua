-- #290: eine Tierseite für „Fähigkeiten“ und „Trophäen“, auch für Tiere, die nichts lehren. Kopf „Stufe · Familie ·
-- Status“, Steckbrief mit Spezialisierung, Ernährung („unbekannt“) und „Lehrt“ mit allen Rängen, „! hat dein Pet“ hinter
-- dem Rang. Das Modell zeigt den Skin der Trophäe, von der man kommt, mit eigenem Rahmen je Skin.
-- Riesiger Waldschreiter (2323) lehrt nach den Stammdaten Ducken 2.
-- lädt: UI/Widgets.lua UI/MapCanvas.lua
local de = NS.Locales.deDE
local NOTHING, NODATA = 990951, 990952
Login({ obs = { NOTHING .. ";20;;;1792000001;" } })   -- eigene Zähmung ohne Zauber: lehrt nichts
NS.char.modeChosen, NS.char.discover = true, false
local D = NS.Data
D.beasts[NOTHING] = { fam = 12, min = 20, max = 21, cls = 0 }
D.beasts[NODATA] = { fam = 12, min = 7, cls = 0 }

local page = NS.BuildBeastPage(CreateFrame(), 470, 540)
local function fact(i) return page.facts[i].value.text or "" end

-- so tun, als wäre die Familie noch unbekannt; die Stammdaten kennen Ernährung und Spezialisierung seit 1.10.0
D.families[12].diet, D.families[12].specDe, D.families[12].specEn = nil, nil, nil
page:Open(2323)
ok(page.name.text == NS.BeastName(2323), "Name")
ok(page.sub.text:find(de["Level %s"]:format(""), 1, true) and page.sub.text:find(NS.BeastFamilyText(2323), 1, true),
  "Unterzeile mit Stufe und Familie: " .. page.sub.text)
ok(not page.sub.text:find(de["beast studied"], 1, true), "Komplettmodus: kein Status")
ok(fact(1) == de["unknown"] and fact(2) == de["unknown"], "Spezialisierung und Ernährung unbekannt")
ok(fact(3):find(de["Rank %d"]:format(2), 1, true), "Lehrt nennt den Rang: " .. fact(3))
ok(not fact(3):find(de["your pet has it"], 1, true), "ohne Pet kein „hat dein Pet“")

-- das Pet kann Ducken 2, der Jäger nicht
local rank
for _, a in ipairs(D.abilities) do
  for _, t in ipairs(a.teach) do
    if t[1] == 2323 then for _, r in ipairs(a.ranks) do if r.rank == t[2] then rank = r end end end
  end
end
function UnitExists(u) return u == "pet" end
function IsSpellKnown(id) return id == rank.id end
page:Open(2323)
ok(fact(3):find(de["your pet has it"], 1, true), "„! hat dein Pet“ hinter dem Rang")
UnitExists = function() return false end

page:Open(NOTHING)
ok(fact(3) == de["teaches nothing"], "Tier ohne Lehre: lehrt nichts")
page:Open(NODATA)
ok(fact(3) == NS.NoData(), "Tier ohne Angaben: Keine Daten")
-- eine Zeile je Fähigkeit (Maintainer, 19.12.2026): Alter Schattentatzenpanther (1713) lehrt nach den Stammdaten drei, alle belegt
page:Open(1713)
local _, breaks = fact(3):gsub("\n", "")
ok(breaks == 2 and not fact(3):find(", ", 1, true), "drei Fähigkeiten, drei Zeilen: " .. fact(3))

-- Entdeckermodus: Status mit Haken
NS.char.discover = true
local studied = NS.Studied
NS.Studied = function(npc) return npc == 2323 or studied(npc) end
page:Open(2323)
ok(page.sub.text:find(de["beast studied"], 1, true) and page.sub.text:find("ReadyCheck-Ready", 1, true),
  "Entdeckermodus: „Tier studiert“ mit Haken")
ok(fact(3):find(de["Rank %d"]:format(2), 1, true), "studiert: Lehre sichtbar")

-- Modell: Skin der Trophäe nur über die Skin-Nummer, eigener Rahmen je Skin
D.beasts[2323].disp = { 820, 830 }
page:Open(2323, { disp = 830 })
local m = page.model.models["2323:830"]
ok(m ~= nil, "Rahmen für Skin 830")
ok(#page.model.tries == 1 and page.model.tries[1][1] == "SetDisplayInfo" and page.model.tries[1][2] == 830,
  "von der Trophäe: nur SetDisplayInfo mit ihrem Skin")
page:Open(2323)
ok(page.model.models["2323:820"] ~= nil and page.model.models["2323:820"] ~= m, "ohne Trophäe: erster Skin, eigener Rahmen")
ok(page.model.tries[1][2] == 820 and page.model.tries[2][1] == "SetCreature", "erster Skin, dann über die NPC-ID")
D.beasts[2323].disp = nil
page:Open(2323)
ok(page.model.models[2323] ~= nil and page.model.tries[1][1] == "SetCreature", "ohne Skin-Nummer über die NPC-ID")
