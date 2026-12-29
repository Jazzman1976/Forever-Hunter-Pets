-- #181: Jägerrang, seit #184 nach Jagdpunkten (vorher nach gefundenen Tieren) und nur noch im Reiter „Jagderfolge“
-- (t184d). Feste Schwellen 0/15/40/80/125/200: Fährtenleser, Pirschjäger, Wildhüter, Großwildjäger, Veteran der Jagd, Meister der Wildnis (#325).
local L = NS.L

-- ---- Rang je Schwelle, genau an der Grenze ----
local cases = {
  { 0, "Fährtenleser", "Pirschjäger", 15 },
  { 14, "Fährtenleser", "Pirschjäger", 15 },
  { 15, "Pirschjäger", "Wildhüter", 40 },
  { 39, "Pirschjäger", "Wildhüter", 40 },
  { 40, "Wildhüter", "Großwildjäger", 80 },
  { 79, "Wildhüter", "Großwildjäger", 80 },
  { 80, "Großwildjäger", "Veteran der Jagd", 125 },
  { 124, "Großwildjäger", "Veteran der Jagd", 125 },
  { 125, "Veteran der Jagd", "Meister der Wildnis", 200 },
  { 199, "Veteran der Jagd", "Meister der Wildnis", 200 },
  { 200, "Meister der Wildnis", nil, nil },
  { 500, "Meister der Wildnis", nil, nil },
}
for _, c in ipairs(cases) do
  local r, nx = NS.HunterRank(c[1])
  local name, nextName, nextAt = L[r.name], nx and L[nx.name], nx and nx.at
  ok(name == c[2] and nextName == c[3] and nextAt == c[4],
    ("%d Jagdpunkte: %s, nächster %s ab %s"):format(c[1], tostring(name), tostring(nextName), tostring(nextAt)))
end
ok(NS.HunterRank(nil).name == "Tracker", "ohne Zahl: Fährtenleser")

-- der höchste Rang ist mit der Liste zu schaffen
C_Map = { GetMapInfo = function(id) return { name = "Zone " .. id } end }
local sum = 0
for _, f in ipairs(NS.Feats()) do sum = sum + f.points end
ok(sum >= NS.HUNTER_RANKS[#NS.HUNTER_RANKS].at, "höchster Rang erreichbar: " .. sum .. " Jagdpunkte")
