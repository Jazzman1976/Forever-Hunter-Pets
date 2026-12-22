-- #235: Eine Antwort nimmt nicht mehr die neuesten 20 Zähmungen, sondern mischt in dieser Reihenfolge: Abweichungen von
-- den Stammdaten, eigene noch nicht sicher belegte, fremde noch nicht sicher belegte; sicher Belegtes höchstens 2,
-- die frischesten. Nichts vom Partner selbst. Stammdaten im Test: Waldspinne (30) lehrt Beißen 1 (17253), belegt;
-- UNSURE lehrt nur unsicher Belegtes (aus den Stammdaten gesucht, weil jeder Import Paare sicher macht); Minenspinne (43) steht ohne Lehre darin.

math.randomseed(42)
SENT = {}
C_ChatInfo.SendAddonMessage = function(_, msg, kind, target)
  SENT[#SENT + 1] = { msg = msg, kind = kind, target = target }
  if kind == "YELL" then return 4 end
  return 0
end
function IsInGuild() return true end
function IsInGroup() return false end
function IsInRaid() return false end
local function run() for _ = 1, 2000 do RunTimers() end end
local H = function(name) return NS.ReporterHash(name) end
local T = 1792400000

local A, B, C = H("Melder-Eins"), H("Melder-Zwei"), H("Melder-Drei")
local partner = H("Ein-Partner")
local UNSURE, unsureSpells = nil, {}
do
  local perNpc = {}
  for _, a in ipairs(NS.Data.abilities) do
    for _, t in ipairs(a.teach or {}) do
      local e = perNpc[t[1]] or { spells = {} }
      perNpc[t[1]] = e
      if (t[3] or 1) == 1 or a.speed then e.no = true end
      for _, r in ipairs(a.ranks) do if r.rank == t[2] then e.spells[#e.spells + 1] = r.id end end
    end
  end
  for npc, e in pairs(perNpc) do
    if not e.no and #e.spells > 0 and (not UNSURE or npc < UNSURE) then UNSURE, unsureSpells = npc, e.spells end
  end
end
ok(UNSURE ~= nil, "Stammdaten: ein Tier mit nur unsicher belegter Lehre gefunden")
local obs = {
  -- sicher belegt nach den Stammdaten: eigene Waldspinnen mit Beißen 1, verschieden frisch
  ("30;5;17253;2.0;%d;"):format(T + 1),
  ("30;5;17253;2.0;%d;"):format(T + 9),
  ("30;6;17253;2.0;%d;"):format(T + 5),
  -- Abweichung: fremde Waldspinne mit Ducken 1 statt Beißen 1
  ("30;5;1742;2.0;%d;%s"):format(T + 2, A),
  -- Abweichung: unbekannter Zauber, auch bei einem Tier ohne Lehre
  ("43;7;999999;2.0;%d;%s"):format(T + 3, B),
  -- eigen, noch nicht sicher: Die Ränge stehen nur unsicher in den Stammdaten
  ("%d;30;%s;2.0;%d;"):format(UNSURE, table.concat(unsureSpells, ","), T + 4),
  -- fremd, noch nicht sicher: Tier ohne Lehre in den Stammdaten, mit Beißen 1 (keine Abweichung)
  ("43;7;17253;2.0;%d;%s"):format(T + 6, C),
  -- sicher belegt über drei Melder und verschiedene Absender: ein Tier, das die Stammdaten nicht kennen
  ("99001;10;;2.0;%d;%s"):format(T + 7, A),
  ("99001;10;;2.0;%d;%s"):format(T + 8, B),
  ("99001;10;;2.0;%d;%s"):format(T + 10, C),
  -- vom Partner selbst gemeldet: geht nicht an ihn zurück
  ("99002;10;;2.0;%d;%s"):format(T + 11, partner),
}
local db = { ui = { share = true }, obs = obs, via = { [A] = A, [B] = B, [C] = C, [partner] = partner } }
Login(db)
run()
local e = db.shareLog[#db.shareLog]

-- Einordnung
local cls = {}
for _, c in ipairs(NS.ShareClasses()) do cls[c.o.npc .. "@" .. c.o.time] = c.class end
ok(cls["30@" .. (T + 1)] == "sure", "Waldspinne mit Beißen 1: sicher belegt nach den Stammdaten")
ok(cls["30@" .. (T + 2)] == "dev", "Waldspinne mit Ducken 1 statt Beißen 1: Abweichung")
ok(cls["43@" .. (T + 3)] == "dev", "unbekannter Zauber: Abweichung")
ok(cls[UNSURE .. "@" .. (T + 4)] == "open", "Rang, der nur unsicher in den Stammdaten steht: noch nicht sicher")
ok(cls["43@" .. (T + 6)] == "open", "Tier ohne Lehre in den Stammdaten: keine Abweichung, noch nicht sicher")
ok(cls["99001@" .. (T + 7)] == "sure", "drei Melder über verschiedene Absender: sicher belegt")

-- Antwort an den Partner
SENT = {}
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;3", "GUILD", "Ein Partner")
run()
local got = {}
for _, s in ipairs(SENT) do
  if s.target == "Ein Partner" and s.msg:sub(1, 3) == "O1;" then got[#got + 1] = s.msg end
end
local function at(pat)
  for i, m in ipairs(got) do if m:find(pat) then return i end end
end
ok(not at("^O1;99002;"), "nichts, was der Partner selbst gemeldet hat")
ok(at("^O1;30;5;1742;") and at("^O1;43;7;999999;") and at("^O1;30;5;1742;") <= 2 and at("^O1;43;7;999999;") <= 2,
  "Abweichungen vorne")
ok(at("^O1;" .. UNSURE .. ";") == 3, "dann eigenes, noch nicht sicher")
ok(at("^O1;43;7;17253;") == 4, "dann fremdes, noch nicht sicher")
ok(#got == 6, "dazu genau 2 sicher belegte, nicht mehr: " .. #got)
ok(at(";" .. (T + 10) .. ";") and at(";" .. (T + 9) .. ";"), "die beiden frischesten sicher belegten")
ok(e.picked.dev == 2 and e.picked.own == 1 and e.picked.foreign == 1 and e.picked.sure == 2, "Zähler je Gruppe")
ok(got[1]:match(";%x%x%x%x%x%x%x%x$"), "jede Zähmung trägt ein Kürzel")

-- Ältere Zähmungen kommen auch an die Reihe: 40 eigene noch nicht sichere, 10 Partner
for i = 1, 40 do db.obs[#db.obs + 1] = ("%d;10;;2.0;%d;"):format(98000 + i, T + 100 + i) end
NS.ObservationsChanged()
SENT = {}
for i = 1, 10 do FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;3", "GUILD", "Partner Nr" .. i) end
run()
local seen = {}
for _, s in ipairs(SENT) do
  local npc = s.msg:match("^O1;(98%d%d%d);")
  if npc then seen[tonumber(npc)] = true end
end
local oldest = 0
for i = 1, 10 do if seen[98000 + i] then oldest = oldest + 1 end end
ok(oldest >= 5, "von den 10 ältesten kommen die meisten in einer der Antworten vor: " .. oldest)
local perAnswer = 0
for _, s in ipairs(SENT) do if s.target == "Partner Nr1" and s.msg:sub(1, 3) == "O1;" then perAnswer = perAnswer + 1 end end
ok(perAnswer == 20, "eine Antwort hat weiter 20 Zähmungen: " .. perAnswer)
