-- #335: „Affentheater“ im Schlingendorntal verlangt fünf Gorillas statt vier. Wer ihn mit vier geschafft hat, behält
-- ihn, und bei ihm steht weiter die Vier.
local D = NS.Data
local MAP, ID = 1434, "group.1434.gorillas"
C_Map = { GetMapInfo = function(id) return { name = "Zone " .. id } end }
ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = {}, seenIn = {}, lore = {} }
Login({ loc = {}, seenIn = {}, lore = {} })
RunTimers()
local f
for _, x in ipairs(NS.Feats()) do if x.id == ID then f = x end end
ok(f and f.title == "Affentheater" and f.at == 5 and f.points == 1, "Titel, Kennung und Jagdpunkt bleiben, fünf verlangt")
ok(NS.FeatGoal(f) == "Finde 5 verschiedene Gorillas", "Satz: " .. NS.FeatGoal(f))

local gorillas = {}
for npc, zones in pairs(D.coords) do
  if zones[MAP] and NS.BeastFamily(npc) == 9 and not NS.Blocked(npc, MAP) then gorillas[#gorillas + 1] = npc end
end
table.sort(gorillas)
ok(#gorillas >= 5, "nach den Stammdaten schaffbar: " .. #gorillas .. " Gorillas mit Fundort")
local function find(i) for _, db in ipairs({ NS.char, NS.db }) do db.loc[gorillas[i]] = { [MAP] = "AA" } end end
for i = 1, 4 do find(i) end
NS.CheckFeatsNow()
ok(NS.FeatValue(f, NS.FeatCounts()) == 4 and not NS.FeatDone(ID), "vier reichen nicht")
find(5)
NS.CheckFeatsNow()
ok(NS.FeatDone(ID) and NS.FeatDone(ID).at == 5, "fünf reichen")

-- mit vier geschafft, bevor die Zahl stieg
NS.char.featsDone = { [ID] = (NOW - 60) .. ";4" }
NS.char.loc[gorillas[5]], NS.db.loc[gorillas[5]] = nil, nil
NS.CheckFeatsNow()
local done = NS.FeatDone(ID)
ok(done and done.at == 4 and done.time == NOW - 60, "mit vier geschafft bleibt geschafft, mit Datum")
ok(NS.FeatGoal(f, done.at) == "Finde 4 verschiedene Gorillas", "und nennt weiter vier")
