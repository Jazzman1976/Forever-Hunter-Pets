-- #300: Besondere Tiere im Reiter „Gebiet“ – Einteilung (ns.SpecialBeasts), Zähler und Hinweise.
-- Eigene Zone 990300 in den Daten: fünf Tiere mit zehn Fundorten, dazu die Fälle.
local D, L = NS.Data, NS.L
local MAP, THIN, INST = 990300, 990301, 1000043
local COMMON = { 990311, 990312, 990313, 990314, 990315 }
local RARE_MANY, RARE_ELITE, TWO, THREE, ELITE_TWO = 990321, 990322, 990323, 990324, 990325
local THIN_A, THIN_RARE, NEW = 990331, 990332, 990341

-- n Fundorte: Mitten verschiedener Zellen, gepackt wie in Data.lua (je drei Ziffern x und y in Promille)
local function spots(n)
  local s = ""
  for i = 1, n do s = s .. ("%03d%03d"):format(10 + 20 * i, 510) end
  return s
end
local function beast(npc, cls, map, n)
  D.beasts[npc] = { de = "Testtier " .. npc, fam = 1, min = 10, max = 11, cls = cls }
  D.coords[npc] = { [map] = spots(n) }
end
for _, npc in ipairs(COMMON) do beast(npc, 0, MAP, 10) end
beast(RARE_MANY, 4, MAP, 20)
beast(RARE_ELITE, 2, MAP, 1)
beast(TWO, 0, MAP, 2)
beast(THREE, 0, MAP, 3)
beast(ELITE_TWO, 1, MAP, 2)
beast(THIN_A, 0, THIN, 1)
beast(THIN_RARE, 4, THIN, 1)

-- eigene Funde: gewöhnlich, rar, dazu ein Tier, das sonst niemand kennt
local loc = { [COMMON[1]] = { [MAP] = "AA" }, [RARE_MANY] = { [MAP] = "AA" }, [TWO] = { [MAP] = "AAABACADAE" },
  [NEW] = { [MAP] = "AAABACAD" } }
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
ok(s[THREE] == nil, "drei Fundorte: allgemein")
ok(s[ELITE_TWO] == "few", "Elite: nur wegen der wenigen Fundorte besonders")
ok(NS.KnownSpots(NEW, MAP) == 4 and s[NEW] == nil, "nur selbst gefunden: die eigenen Zellen zählen")
s = NS.SpecialBeasts(THIN)
ok(s[THIN_A] == nil, "dünn belegtes Gebiet: wenige Fundorte zählen nicht")
ok(s[THIN_RARE] == "rare", "dünn belegtes Gebiet: rar zählt")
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
ok(p.beasts == 11, "elf Tiere: " .. p.beasts)
ok(p.special == 4 and p.specialKnown == 2, "besondere: " .. p.specialKnown .. " von " .. p.special)
ok(p.beastsKnown == 4, "gefunden insgesamt, wie bisher: " .. p.beastsKnown)
local t = NS.ZoneTallies({ MAP })
ok(t[MAP].found == 4 and t[MAP].beasts == 11, "Haken und Jägerrang zählen weiter alle Tiere")
