-- #300: Besondere Tiere im Reiter „Gebiet“ – Einteilung (ns.SpecialBeasts), Zähler und Hinweise.
-- Eigene Zone 990300 in den Daten: neun Tiere mit zehn Fundorten, dazu die Fälle.
local D, L = NS.Data, NS.L
local MAP, THIN, INST = 990300, 990301, 1000043
local COMMON = { 990311, 990312, 990313, 990314, 990315, 990316, 990317, 990318, 990319 }
local RARE_MANY, RARE_ELITE, TWO, THREE, ELITE_TWO = 990321, 990322, 990323, 990324, 990325
local THIN_A, THIN_RARE, NEW = 990331, 990332, 990341
local ELITE_MANY, BOSS_THIN, ELITE_INST = 990329, 990333, 990334
local CLOSE3, CLOSE4, CLOSE5, ROW4 = 990335, 990326, 990327, 990328

-- n Fundorte: Mitten verschiedener Zellen, gepackt wie in Data.lua (je drei Ziffern x und y in Promille)
-- step: Abstand in Zellen, ohne Angabe nebeneinander
local function spots(n, step)
  local s = ""
  for i = 1, n do s = s .. ("%03d%03d"):format(10 + 20 * i * (step or 1), 510) end
  return s
end
local function beast(npc, cls, map, n, step)
  D.beasts[npc] = { de = "Testtier " .. npc, fam = 1, min = 10, max = 11, cls = cls }
  D.coords[npc] = { [map] = spots(n, step) }
end
for _, npc in ipairs(COMMON) do beast(npc, 0, MAP, 10) end
beast(RARE_MANY, 4, MAP, 20)
beast(RARE_ELITE, 2, MAP, 1)
beast(TWO, 0, MAP, 2)
beast(THREE, 0, MAP, 3, 5)
beast(CLOSE3, 0, MAP, 3)
beast(CLOSE4, 0, MAP, 4)
D.coords[CLOSE4][MAP] = "510510530510510530530530"   -- vier Zellen im Quadrat
beast(CLOSE5, 0, MAP, 5)
beast(ROW4, 0, MAP, 4)
beast(ELITE_TWO, 1, MAP, 2)
beast(ELITE_MANY, 1, MAP, 20)
beast(BOSS_THIN, 3, THIN, 1)
beast(ELITE_INST, 1, INST, 1)
beast(THIN_A, 0, THIN, 1)
beast(THIN_RARE, 4, THIN, 1)

-- eigene Funde: gewöhnlich, rar, dazu ein Tier, das sonst niemand kennt
local loc = { [COMMON[1]] = { [MAP] = "AA" }, [RARE_MANY] = { [MAP] = "AA" }, [TWO] = { [MAP] = "AAABACADAE" },
  [NEW] = { [MAP] = "AAAMAZAa" } }
ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = loc }
-- fremde Melder über verschiedene Absender, sonst reicht ihre Zahl nicht (ns.ForeignConf)
local via = { a0000001 = "e0000001", a0000002 = "e0000002", a0000003 = "e0000003" }
Login({ via = via, loc = loc, trackNames = { [NEW] = "1;Neuling" } })

