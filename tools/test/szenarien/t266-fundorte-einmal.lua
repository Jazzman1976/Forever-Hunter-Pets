-- #266: Ein Fundort zählt einmal, auch wenn er in den mitgelieferten Daten, in den eigenen und in fremden Zellen
-- steht. Karte (ns.Coords) und Zahl (ns.ZoneCounts) passen immer zusammen.
-- Riesiger Waldschreiter (2323) steht in den Stammdaten im Dämmerwald (1439), Kresh (3653) in den Höhlen des
-- Wehklagens (Instanz 43, Kennung 1000043, Zelle „PP“).
local NPC, MAP, NEWMAP, KRESH, WC = 2323, 1439, 1436, 3653, 1000043
local ALPHA = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmn"
local function cellOf(p)
  local cx, cy = math.floor(p[1] / 2), math.floor(p[2] / 2)
  return ALPHA:sub(cx + 1, cx + 1) .. ALPHA:sub(cy + 1, cy + 1)
end
local function distinct(pts)
  local set, n = {}, 0
  for _, p in ipairs(pts) do
    local key = p[1] .. ":" .. p[2]
    if not set[key] then set[key] = true; n = n + 1 end
  end
  return n
end

-- ohne Zellen: nur die Daten
ForeverHunterPetsCharDB = { discover = false, modeChosen = true }
Login({})
ok(not NS.Discovering(), "Komplettmodus")
local data = NS.Coords(NPC, MAP)
local nData = #data
ok(nData >= 2, "Daten: mindestens zwei Fundorte (" .. nData .. ")")
ok(NS.ZoneCounts(NPC)[MAP] == nData, "ohne Zellen: Zahl wie die Daten")
local d1, d2 = cellOf(data[1]), cellOf(data[2])
local used = {}
for _, p in ipairs(data) do used[cellOf(p)] = true end
local free = {}
for c in ALPHA:gmatch(".") do
  if not used[c .. c] and #free < 2 then free[#free + 1] = c .. c end
end
ok(d1 ~= d2 and #free == 2, "zwei Zellen aus den Daten, zwei freie")

-- eigene und fremde Zellen (3 Melder über 3 Absender) auf Punkten der Daten und auf freien Zellen
local via = { a0000001 = "e0000001", a0000002 = "e0000002", a0000003 = "e0000003" }
ForeverHunterPetsCharDB = { discover = false, modeChosen = true, loc = { [NPC] = { [MAP] = d1 .. free[1] } } }
Login({ via = via,
  loc = { [NPC] = { [MAP] = d1 .. free[1], [NEWMAP] = "AA" }, [KRESH] = { [WC] = "PP" } },
  locIn = { [NPC] = { [MAP] = {
    a0000001 = d1 .. d2 .. free[1] .. free[2],   -- zwei aus den Daten, die eigene freie, eine neue
    a0000002 = d1 .. free[2],
    a0000003 = d2,
  } } } })
ok(NS.ForeignCellsOk(NPC, MAP), "fremde Zellen werden gezeigt")
local pts = NS.Coords(NPC, MAP)
ok(#pts == nData + 2, "Daten plus zwei neue Zellen (" .. #pts .. " statt " .. (nData + 2) .. ")")
ok(distinct(pts) == #pts, "jeder Punkt einmal")
ok(NS.ZoneCounts(NPC)[MAP] == #pts, "Zahl wie die Karte (" .. tostring(NS.ZoneCounts(NPC)[MAP]) .. ")")
ok(NS.ZoneCounts(NPC, true)[MAP] == #pts, "voller Bestand: ebenso")
ok(NS.CellMaps(NPC)[MAP] == 2, "ns.CellMaps zählt nur, was die Daten nicht haben")

-- Karte ohne Daten: die eigene Zelle zählt
ok(#NS.Coords(NPC, NEWMAP) == 1 and NS.ZoneCounts(NPC)[NEWMAP] == 1, "neue Zone: ein Fundort")

-- Instanz wie Kresh: Daten „PP“ und eigene Zelle „PP“ sind ein Fundort; die Zone bleibt
ok(#NS.Coords(KRESH, WC) == 1, "Kresh: ein Punkt (" .. #NS.Coords(KRESH, WC) .. ")")
ok(NS.ZoneCounts(KRESH)[WC] == 1, "Kresh: ein Fundort (" .. tostring(NS.ZoneCounts(KRESH)[WC]) .. ")")
ok(NS.CellMaps(KRESH)[WC] == 0, "alle Zellen in den Daten: Karte bleibt mit 0")
local inWC = false
for _, z in ipairs(NS.BeastZonesAll(KRESH)) do if z == WC then inWC = true end end
ok(inWC, "Kresh: Zone bleibt")

-- Entdeckermodus, nicht studiert: nur die eigenen Zellen, auch die, die die Daten haben
NS.char.discover = true
ok(NS.Discovering() and NS.BeastStatus(NPC, MAP) == "found", "Entdeckermodus, gefunden")
ok(#NS.Coords(NPC, MAP) == 2, "eigene Zellen: beide (" .. #NS.Coords(NPC, MAP) .. ")")
ok(NS.ZoneCounts(NPC)[MAP] == 2, "Zahl wie die Karte")
ok(NS.ZoneCounts(NPC, true)[MAP] == nData + 2, "voller Bestand für „X von Y“ unverändert")
