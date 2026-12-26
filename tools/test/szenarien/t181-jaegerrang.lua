-- #181: Jägerrang nach den gefundenen Tieren über alle Zonen, dieselbe Summe wie die Gesamtzeile im Reiter „Gebiet“
-- (ns.ZoneTallies, #180). Er steht seit #184 nur noch im Reiter „Jagderfolge“ (t184d). Feste Schwellen 0/30/75/150/250
-- (seit #184): Fährtenleser, Pirschjäger, Wildhüter, Großwildjäger, Meister der Wildnis.
local L = NS.L
local de = NS.Locales.deDE

-- ---- Rang je Schwelle, genau an der Grenze ----
local function rankAt(n)
  local r, nx = NS.HunterRank(n)
  return L[r.name], nx and L[nx.name], nx and nx.at
end
local cases = {
  { 0, "Fährtenleser", "Pirschjäger", 30 },
  { 29, "Fährtenleser", "Pirschjäger", 30 },
  { 30, "Pirschjäger", "Wildhüter", 75 },
  { 74, "Pirschjäger", "Wildhüter", 75 },
  { 75, "Wildhüter", "Großwildjäger", 150 },
  { 149, "Wildhüter", "Großwildjäger", 150 },
  { 150, "Großwildjäger", "Meister der Wildnis", 250 },
  { 249, "Großwildjäger", "Meister der Wildnis", 250 },
  { 250, "Meister der Wildnis", nil, nil },
  { 500, "Meister der Wildnis", nil, nil },
}
for _, c in ipairs(cases) do
  local name, nextName, nextAt = rankAt(c[1])
  ok(name == c[2] and nextName == c[3] and nextAt == c[4],
    ("%d Tiere: %s, nächster %s ab %s"):format(c[1], tostring(name), tostring(nextName), tostring(nextAt)))
end
-- wie viele Tiere bis zum nächsten Rang fehlen
local _, nx = NS.HunterRank(37)
ok(nx.at - 37 == 38, "bei 37 fehlen 38 bis Wildhüter")
ok(NS.HunterRank(nil).name == "Tracker", "ohne Zahl: Fährtenleser")

-- Texte
ok(de["Master of the Wild"] == "Meister der Wildnis" and de["Big Game Hunter"] == "Großwildjäger" and de["Warden"] == "Wildhüter" and de["Stalker"] == "Pirschjäger"
  and de["Tracker"] == "Fährtenleser", "deutsch: Ränge")
