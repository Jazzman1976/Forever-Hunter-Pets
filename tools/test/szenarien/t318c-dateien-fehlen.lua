-- #318: Fehlen beide Dateien oder nur die des Charakters, startet das Addon ohne Fehler; der Charakter beginnt neu.
local NPC, MAP = 2323, 1439
ForeverHunterPetsCharDB = nil
Login(nil)
ok(type(NS.db.ui) == "table" and type(NS.char.filters) == "table", "beide fehlen: Vorgaben sind da")
ok(not NS.ModeChosen(), "beide fehlen: Modus noch nicht gewählt")
ok(next(NS.db.loc) == nil and next(NS.db.seenIn) == nil, "beide fehlen: keine Funde")

ForeverHunterPetsCharDB = nil
Login({ loc = { [NPC] = { [MAP] = "MN" } }, seenIn = { [NPC] = "1439" }, lore = { [NPC] = true }, discoverOwner = "" })
NS.char.discover, NS.char.modeChosen = true, true
ok(NS.BeastStatus(NPC, MAP) == "unknown", "nur Charakter fehlt: er beginnt neu")
ok(NS.db.loc[NPC][MAP] == "MN" and NS.db.lore[NPC] == true, "nur Charakter fehlt: Konto unverändert")
NS.char.shareFinds = true
ok(NS.BeastStatus(NPC, MAP) == "known", "mit „Funde meiner anderen Charaktere zeigen“ sind sie zu sehen")
