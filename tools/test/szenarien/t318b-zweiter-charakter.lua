-- #318: Das Konto ist schon wieder teilweise aufgebaut, ein zweiter Charakter loggt sich später ein.
local A, B, MAP = 2323, 2164, 1439
ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = { [A] = { [MAP] = "MNPQ" } },
  seenIn = { [A] = "1439,1440" }, lore = { [A] = true } }
Login({ loc = { [A] = { [MAP] = "MNAB" }, [B] = { [MAP] = "MN" } }, seenIn = { [A] = "1439", [B] = "1439" }, discoverOwner = "" })
ok(NS.char.loc[A][MAP] == "MNPQ" and NS.char.seenIn[A] == "1439,1440", "zweiter Charakter behält seine Funde")
ok(NS.char.loc[B] == nil and NS.char.seenIn[B] == nil, "und bekommt keine der anderen")
ok(NS.db.loc[A][MAP] == "MNABPQ", "Konto: Zellen vereinigt, keine doppelt")
ok(NS.db.seenIn[A] == "1439,1440", "Konto: Zonen vereinigt, keine doppelt")
ok(NS.db.loc[B][MAP] == "MN" and NS.db.seenIn[B] == "1439", "Konto: Funde des ersten Charakters bleiben")
ok(NS.db.lore[A] == true and NS.db.lore[B] == nil, "Konto: Wildtierkunde nur, wo sie war")

-- Alles vorhanden: noch einmal einloggen ändert nichts
Login(ForeverHunterPetsDB)
ok(NS.db.loc[A][MAP] == "MNABPQ" and NS.db.seenIn[A] == "1439,1440" and NS.char.loc[A][MAP] == "MNPQ", "erneutes Einloggen ändert nichts")