-- ---- Einteilung ----
local s = NS.SpecialBeasts(MAP)
ok(s[COMMON[1]] == nil and s[COMMON[5]] == nil, "zehn Fundorte: allgemein")
ok(s[RARE_MANY] == "rare", "rar mit vielen Fundorten: besonders")
ok(s[RARE_ELITE] == "rare", "Rar-Elite mit einem Fundort: rar geht vor")
ok(s[TWO] == "few", "zwei Fundorte: besonders, auch mit fünf eigenen Zellen")
ok(s[THREE] == nil, "drei Fundorte weit auseinander: allgemein")
ok(s[CLOSE3] == "few" and select(2, NS.KnownSpots(CLOSE3, MAP)) == 3, "drei Fundorte in 3 × 3 Zellen: besonders")
ok(s[CLOSE4] == "few" and select(2, NS.KnownSpots(CLOSE4, MAP)) == 2, "vier Fundorte in 3 × 3 Zellen: besonders")
ok(s[CLOSE5] == nil, "fünf Fundorte: allgemein, auch dicht beieinander")
ok(s[ROW4] == nil and select(2, NS.KnownSpots(ROW4, MAP)) == 4, "vier Fundorte in einer Reihe, über vier Zellen: allgemein")
ok(s[ELITE_TWO] == "few", "Elite mit zwei Fundorten: der Grund „wenige“ geht vor")
ok(s[ELITE_MANY] == "elite", "Elite mit vielen Fundorten: besonders")
ok(NS.KnownSpots(NEW, MAP) == 4 and s[NEW] == nil, "nur selbst gefunden: die eigenen Zellen zählen, hier weit auseinander")
s = NS.SpecialBeasts(THIN)
ok(s[THIN_A] == nil, "dünn belegtes Gebiet: wenige Fundorte zählen nicht")
ok(s[THIN_RARE] == "rare", "dünn belegtes Gebiet: rar zählt")
ok(s[BOSS_THIN] == "elite", "dünn belegtes Gebiet: Elite und Boss zählen")
ok(NS.SpecialBeasts(INST)[ELITE_INST] == nil, "Instanz: Elite allein zählt nicht")
local anyFew = false
for _, why in pairs(NS.SpecialBeasts(INST)) do anyFew = anyFew or why == "few" end
ok(not anyFew, "Instanz: niemand nur wegen weniger Fundorte")
ok(next(NS.SpecialBeasts(999999)) == nil, "Gebiet ohne Tiere: leer, kein Fehler")

-- geteilte Zellen ab der Schwelle zählen, darunter nicht
NS.db.locIn = { [TWO] = { [MAP] = { a0000001 = "ZZ" } } }
ok(NS.KnownSpots(TWO, MAP) == 2, "ein fremder Melder: zählt noch nicht")
NS.db.locIn[TWO][MAP] = { a0000001 = "ZZ", a0000002 = "ZZ", a0000003 = "ZZ" }
ok(NS.KnownSpots(TWO, MAP) == 3, "drei Melder: der dritte Fundort zählt einmal: " .. NS.KnownSpots(TWO, MAP))
ok(NS.SpecialBeasts(MAP)[TWO] == nil, "mit dem dritten Fundort allgemein")
NS.db.locIn = {}

-- ---- Zähler ----
local p = NS.ZoneProgress(MAP)
ok(p.beasts == 20, "zwanzig Tiere: " .. p.beasts)
ok(p.special == 7 and p.specialKnown == 2, "besondere: " .. p.specialKnown .. " von " .. p.special)
ok(p.beastsKnown == 4, "gefunden insgesamt, wie bisher: " .. p.beastsKnown)
local t = NS.ZoneTallies({ MAP })
ok(t[MAP].found == 4 and t[MAP].beasts == 20, "Haken und Jägerrang zählen weiter alle Tiere")

-- ---- Hinweise ----
ok(NS.SpecialHint("rare", MAP) == "Es zeigt sich nur selten.", "Zeile: rar")
ok(NS.SpecialHint("few", MAP) == "Nur an wenigen Orten gesehen.", "Zeile: wenige Fundorte")
ok(NS.SpecialHint("elite", MAP) == "Es ist stärker als andere Tiere.", "Zeile: Elite, nicht „selten“")
ok(NS.MapHint("unknown", TWO, "elite"):find("starke Tier", 1, true), "Karte: Elite")
ok(NS.SpecialHint(nil, MAP) == nil, "Zeile: allgemeines Tier ohne besonderen Hinweis")
ok(NS.SpecialHint("rare", INST) == nil, "Instanz: der heutige Hinweis bleibt")
local plain, few, rare = NS.MapHint("unknown", TWO), NS.MapHint("unknown", TWO, "few"), NS.MapHint("unknown", TWO, "rare")
ok(few:find("Quest", 1, true) and few:find("Vielleicht", 1, true), "Karte: wenige Fundorte, nur vielleicht eine Quest")
ok(rare:find("rare Tier", 1, true) and not rare:find("wenigen Orten", 1, true), "Karte: rar, nicht „an wenigen Orten“")
ok(plain ~= few and plain ~= rare, "Karte: allgemeines Tier wie bisher")
ok(NS.ClassWord(4) == "Rar" and NS.ClassWord(2) == "Rar-Elite" and NS.ClassWord(1) == "Elite" and NS.ClassWord(0) == nil,
  "Wort der Einstufung")
NS.char.discover = false
ok(NS.SpecialHint("rare", MAP) == nil and NS.MapHint("unknown", TWO, "few") == nil, "Komplettmodus: keine Hinweise")
