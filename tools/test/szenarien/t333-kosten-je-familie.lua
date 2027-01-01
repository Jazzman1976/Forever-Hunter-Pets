-- #333: Kosten je Familie. „15 TP (0 TP)“ in „Fähigkeiten“ und in „Ausbildung“ ohne Pet, sonst der Preis der Familie; damit
-- rechnen Zustand und Differenz. Eine Ausnahme entfällt durch neuere Lesungen mit dem Normalpreis: eine eigene sofort,
-- fremde ab 3 Meldern über zwei Absender. Geteilt wird auch danach noch.
-- lädt: UI/Widgets.lua UI/MapCanvas.lua UI/Abilities.lua UI/Training.lua
local D, W = NS.Data, NS.W

SENT = {}
C_ChatInfo.SendAddonMessage = function(_, msg, kind) SENT[#SENT + 1] = msg; return kind == "YELL" and 4 or 0 end
function IsInGuild() return true end
function GetGuildInfo() return "Feierabendhelden" end
local function run() for _ = 1, 300 do RunTimers() end end
local function sent()
  local n = 0
  for _, m in ipairs(SENT) do if m:sub(1, 3) == "L1;" then n = n + 1 end end
  SENT = {}
  return n
end

-- Testdaten, unabhängig vom Stand der Stammdaten: Spurt 15, 20 und 25 TP, Rang 1 bei Krebs (8), Bär (4) und Gorilla (9)
-- kostenlos; der Wolf (1) zahlt normal
local R1, R2 = 23099, 23109
local spurt
for _, a in ipairs(D.abilities) do for _, r in ipairs(a.ranks) do if r.id == R1 then spurt = a end end end
ok(spurt and #spurt.ranks >= 2 and spurt.ranks[2].id == R2, "Spurt steht in den Daten")
local r1, r2 = spurt.ranks[1], spurt.ranks[2]
-- Stammdaten: Ausnahmen da, und sie belegen die Familie
ok(r1.tpFam and r1.tpFam[8] and r1.tpFam[8][1] == 0 and NS.DataFamily(spurt, 8), "Ausnahme beim Krebs in den Stammdaten, samt Familie")
local SINCE = NOW - 5 * 86400
r1.tp, r1.level, r2.tp, r2.level = 15, 30, 20, 40
r1.tpFam = { [4] = { 0, SINCE }, [8] = { 0, SINCE }, [9] = { 0, SINCE } }

ForeverHunterPetsCharDB = { discover = false, modeChosen = true }
Login({ ui = { share = true } })
run()
sent()
NS.CONTENT_W, NS.CONTENT_H = 876, 576

-- ---- Preis und Texte ----
ok(NS.RankPrice(r1, 8) == 0 and NS.RankPrice(r1, 1) == 15 and NS.RankPrice(r1) == 15, "Preis: Krebs 0, Wolf 15, ohne Familie 15")
ok(NS.RankPrice(r2, 8) == 20, "Rang 2 beim Krebs: Normalpreis")
ok(NS.PriceText(r1) == "15 TP (0 TP)", "ohne Familie beide Preise: " .. NS.PriceText(r1))
ok(NS.PriceText(r1, 8) == "0 TP" and NS.PriceText(r1, 1) == "15 TP", "mit Familie nur deren Preis")
ok(NS.PriceText(r2) == "20 TP", "Rang ohne Ausnahme wie bisher")
ok(NS.PriceText({ id = 1 }) == nil, "ohne Preis kein Text")
local fams = NS.FamilyNames(spurt, r1)
ok(fams:find("Krebs (0 TP)", 1, true) and fams:find("Bär (0 TP)", 1, true) and fams:find("Wolf", 1, true)
  and not fams:find("Wolf (", 1, true), "„Lernbar für“: Preis hinter der Familie: " .. fams)
ok(not NS.FamilyNames(spurt, r2):find("TP", 1, true) and not NS.FamilyNames(spurt):find("TP", 1, true), "bei Rang 2 und ohne Rang keiner")

-- ---- Texte der Detailfelder mitschreiben ----
local texts
local plainText = W.Text
W.Text = function(...) local t = plainText(...); if texts then texts[#texts + 1] = t end; return t end
local function shows(list, what)
  for _, t in ipairs(list) do if t.shown ~= false and (t.text or ""):find(what, 1, true) then return t.text end end
  return nil
end

-- ---- „Fähigkeiten“ ----
texts = {}
local va = NS.BuildAbilities(CreateFrame())
local ta = texts
local function abilityRow(fam, r)
  va.fam = fam
  va:ApplyFilter()
  for i = 1, va.rows.used do
    local row = va.rows.items[i]
    if row.entry.r == r then
      va.selected = row.entry
      va:RenderDetail()
      return row.meta.text
    end
  end
end
local meta = abilityRow(nil, r1)
ok(meta and meta:find("15 TP (0 TP)", 1, true), "Liste ohne Filter: " .. tostring(meta))
ok(shows(ta, "Krebs (0 TP)") and shows(ta, "15 TP (0 TP)"), "Detailfeld ohne Filter")
meta = abilityRow(8, r1)
ok(meta and meta:find(" 0 TP", 1, true) and not meta:find("15 TP", 1, true), "Filter Krebs: " .. tostring(meta))
meta = abilityRow(1, r1)
ok(meta and meta:find("15 TP", 1, true) and not meta:find("(0 TP)", 1, true), "Filter Wolf: " .. tostring(meta))

-- ---- „Ausbildung“ ----
texts = {}
local vt = NS.BuildTraining(CreateFrame())
local tt = texts
texts = nil
local PET, FREE, HAS = nil, 0, {}
NS.IsKnown = function(r) return r == r1 or r == r2 end
function UnitExists(unit) return unit == "pet" and PET ~= nil end
function UnitCreatureFamily() return PET and NS.FamilyName(PET), PET end
function UnitLevel() return 45 end
function IsSpellKnown(id) return HAS[id] == true end
C_PetInfo = C_PetInfo or {}
C_PetInfo.GetPetTrainingPoints = function() return FREE, 0 end
local function training(pet, free, r, has)
  PET, FREE, HAS = pet, free, has or {}
  vt:Render()
  for i = 1, vt.rows.used do
    local row = vt.rows.items[i]
    if row.entry.r == r then
      vt.selected = row.entry
      vt:RenderDetail()
      return row.entry, row.tp.text
    end
  end
end
local e, tp = training(nil, 0, r1)
ok(e and tp == "15 TP (0 TP)" and shows(tt, "Kosten: 15 TP (0 TP)"), "ohne Pet beide Preise: " .. tostring(tp))
e, tp = training(8, 0, r1)
ok(e.state == "ok" and tp == "0 TP" and shows(tt, "Kosten: 0 Ausbildungspunkte"), "Krebs ohne freie Punkte: lernbar für 0 TP")
e, tp = training(1, 0, r1)
ok(e.state == "tp" and tp == "15 TP" and shows(tt, "Kosten: 15 Ausbildungspunkte") and shows(tt, "kostet 15, dein Pet hat 0"),
  "Wolf ohne freie Punkte: zu wenig TP")
e, tp = training(1, 0, r1, { [R1] = true })
ok(e.state == "has" and tp == "15 TP", "Wolf hat den Rang")
e = training(1, 5, r2, { [R1] = true })
ok(e.state == "ok" and e.cost == 5, "Wolf mit Rang 1: Rang 2 kostet die Differenz")
e = training(8, 5, r2, { [R1] = true })
ok(e.state == "tp" and e.cost == 20, "Krebs mit kostenlosem Rang 1: Rang 2 kostet voll")
ok(not shows(tt, "für dein Pet, es hat schon"), "und kein Hinweis auf eine Differenz")
local OTHER = 7   -- Aasvogel, lernt Spurt nicht
ok(not NS.FamilyMay(spurt, OTHER), "Aasvogel lernt Spurt nicht")
e, tp = training(OTHER, 0, r1)
ok(e.state == "no" and tp == "15 TP (0 TP)" and shows(tt, "Kosten: 15 TP (0 TP)"), "für andere Familien beide Preise")
PET = nil

-- ---- Einordnen fürs Teilen ----
local function row(id, s, x, lvl) return { id = id, s = s, tp = x, lvl = lvl } end
local function class(fam, rows) return (select(2, NS.CheckReading(fam, rows))) end
ok(class(8, { row(R1, "a", 0, 30) }) == "known", "0 TP beim Krebs: bekannt")
ok(class(8, { row(R1, "a", 15, 30) }) == "dev", "15 TP beim Krebs: Abweichung")
ok(class(1, { row(R1, "a", 0, 30) }) == "dev" and class(1, { row(R1, "a", 15, 30) }) == "known", "beim Wolf umgekehrt")
ok(class(8, { row(R1, "u", 0, 30), row(R2, "a", 20, 40) }) == "known", "Rang 2 über dem kostenlosen Rang 1 für volle 20: bekannt")
ok(class(8, { row(R1, "u", 0, 30), row(R2, "a", 5, 40) }) == "dev", "für 5 TP: Abweichung")
ok(class(1, { row(R1, "u", 0, 30), row(R2, "a", 5, 40) }) == "known", "beim Wolf ist 5 der Aufpreis")

-- ---- Fremde Lesungen ----
local function receive(fam, tpShown, at, rep, sender)
  FireEvent("CHAT_MSG_ADDON", "FHPets", ("L1;%d;%d:a:%d:30;%d;%s"):format(fam, R1, tpShown, at, rep), "WHISPER", sender)
end
local T = NOW - 1000
for i = 1, 4 do receive(8, 15, SINCE - 10, "a000000" .. i, "Alt " .. i) end
ok(NS.RankPrice(r1, 8) == 0, "ältere Lesungen widerlegen nichts")
for i = 1, 4 do receive(8, 10, T, "b000000" .. i, "Anders " .. i) end
ok(NS.RankPrice(r1, 8) == 0, "ein anderer Preis als der normale auch nicht")
for i = 1, 4 do receive(4, 15, T, "c000000" .. i, "Bote Allein") end
ok(NS.RankPrice(r1, 4) == 0, "4 Melder über einen Absender: noch nicht")
run()
local refreshed = 0
NS.OnShowConfChanged(function() refreshed = refreshed + 1 end)
receive(8, 15, T, "d0000001", "Bote Eins")
receive(8, 15, T, "d0000002", "Bote Zwei")
ok(NS.RankPrice(r1, 8) == 0, "2 Melder: noch nicht")
receive(8, 15, T, "d0000003", "Bote Zwei")
ok(NS.RankPrice(r1, 8) == 15, "3 Melder über zwei Absender: die Ausnahme entfällt")
run()
ok(refreshed > 0, "die Ansichten ziehen nach")
ok(NS.RankPrice(r1, 9) == 0 and NS.PriceText(r1) == "15 TP (0 TP)", "beim Gorilla bleibt sie")
ok(not NS.FamilyNames(spurt, r1):find("Krebs (", 1, true), "„Lernbar für“: Krebs ohne eigenen Preis")
ok(class(8, { row(R1, "a", 15, 30) }) == "dev", "15 TP beim Krebs bleiben eine Abweichung und werden weiter geteilt")
local dev = NS.ReadingsToShare("ffffffff")
local still = 0
for _, s in ipairs(dev) do if s:find("^8;23099:a:15:") then still = still + 1 end end
ok(still >= 3, "auch in der Antwort auf einen Gruß: " .. still)

-- ---- Eigene Lesung ----
sent()
NS.ReadingConfirmed(9, { at = T, rows = { [R1] = { status = "available", cost = 0, level = 30 } } })
run()
ok(sent() == 0 and NS.RankPrice(r1, 9) == 0, "eigene 0 beim Gorilla: bekannt, nichts zu senden")
NS.ReadingConfirmed(9, { at = T + 10, rows = { [R1] = { status = "available", cost = 15, level = 30 } } })
ok(NS.RankPrice(r1, 9) == 15, "eigene 15 beim Gorilla: die Ausnahme entfällt sofort")
run()
ok(sent() == 1, "und die Lesung wird geteilt")
-- danach lernt das Pet den Rang, die Liste zeigt ihn als aktuellen mit 0
NS.ReadingConfirmed(9, { at = T + 20, rows = { [R1] = { status = "used", cost = 0, level = 30 } } })
run()
ok(NS.RankPrice(r1, 9) == 15, "ein danach gelernter Rang mit 0 holt sie nicht zurück")
NS.ReadingConfirmed(4, { at = T, rows = { [R1] = { status = "used", cost = 15, level = 30 }, [R2] = { status = "used", cost = 0, level = 40 } } })
ok(NS.RankPrice(r1, 4) == 15, "auch ein gelernter niedrigerer Rang nennt den vollen Preis")
ok(NS.PriceText(r1) == "15 TP", "keine Ausnahme mehr gültig: nur der Normalpreis")
