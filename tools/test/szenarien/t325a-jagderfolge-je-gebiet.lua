-- #325: Jagderfolge, die zu einem Gebiet passen. Die Liste (67 mit 119 Jagdpunkten, höchstens eine Gruppe je Gebiet,
-- alles übersetzt, nach den Stammdaten schaffbar), jede Art zu zählen genau an der Grenze, falsches Gebiet, gesperrtes
-- Tier, Merken und Namen vom Client.
-- lädt: UI/Widgets.lua
local L, D = NS.L, NS.Data
local de = NS.Locales.deDE
C_Map = { GetMapInfo = function(id) return { name = "Zone " .. id } end }
ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = {}, seenIn = {}, lore = {} }
Login({ loc = {}, seenIn = {}, lore = {}, locIn = {} })
RunTimers()

-- ---- Die Liste ----
-- Noch ohne Fundort in den Stammdaten; mit dem nächsten Import streichen. Finden lassen sie sich schon
local PENDING = { ["beast.1416.14222"] = true, ["beast.1424.14279"] = true, ["beast.1432.14268"] = true }   -- bis zum Import für 1.11.0
local new, points, groups, singles, perMap, order = {}, 0, 0, 0, {}, true
local titles, kinds = {}, {}
for _, f in ipairs(NS.Feats()) do
  if f.kind or f.npc then
    new[#new + 1] = f
    points = points + f.points
    assert(not titles[f.title], "Titel doppelt: " .. f.title)
    titles[f.title] = true
    perMap[f.map] = perMap[f.map] or { groups = 0, singles = 0 }
    local p = perMap[f.map]
    if f.kind then
      groups, p.groups, kinds[f.kind] = groups + 1, p.groups + 1, true
      if p.singles > 0 then order = false end
      assert(f.id == "group." .. f.map .. "." .. f.kind, f.id)
      assert(NS.FeatGoal(f):find("^Finde " .. f.at .. " "), "Satz: " .. NS.FeatGoal(f))
    else
      singles, p.singles = singles + 1, p.singles + 1
      assert(f.id == (f.tame and "tame." or "beast.") .. f.map .. "." .. f.npc and f.at == 1, f.id)
      assert(D.beasts[f.npc] and D.beasts[f.npc].de and NS.FeatGoal(f) == (f.tame and "Zähme: " or "Gesucht: ") .. D.beasts[f.npc].de, "Satz: " .. NS.FeatGoal(f))
      assert(not NS.Blocked(f.npc, f.map), "gesperrt: " .. f.id)
    end
  end
end
ok(#new == 67 and points == 119 and groups == 31 and singles == 36,
  ("67 Jagderfolge mit 119 Jagdpunkten, 31 Gruppen, 36 einzelne Tiere (%d, %d, %d, %d)"):format(#new, points, groups, singles))
for map, p in pairs(perMap) do assert(p.groups <= 1, "mehr als eine Gruppe in " .. map) end
ok(order, "höchstens eine Gruppe je Gebiet, sie steht vor den einzelnen Tieren")
for map, list in pairs(NS.ZONE_FEATS) do
  for _, z in ipairs(list) do assert(de[z.name] and de[z.name] ~= z.name, "ohne deutschen Titel: " .. z.name) end
end
for kind, k in pairs(NS.FEAT_KINDS) do assert(de[k.goal] and kinds[kind], "Art ohne Satz oder ungenutzt: " .. kind) end
ok(true, "Titel und Sätze übersetzt, keine ungenutzte Art")

-- ---- Zählen ----
local function find(npc, map, xy)
  for _, db in ipairs({ NS.char, NS.db }) do
    db.loc[npc] = db.loc[npc] or {}
    db.loc[npc][map] = xy or "AA"
  end
end
local function reset() NS.char.loc, NS.char.lore, NS.db.loc, NS.db.lore = {}, {}, {}, {} end
local function value(f) return NS.FeatValue(f, NS.FeatCounts()) end

-- Schaffbar nach den Stammdaten: alles finden, was es in dem Gebiet gibt
reset()
for npc, zones in pairs(D.coords) do for map in pairs(zones) do find(npc, map) end end
local counts, missing = NS.FeatCounts(), {}
for _, f in ipairs(new) do
  local can = NS.FeatValue(f, counts) >= f.at
  if f.tame then can = D.coords[f.npc] and D.coords[f.npc][f.map] ~= nil end   -- zu zähmen, wo es lebt (Zählen: t341)
  if not can and not PENDING[f.id] then missing[#missing + 1] = f.id end
  if can and PENDING[f.id] then print("  hat jetzt Fundorte, aus PENDING streichen: " .. f.id) end
end
ok(#missing == 0, "nach den Stammdaten schaffbar, fehlt: " .. table.concat(missing, ", "))

-- jede Gruppe und jedes Tier: eins darunter noch nicht, genau getroffen geschafft, im falschen Gebiet nie
local function members(f)
  local out = {}
  for npc, zones in pairs(D.coords) do   -- nur Tiere dieses Gebiets, sonst dauert es über eine Minute
    if zones[f.map] and not NS.Blocked(npc, f.map) then
      reset(); find(npc, f.map)
      if value(f) == 1 then out[#out + 1] = npc end
    end
  end
  table.sort(out)
  return out
end
local tested = {}
for _, f in ipairs(new) do
  if f.tame then
    -- prüft t341
  elseif f.npc then
    reset()
    assert(value(f) == 0, f.id .. " ohne Fund")
    find(f.npc, 9999)
    assert(value(f) == 0, f.id .. " im falschen Gebiet")
    find(f.npc, f.map)
    assert(value(f) == 1, f.id .. " gefunden")
  elseif not tested[f.kind] and not PENDING[f.id] then
    tested[f.kind] = true
    local m = members(f)
    assert(#m >= f.at, f.id .. ": nur " .. #m)
    reset()
    for i = 1, f.at - 1 do find(m[i], f.map) end
    find(m[f.at], 9999)
    assert(value(f) == f.at - 1, f.id .. " zu früh")
    find(m[f.at], f.map)
    assert(value(f) == f.at, f.id .. " fehlt an der Grenze")
  end
end
ok(true, "jedes Tier und jede Art genau an der Grenze, nur im richtigen Gebiet")
local byId = {}
for _, f in ipairs(new) do byId[f.id] = f end
reset(); find(2753, 1418); find(2727, 1418)
ok(value(byId["group.1418.coyotes"]) == 1, "Barnabus ist ein Wolf, aber kein Kojote")
reset(); find(276111, 1426); find(1199, 1426)
ok(value(byId["group.1426.snowLeopards"]) == 1, "Geistfang ist eine Katze, aber kein Schneeleopard")
reset(); find(2681, 1425); find(2505, 1425)
ok(value(byId["group.1425.nonWolves"]) == 1, "Hinterland: der Wolf zählt nicht")
-- ein Tier, das nicht in den Daten steht: zählt mit seiner Familie, ohne Familie nicht
reset(); find(999001, 1425)
ok(value(byId["group.1425.nonWolves"]) == 0, "unbekannte Familie zählt nicht")
NS.db.tameFams = { [999001] = 5, [999002] = 4 }
ok(value(byId["group.1425.nonWolves"]) == 1, "neues Tier zählt mit seiner Familie")
find(999002, 1440)
ok(value(byId["group.1440.bears"]) == 1, "neuer Bär zählt in Ashenvale mit")
NS.db.tameFams = nil

-- ---- Merken und Sperren ----
reset()
NS.char.featsDone = {}
find(521, 1431)
NS.CheckFeatsNow()
local done = NS.char.featsDone["beast.1431.521"]
ok(done and done:find(";1$") and L["Wolf in Wolf's Clothing"] == "Wolf im Wolfspelz", "gemerkt: " .. tostring(done))
local function has(id) for _, f in ipairs(NS.Feats()) do if f.id == id then return true end end return false end
local blocked, sum = NS.Blocked, NS.FeatPoints()
NS.Blocked = function(npc, ...) return npc == 521 or npc == 574 or blocked(npc, ...) end
ok(has("beast.1431.521") and not has("beast.1431.574"), "gesperrt: offen verschwindet, geschafft bleibt")
ok(NS.FeatPoints() == sum, "mit den Jagdpunkten")
NS.Blocked = blocked

-- ---- Namen vom Client, wenn die Daten keinen in dieser Sprache haben ----
local asked = {}
C_TooltipInfo = { GetHyperlink = function(link)
  local npc = tonumber(link:match("0%-(%d+)%-0+$"))
  asked[npc] = true
  return { lines = { { leftText = "Client " .. npc } } }
end }
NS.ResolveNames()
ok(next(asked) == nil, "auf Deutsch fehlt keiner, also keine Frage")
local own = NS.HasOwnName
NS.HasOwnName = function(npc) if npc == 14266 then return NS.ClientName(npc) ~= nil end return own(npc) end
NS.char.feats = false
NS.ResolveNames()
ok(not asked[14266], "Jagderfolge aus: keine Frage")
NS.char.feats = nil
NS.ResolveNames()
ok(asked[14266] and NS.ClientName(14266) == "Client 14266", "gefragt und gemerkt")
