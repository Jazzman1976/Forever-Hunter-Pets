-- #318: Fehlt nur die Kontodatei, behält der Charakter seine Funde, und das Konto bekommt sie zurück. Bis dahin löschte
-- dropUnwanted (Core/Sightings.lua) beim Charakter alles, was beim Konto fehlte. Gesperrtes kommt nicht zurück.
-- Riesiger Waldschreiter (2323) lebt nach den Stammdaten in der Dunkelküste (1439).
local NPC, MAP = 2323, 1439
local blocked
for id, v in pairs(NS.Data.notTameable or {}) do
  if v == true and (not blocked or id < blocked) then blocked = id end
end
ok(blocked ~= nil, "ein überall gesperrtes Tier in den Daten")

ForeverHunterPetsCharDB = { discover = true, modeChosen = true,
  loc = { [NPC] = { [MAP] = "MN" }, [blocked] = { [MAP] = "MN" } },
  seenIn = { [NPC] = "1439", [blocked] = "1439" }, lore = { [NPC] = true } }
Login(nil)
ok(NS.char.loc[NPC] and NS.char.loc[NPC][MAP] == "MN" and NS.char.seenIn[NPC] == "1439", "Charakter behält Fundort und Fährte")
ok(NS.BeastStatus(NPC, MAP) == "known", "Status bleibt „Tier studiert“")
ok(NS.db.loc[NPC] and NS.db.loc[NPC][MAP] == "MN" and NS.db.seenIn[NPC] == "1439" and NS.db.lore[NPC] == true,
  "Konto hat Fundort, Fährte und Wildtierkunde wieder")
ok(NS.char.loc[blocked] == nil and NS.char.seenIn[blocked] == nil, "Gesperrtes ist beim Charakter weg")
ok(NS.db.loc[blocked] == nil and NS.db.seenIn[blocked] == nil, "und kommt beim Konto nicht zurück")
ok(NS.db.discoverOwner == "", "Übernahme alter Funde: es gab nichts zu übernehmen")
