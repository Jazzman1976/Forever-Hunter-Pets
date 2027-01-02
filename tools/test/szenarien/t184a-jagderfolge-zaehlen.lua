-- #184: Jagderfolge, Zählen. Die Liste (135 Jagderfolge, 277 Jagdpunkte, davon 67 und 119 je Gebiet, siehe t325a), keine Schwelle in Titel und Kennung, jede Zahl
-- genau an der Grenze und laut Stammdaten erreichbar. „Gefunden“ und „studiert“ zählen wie die Reiter „Gebiet“ und
-- „Trophäen“; Rar-Elite zählt doppelt, Angriffstempo als Rang, Funde anderer Spieler nie.
-- lädt: UI/Widgets.lua
local L, D = NS.L, NS.Data
local de = NS.Locales.deDE
local NAMES = { [2548] = "Testland" }
C_Map = { GetMapInfo = function(id) return { name = NAMES[id] or ("Zone" .. string.char(65 + id % 26) .. string.char(65 + id // 26 % 26)) } end }

ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = {}, seenIn = {}, lore = {} }
Login({ loc = {}, seenIn = {}, lore = {}, locIn = {} })

-- ---- Die Liste ----
local feats = NS.Feats()
local points, ids, groups = 0, {}, {}
for _, f in ipairs(feats) do
  points = points + f.points
  assert(not ids[f.id], "Kennung doppelt: " .. f.id)
  ids[f.id] = f
  groups[f.group] = (groups[f.group] or 0) + 1
  assert(f.points == 1 or f.points == 3 or f.points == 5, "Jagdpunkte 1, 3 oder 5: " .. f.id)
  assert(not f.title:find("%d"), "Zahl im Titel: " .. f.title)
  local rest = f.id   -- uiMapID und NPC-ID sind keine Schwellen
  if f.map then rest = rest:gsub("%." .. f.map .. "%f[%D]", "") end
  if f.npc then rest = rest:gsub("%." .. f.npc .. "$", "") end
  assert(not rest:find("%d"), "Zahl in der Kennung: " .. f.id)
  assert(NS.FeatGoal(f):find(tostring(f.at)) or f.at == 1, "der Satz nennt die Schwelle: " .. NS.FeatGoal(f))
end
ok(#feats == 135 and points == 277, "135 Jagderfolge mit 277 Jagdpunkten (" .. #feats .. ", " .. points .. ")")
ok(groups.studied == 6 and groups.zones == 113 and groups.abilities == 4 and groups.prey == 6 and groups.found == 6,
  "je Gruppe 6, 113, 4, 6 und 6")
ok(true, "keine Schwelle in Titel oder Kennung, jeder Satz nennt sie")
ok(ids["zones.lord"].at == 5 and ids["scout.1436"].at == 10 and ids["ranger.1436"].at == 10
  and ids["scout.1436"].points == 1 and ids["ranger.1436"].points == 3, "Westfall: beide Ziele 10, 1 und 3 Jagdpunkte")
ok(ids["studied.owner"].title == "Tierbesitzer" and NS.FeatGoal(ids["studied.owner"]) == "Studiere ein Tier", "Einzahl")
local at = { found = {}, studied = {} }
for _, f in ipairs(feats) do if at[f.group] then table.insert(at[f.group], f.at) end end
ok(feats[1].title == "Erste Begegnung" and NS.FeatGoal(feats[1]) == "Finde ein Tier", "zuerst „Gefundene Tiere“")
ok(table.concat(at.found, " ") == "1 20 50 100 200 350" and table.concat(at.studied, " ") == "1 20 50 100 200 350",
  "gefunden und studiert mit denselben Zahlen")
ok(ids["scout.2548"].title == "Kundschafter: Testland", "Gebiet mit dem Namen vom Client")
-- alles übersetzt
local src = { "Studied beasts", "Zones", "Abilities", "Special beasts", "Found beasts" }
for _, k in ipairs(src) do assert(de[k], "fehlt auf Deutsch: " .. k) end
local translated = {}
for _, t in pairs(de) do translated[t] = true end
for _, f in ipairs(feats) do
  if not f.map then assert(translated[f.title], "nicht übersetzt: " .. f.title) end
end
ok(true, "Gruppen und Titel übersetzt")
-- nennt der Client keinen Namen, bleibt das Gebiet draußen
local info = C_Map.GetMapInfo
C_Map.GetMapInfo = function(id) if id == 2548 then return nil end return info(id) end
ok(#NS.Feats() == 131, "Gebiet ohne Namen fehlt mit allen vier Jagderfolgen (131)")
C_Map.GetMapInfo = info
-- Gebiete nach Namen, Umlaute wie ihre Grundbuchstaben, in „Gebiet“ genauso
NAMES[1431], NAMES[1426], NAMES[1439] = "Dämmerwald", "Dun Morogh", "Dunkelküste"
local function order(list, map)
  local pos = {}
  for i, e in ipairs(list) do local id = map(e); pos[id] = pos[id] or i end
  return pos[1431] < pos[1426] and pos[1426] < pos[1439]
end
ok(order(NS.Feats(), function(f) return f.map or 0 end), "Dämmerwald vor Dun Morogh vor Dunkelküste")
ok(order(NS.DiscoverZones(), function(m) return m end), "in der Zonenauswahl von „Gebiet“ dieselbe Reihenfolge")
NAMES[1431], NAMES[1426], NAMES[1439] = nil, nil, nil

-- ---- Erreichbar: keine Zahl über dem, was die Stammdaten hergeben ----
local beasts, elite, rare = 0, 0, 0
for npc, b in pairs(D.beasts) do
  if not NS.Blocked(npc) then
    beasts = beasts + 1
    if b.cls == 1 or b.cls == 2 or b.cls == 3 then elite = elite + 1 end
    if NS.IsRare(b) and D.coords[npc] then rare = rare + 1 end
  end
end
local ranks = {}
for i, a in ipairs(D.abilities) do
  if a.source == "tame" then
    for _, t in ipairs(a.teach) do
      if (t[3] or 1) == NS.CONF_SURE then ranks[i .. ":" .. t[2]] = true end
    end
  end
end
local nRanks = 0
for _ in pairs(ranks) do nRanks = nRanks + 1 end
local _, total = NS.ZoneTallies()
local have = { studied = beasts, found = total.beasts, elite = elite, rare = rare, ranks = nRanks, rangers = 16 }
print(("  Stammdaten: %d Tiere, %d Elite, %d rar, %d Ränge"):format(beasts, elite, rare, nRanks))
for _, f in ipairs(feats) do
  local max = have[f.what]
  if f.kind or f.npc then
    max = f.at   -- prüft t325a
  elseif f.map then
    max = 0
    for _ in pairs(NS.BeastsIn(f.map)) do max = max + 1 end
  end
  assert(f.at <= max, ("%s: %d verlangt, %d möglich"):format(f.id, f.at, max))
end
ok(true, "jede Zahl ist nach den Stammdaten erreichbar")

-- ---- Zählen ----
local function find(npc, map)
  for _, db in ipairs({ NS.char, NS.db }) do
    db.loc[npc] = db.loc[npc] or {}
    db.loc[npc][map] = "AA"
  end
end
local function study(npc) NS.char.lore[npc] = true; NS.db.lore[npc] = true end
local c = NS.FeatCounts()
ok(c.found == 0 and c.studied == 0 and c.ranks == 0 and c.elite == 0 and c.rare == 0, "leerer Charakter: alles 0")

-- je Zone ein paar Tiere, dazu Studiertes; Vergleich mit den Zählern der Reiter
local n
local list = {}
for npc, zones in pairs(D.coords) do
  for map in pairs(zones) do list[#list + 1] = { npc, map } end
end
table.sort(list, function(x, y) if x[1] ~= y[1] then return x[1] < y[1] end return x[2] < y[2] end)
for i, x in ipairs(list) do
  if i % 3 == 0 then find(x[1], x[2]) end
  if i % 7 == 0 then study(x[1]) end
end
c = NS.FeatCounts()
local tallies, sum = NS.ZoneTallies()
ok(sum.found > 50 and c.found == sum.found, "gefunden = Gesamtzeile (" .. c.found .. ")")
for map, t in pairs(tallies) do
  assert((c.zoneFound[map] or 0) == t.found, "Zone " .. map .. ": " .. tostring(c.zoneFound[map]) .. " statt " .. t.found)
end
ok(true, "gefunden je Gebiet wie im Reiter „Gebiet“")
for map in pairs(NS.FEAT_ZONES) do
  local p = NS.ZoneProgress(map)
  assert((c.zoneStudied[map] or 0) == p.known, "Zone " .. map .. ": studiert")
end
ok(true, "studiert je Gebiet wie im Reiter „Gebiet“")
n = 0
for npc in pairs(D.beasts) do if NS.Studied(npc) then n = n + 1 end end
ok(c.studied == n, "studierte Tiere wie im Reiter „Trophäen“ (" .. n .. ")")
-- Ränge: Vereinigung über die studierten Tiere, wie der Zähler je Gebiet
local want, wantN, speeds = {}, 0, 0
for npc in pairs(D.beasts) do
  for _, e in ipairs(NS.TeachInfo(npc, true) or {}) do
    if e.a.source == "tame" and not want[e.r] then
      want[e.r] = true
      wantN = wantN + 1
      if e.a.speed then speeds = speeds + 1 end
    end
  end
end
ok(c.ranks == wantN and speeds > 0, ("Ränge: %d, davon %d Angriffstempi"):format(c.ranks, speeds))

-- ---- Einstufung ----
local function reset()
  NS.char.loc, NS.char.lore, NS.db.loc, NS.db.lore = {}, {}, {}, {}
end
reset()
local byCls = {}
for _, x in ipairs(list) do
  local cls = (D.beasts[x[1]] or {}).cls
  if cls and not byCls[cls] and not NS.Blocked(x[1], x[2]) then byCls[cls] = x end
end
local x = byCls[2]
ok(x ~= nil, "Stammdaten kennen ein Tier mit „Rar-Elite“")
find(x[1], x[2])
c = NS.FeatCounts()
ok(c.rare == 1 and c.elite == 0, "Rar-Elite gefunden: ein rares Tier, noch keine Elite")
study(x[1])
c = NS.FeatCounts()
ok(c.rare == 1 and c.elite == 1, "Rar-Elite studiert: auch ein Elitetier")
reset()
find(byCls[0][1], byCls[0][2]); study(byCls[0][1])
c = NS.FeatCounts()
ok(c.rare == 0 and c.elite == 0 and c.found == 1 and c.studied == 1, "gewöhnliches Tier: weder Elite noch rar")

-- ---- Fremdes zählt nicht ----
reset()
local npc, map = list[1][1], list[1][2]
NS.db.locIn = { [npc] = { [map] = { aaaa1111 = "AA", bbbb2222 = "AA", cccc3333 = "AA" } } }
NS.db.obs = { npc .. ";10;17253;2.0;1;aaaa1111", npc .. ";10;17253;2.0;1;bbbb2222", npc .. ";10;17253;2.0;1;cccc3333" }
NS.ObservationsChanged()
c = NS.FeatCounts()
ok(c.found == 0 and c.studied == 0 and c.ranks == 0, "Fundorte und Zähmungen anderer Spieler zählen nicht")
NS.db.obs[1] = npc .. ";10;17253;2.0;1;"   -- eigene Zähmung
NS.ObservationsChanged()
ok(NS.FeatCounts().studied == 1, "die eigene Zähmung zählt")

-- ---- Grenzen: eins darunter noch nicht, genau getroffen geschafft ----
RunTimers()
NS.ObservationsChanged()
local counts
NS.FeatCounts = function() return counts end
local function run(set)
  NS.char.featsDone = {}
  counts = { found = 0, studied = 0, ranks = 0, elite = 0, rare = 0, zoneFound = {}, zoneStudied = {}, zoneGroup = {}, zoneBeast = {}, zoneTame = {} }
  set(counts)
  NS.CheckFeatsNow()
  return NS.char.featsDone
end
for _, f in ipairs(feats) do
  if f.what ~= "rangers" then
    local function put(v) return function(t) if f.map then t[f.what][f.npc or f.map] = v else t[f.what] = v end end end
    assert(not run(put(f.at - 1))[f.id], f.id .. " zu früh")
    assert(run(put(f.at))[f.id], f.id .. " fehlt an der Grenze")
  end
end
ok(true, "jede Schwelle genau an der Grenze")
local maps = {}
for m in pairs(NS.FEAT_ZONES) do maps[#maps + 1] = m end
local function rangers(k)
  return run(function(t) for i = 1, k do t.zoneStudied[maps[i]] = NS.FEAT_ZONES[maps[i]] end end)
end
ok(not rangers(4)["zones.lord"] and rangers(5)["zones.lord"] and not rangers(9)["zones.prince"] and rangers(10)["zones.prince"],
  "Herr und Fürst der Reviere ab 5 und 10 Revierkennern")
