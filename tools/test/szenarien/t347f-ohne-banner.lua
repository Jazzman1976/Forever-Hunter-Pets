-- #347: Client ohne die Warteschlange der Spielmeldungen: Es bleibt die Chatzeile, ohne Fehler.
-- lädt: UI/Widgets.lua UI/LearnAlert.lua
local D = NS.Data
AlertFrame = nil
function UnitExists(unit) return unit == "pet" end
function UnitLevel(unit) return unit == "pet" and 20 or 60 end
function UnitName() return "Bruno" end
function UnitGUID() return "Pet-A" end
function UnitCreatureFamily() return "Testfamilie", 1 end
function IsSpellKnown() return false end
C_PetInfo = { GetPetTrainingPoints = function() return 100, 0 end }
Login({})
D.abilities[#D.abilities + 1] = { en = "Alpha", de = "Alpha", kind = "all", source = "tame", families = {}, teach = {},
  ranks = { { id = 900001, rank = 1, level = 1, tp = 5 } } }
NS.char.known[900001] = "t"
for i = #PRINTED, 1, -1 do PRINTED[i] = nil end
ok(NS.AnnounceLearn("level") and NS.AnnounceLearn("level"), "zweimal gemeldet")
ok(#PRINTED == 2 and PRINTED[1]:find("Alpha", 1, true) and #ERRORS == 0, "nur die Chatzeilen, keine Fehler")
