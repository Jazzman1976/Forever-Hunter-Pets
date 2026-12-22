-- #289: /fhp skins fragt zu allen Tieren der Daten die Skin-Nummer ab (frischer Rahmen je Tier, SetCreature, dann
-- GetDisplayInfo), je 10 zugleich; was nicht lädt, nach drei Versuchen nicht; im Kampf ruht es; stop bricht ab.
-- ns.BeastSkins liefert immer eine Liste aus Daten und eigener Erhebung.
Login()
local D = NS.Data
for k in pairs(D.beasts) do D.beasts[k] = nil end
for id = 101, 125 do D.beasts[id] = { fam = 1, min = 5 } end
for id = 101, 122 do CREATURES[id] = 1000 + id end
CREATURES[124] = 5555; SECRETS[5555] = true   -- geheimer Wert gilt wie „nicht geladen“
ForeverHunterPetsDB.skins = { [125] = 999 }   -- schon bekannt
local skins = ForeverHunterPetsDB.skins
local function last() return PRINTED[#PRINTED] or "" end

SlashCmdList.FOREVERHUNTERPETS("skins")
ok(last():find("frage 24 Tiere ab", 1, true), "Start nennt die 24 Tiere ohne Nummer: " .. last())
ok(#MODELS == 10, "erster Schub: 10 Rahmen")
for _, f in ipairs(MODELS) do ok(f.alpha == 0, "Rahmen unsichtbar") break end

LoadModels()
ok(skins[101] == 1101 and skins[110] == 1110, "geladen: Nummern gespeichert")
RunTimers()   -- abgelaufene Wartezeiten zählen nicht mehr, der nächste Schub startet
ok(#MODELS == 20, "zweiter Schub: 10 neue Rahmen, keiner wiederverwendet")
LoadModels()
ok(skins[120] == 1120, "zweiter Schub erhoben")

-- Kampf: der dritte Schub wartet
local combat = true
InCombatLockdown = function() return combat end
RunTimers()
ok(#MODELS == 20, "im Kampf kein neuer Schub")
RunTimers()
ok(#MODELS == 20, "weiter im Kampf: weiter kein Schub")
combat = false
RunTimers()
ok(#MODELS == 24, "nach dem Kampf: letzter Schub mit 4 Tieren")
LoadModels()
ok(skins[121] == 1121 and skins[122] == 1122, "bekannte Tiere des letzten Schubs erhoben")
ok(skins[124] == nil, "geheimer Wert wird nicht gespeichert")
for _ = 1, 3 do RunTimers() end   -- drei Versuche ohne Nummer
ok(skins[123] == nil, "unbekanntes Tier ohne Nummer")
RunTimers()
ok(last():find("fertig – 22 erhoben, 2 nicht geladen, 1 schon bekannt", 1, true), "Abschluss mit Zahlen: " .. last())
ok(#MODELS == 24, "je Tier genau ein Rahmen, auch bei mehreren Versuchen")

-- zweiter Lauf nur mit den beiden ohne Nummer; Stand und Abbruch
SlashCmdList.FOREVERHUNTERPETS("skins")
ok(last():find("frage 2 Tiere ab", 1, true), "zweiter Lauf nur die beiden ohne Nummer")
SlashCmdList.FOREVERHUNTERPETS("skins")
ok(last():find("läuft: 0 von 2", 1, true), "läuft schon: Stand statt Neustart")
SlashCmdList.FOREVERHUNTERPETS("skins stop")
ok(last():find("abgebrochen", 1, true), "stop bricht ab")
CREATURES[123] = 777
LoadModels()
RunTimers()
ok(skins[123] == nil, "nach dem Abbruch wird nichts mehr gespeichert")
SlashCmdList.FOREVERHUNTERPETS("skins stop")
ok(last():find("läuft nicht", 1, true), "stop ohne Lauf")

-- ns.BeastSkins
ok(#NS.BeastSkins(126) == 0, "Tier ohne Daten: leere Liste")
D.beasts[101].disp = { 7, 3 }
skins[101] = 3
local s = NS.BeastSkins(101)
ok(#s == 2 and s[1] == 3 and s[2] == 7, "Liste aus den Daten, sortiert, eigene Nummer nicht doppelt")
D.beasts[102].disp = 50
s = NS.BeastSkins(102)
ok(#s == 2 and s[1] == 50 and s[2] == 1102, "eine Zahl in den Daten, dazu die eigene Erhebung")
