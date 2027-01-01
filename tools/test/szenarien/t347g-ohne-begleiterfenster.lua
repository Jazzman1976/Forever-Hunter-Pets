-- #347: Client ohne das Begleiterfenster: keine Zeile, keine Fehler.
-- lädt: UI/Widgets.lua UI/PetWindow.lua
PaperDollPetLevelInfo, PetPaperDollFrameExpBar = nil, nil
Login({})
NS.UpdateUpgrades()
ok(NS.PetWindowLine == nil and #ERRORS == 0, "keine Zeile, keine Fehler")
