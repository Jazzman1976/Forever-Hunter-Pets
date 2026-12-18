-- #285: Ein selbst gezähmtes Tier steht nur in Zonen mit echtem Fundort, nicht in jeder Zone, in der man es gesehen
-- hat. Und die Sperrliste mit `karten` hält ein Tier aus einer Zone heraus, in der es nicht lebt (Grenzzelle).
-- Junger Fleischreißer (199) lebt nach den Stammdaten in Westfall (1436); Elwynn (1429) ist für ihn gesperrt.
-- 1437 (Sumpfland) und 990285 (keine echte Karte) sind Zonen, in denen man ihn nur gesehen hat.
local NPC, HOME, ELWYNN, SEEN, NOWHERE = 199, 1436, 1429, 1437, 990285
local seen = table.concat({ HOME, ELWYNN, SEEN, NOWHERE }, ",")
ForeverHunterPetsCharDB = { discover = false, modeChosen = true,
  seenIn = { [NPC] = seen }, loc = { [NPC] = { [HOME] = "PP", [ELWYNN] = "Bj" } } }
Login({ seenIn = { [NPC] = seen }, loc = { [NPC] = { [HOME] = "PP", [ELWYNN] = "Bj" } },
  obs = { ("%d;8;;;1792000285;"):format(NPC) } })   -- eigene Zähmung (ohne Kürzel)

-- Sperrliste: Elwynn ist beim Laden aufgeräumt, neue Zellen dort kommen nicht hinein
ok(NS.Blocked(NPC, ELWYNN), "in Elwynn gesperrt")
ok(not NS.Blocked(NPC, HOME), "in Westfall nicht gesperrt")
ok(NS.db.loc[NPC][ELWYNN] == nil and NS.char.loc[NPC][ELWYNN] == nil, "Zelle in Elwynn beim Laden entfernt")
ok(NS.db.loc[NPC][HOME] == "PP", "Zelle in Westfall bleibt")
local list = NS.db.seenIn[NPC] or ""
ok(not (("," .. list .. ","):find("," .. ELWYNN .. ",", 1, true)), "Fährte in Elwynn entfernt (" .. list .. ")")
ok(NS.AddCells(NPC, ELWYNN, "Bk") == 0, "neue Zelle in Elwynn abgewiesen")
ok(NS.NoteSeenIn(NPC, ELWYNN) == false, "neue Fährte in Elwynn abgewiesen")

-- Zähmung zählt nur über ihre Zelle: in Westfall, nicht in den Zonen, in denen man das Tier nur gesehen hat
local function has(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
for _, mode in ipairs({ "Komplettmodus", "Entdeckermodus" }) do
  NS.char.discover = mode == "Entdeckermodus"
  ok(NS.Discovering() == NS.char.discover, mode)
  ok(NS.LivesIn(NPC, HOME), mode .. ": lebt in Westfall")
  ok(NS.BeastsIn(HOME)[NPC] ~= nil, mode .. ": steht in Westfall")
  for _, z in ipairs({ ELWYNN, SEEN, NOWHERE }) do
    ok(not NS.LivesIn(NPC, z), mode .. ": lebt nicht in " .. z)
    ok(NS.BeastsIn(z)[NPC] == nil, mode .. ": steht nicht in der Liste von " .. z)
    ok(not has(NS.BeastZones(NPC), z), mode .. ": " .. z .. " nicht unter seinen Zonen")
    ok(not has(NS.BeastZonesAll(NPC), z), mode .. ": " .. z .. " nicht unter allen Zonen")
  end
  ok(not has(NS.DiscoverZones(), NOWHERE), mode .. ": keine Zone nur aus der Fährte eines gezähmten Tiers")
  -- lebt dort nicht: „Noch nie gesehen“, keine Fährte (bis #285 „track“ über die Zähmung anderswo)
  ok(NS.BeastStatus(NPC, SEEN) == "unknown", mode .. ": nur gesehen, lebt woanders (" .. NS.BeastStatus(NPC, SEEN) .. ")")
end

-- Gegenprobe: Ein Tier ohne jeden Fundort steht weiter dort, wo man es gesehen hat (Fährte, 16.10.2026)
local LONE = 990286
NS.db.seenIn[LONE] = tostring(NOWHERE)
NS.char.seenIn[LONE] = tostring(NOWHERE)
ok(NS.BeastsIn(NOWHERE)[LONE] ~= nil, "Tier ohne Fundort: Fährte zählt")
ok(has(NS.DiscoverZones(), NOWHERE), "Tier ohne Fundort: Zone in der Liste")
