-- #310: Ein Tier ohne bekannte Stufe machte jeden Rang „fehlt dir, erreichbar“, weil dafür 0 galt. Jetzt zählt die Stufe des
-- Tiers, ersatzweise die Pet-Stufe des Rangs, ohne beides die Höchststufe 60. Filter und Details gehen gleich vor.
-- lädt: UI/Widgets.lua UI/MapCanvas.lua UI/Abilities.lua
local LEVEL = 39
function UnitLevel() return LEVEL end
ForeverHunterPetsCharDB = { discover = false, modeChosen = true }
Login({ obs = {} })
NS.CONTENT_W, NS.CONTENT_H = 876, 576
local W, D = NS.W, NS.Data

-- eigene Testtiere an einer vorhandenen Fähigkeit, unabhängig vom Stand der Stammdaten
local bite
for _, a in ipairs(D.abilities) do
  if a.source == "tame" and NS.Learnable(a) and #a.ranks >= 4 then bite = a; break end
end
ok(bite, "Fähigkeit mit vier Rängen da")
local UNKNOWN, LOW, HIGH = 990310, 990311, 990312
D.beasts[UNKNOWN] = { cls = 0, zones = {} }
D.beasts[LOW] = { cls = 0, zones = {}, de = "Niedrig", en = "Low", fam = 2, min = 15, max = 16 }
D.beasts[HIGH] = { cls = 0, zones = {}, de = "Hoch", en = "High", fam = 2, min = 45, max = 46 }
local r1, r2, r3, r4 = bite.ranks[1], bite.ranks[2], bite.ranks[3], bite.ranks[4]
r1.level, r2.level, r3.level, r4.level = 40, nil, 35, 40
bite.teach = {
  { UNKNOWN, r1.rank },                     -- Stufe fehlt, Pet-Stufe 40
  { UNKNOWN, r2.rank },                     -- beides fehlt
  { LOW, r3.rank },                         -- Tier unter der Pet-Stufe, wie der Savannenpatriarch mit Ducken 4
  { UNKNOWN, r4.rank }, { HIGH, r4.rank },  -- gemischt
}

local texts = {}
local plainText = W.Text
W.Text = function(...) local t = plainText(...); texts[#texts + 1] = t; return t end
local v = NS.BuildAbilities(CreateFrame())
ok(type(v.ApplyFilter) == "function", "Ansicht gebaut")

local function inList(r, key)
  v.show = { [key] = true, innate = true, trainer = true }
  v:ApplyFilter()
  for _, e in ipairs(v.entries) do if e.r == r then return e end end
end
-- Ist der Rang mit genau diesem Haken zu sehen und mit dem anderen nicht?
local function state(r)
  local a, u = inList(r, "available"), inList(r, "unavailable")
  ok(not (a and u) and (a or u), "Rang genau unter einem der beiden Haken")
  return a and "erreichbar" or "außer Reichweite"
end
local function is(r, level, want, what)
  LEVEL = level
  local got = state(r)
  ok(got == want, what .. ", Stufe " .. tostring(level) .. ": " .. got)
end
local function shows(head)
  for _, t in ipairs(texts) do if t.shown ~= false and t.text == head then return true end end
  return false
end
local NOW, LATER = NS.L["Tameable at your level (%d)"], NS.L["Above your level (%d)"]
local function sections(r, level, now, later, what)
  LEVEL = level
  v.selected = inList(r, "available") or inList(r, "unavailable")
  v:RenderDetail()
  for n = 1, 2 do
    ok(shows(NOW:format(n)) == (n == now), what .. ": „" .. NOW:format(n) .. "“")
    ok(shows(LATER:format(n)) == (n == later), what .. ": „" .. LATER:format(n) .. "“")
  end
end

local function all(mode)
  is(r1, 39, "außer Reichweite", mode .. ": Stufe des Tiers fehlt, Pet-Stufe 40")
  is(r1, 40, "erreichbar", mode .. ": Stufe des Tiers fehlt, Pet-Stufe 40")
  is(r2, 59, "außer Reichweite", mode .. ": beides fehlt")
  is(r2, 60, "erreichbar", mode .. ": beides fehlt")
  is(r3, 14, "außer Reichweite", mode .. ": Tier ab 15, Pet-Stufe 35")
  is(r3, 15, "erreichbar", mode .. ": Tier ab 15, Pet-Stufe 35")
  is(r4, 39, "außer Reichweite", mode .. ": gemischt")
  is(r4, 40, "erreichbar", mode .. ": gemischt")
  is(r1, nil, "erreichbar", mode .. ": Stufe des Jägers nicht lesbar")
  is(r2, nil, "erreichbar", mode .. ": Stufe des Jägers nicht lesbar")
end

-- Komplettmodus: Filter und Details
ok(not NS.Discovering(), "Komplettmodus")
all("Komplettmodus")
sections(r1, 39, nil, 1, "Pet-Stufe 40 auf Stufe 39")
sections(r1, 40, 1, nil, "Pet-Stufe 40 auf Stufe 40")
sections(r2, 59, nil, 1, "ohne beides auf Stufe 59")
sections(r2, 60, 1, nil, "ohne beides auf Stufe 60")
sections(r3, 15, 1, nil, "Tier ab 15 auf Stufe 15")
sections(r4, 39, nil, 2, "gemischt auf Stufe 39")
sections(r4, 40, 1, 1, "gemischt auf Stufe 40")
sections(r4, 45, 2, nil, "gemischt auf Stufe 45")
ok(NS.LevelText(NS.Teachers(bite, r1)[1].beast) == "?", "die Stufe des Tiers bleibt „?“")

-- Entdeckermodus: dieselben Tiere, alle verborgen
NS.char.discover = true
ok(NS.Discovering(), "Entdeckermodus")
ok(#NS.Teachers(bite, r1) == 0 and NS.Teachers(bite, r1).undiscovered == 1, "Tier verborgen")
ok(NS.Teachers(bite, r4).undiscoveredMin == 40, "gemischt: niedrigste Stufe 40")
all("Entdeckermodus")
