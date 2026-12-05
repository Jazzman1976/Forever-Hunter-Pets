-- #236: Das Addon merkt sich je Partner (Kürzel), was er schon bekommen hat (Prüfsummen der vom Client angenommenen
-- Nachrichten), und schickt es nicht wieder. Höchstens 500 Partner, 500 Prüfsummen je Partner, nach 30 Tagen ab dem
-- ersten Kontakt vergessen. Keine Namen, keine Inhalte.

local result = {}   -- Ziel → Ergebnis des Clients (Standard 0 = angenommen)
SENT = {}
C_ChatInfo.SendAddonMessage = function(_, msg, kind, target)
  SENT[#SENT + 1] = { msg = msg, kind = kind, target = target }
  if kind == "YELL" then return 4 end
  return result[target] or 0
end
function IsInGuild() return true end
function IsInGroup() return false end
function IsInRaid() return false end
local function run() for _ = 1, 2000 do RunTimers() end end
local T = 1792400000

local function tamesTo(name)
  local list = {}
  for _, s in ipairs(SENT) do
    if s.target == name and s.msg:sub(1, 3) == "O1;" then list[#list + 1] = s.msg end
  end
  return list
end

-- 30 eigene Zähmungen von Tieren, die die Stammdaten nicht kennen (alle „eigen, noch nicht sicher“)
local obs = {}
for i = 1, 30 do obs[i] = ("%d;10;;2.0;%d;"):format(97000 + i, T + i) end
local db = { ui = { share = true }, obs = obs }
Login(db)
run()
local rep = NS.ReporterHash("Stamm-Partner")

-- erstes Gespräch: 20 Zähmungen, 20 Prüfsummen gemerkt
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;3", "GUILD", "Stamm Partner")
run()
local first = tamesTo("Stamm Partner")
ok(#first == 20, "erstes Gespräch: 20 Zähmungen")
local e = db.partners[rep]
ok(e and e.s == NOW and e.t == NOW, "Partner mit erstem und letztem Kontakt gemerkt")
ok(e and #e.h % 8 == 0 and #e.h >= 20 * 8, "Prüfsummen gemerkt: " .. (e and #e.h / 8 or 0))

-- zweite Sitzung: nur die 10 übrigen, nichts doppelt
Login(db)
run()
SENT = {}
NOW = NOW + 3600
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;3", "GUILD", "Stamm Partner")
run()
local second = tamesTo("Stamm Partner")
local before = {}
for _, m in ipairs(first) do before[m] = true end
local dup = 0
for _, m in ipairs(second) do if before[m] then dup = dup + 1 end end
ok(#second == 10 and dup == 0, "zweites Gespräch: nur die 10 übrigen, nichts doppelt (" .. #second .. ", doppelt " .. dup .. ")")
ok(db.partners[rep].t == NOW and db.partners[rep].s == NOW - 3600, "letzter Kontakt neu, erster bleibt")
local last = db.shareLog[#db.shareLog]
ok(last.memSkipped >= 20, "übersprungen gezählt: " .. last.memSkipped)

-- dritte Sitzung: alles schon da, keine Zähmung
Login(db)
run()
SENT = {}
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;3", "GUILD", "Stamm Partner")
run()
ok(#tamesTo("Stamm Partner") == 0, "hat der Partner alles, geht keine Zähmung mehr")

-- nach 30 Tagen ab dem ersten Kontakt: vergessen, alles noch einmal
NOW = NOW - 3600 + 31 * 86400
Login(db)
run()
ok(db.partners[rep] == nil, "beim Einloggen nach 30 Tagen vergessen")
SENT = {}
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;3", "GUILD", "Stamm Partner")
run()
ok(#tamesTo("Stamm Partner") == 20, "danach bekommt er wieder 20")

-- vom Client abgelehnt zählt nicht als geschickt
result["Pech Vogel"] = 9
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;3", "GUILD", "Pech Vogel")
run()
local pech = db.partners[NS.ReporterHash("Pech-Vogel")]
ok(pech == nil or pech.h == "", "abgelehnte Nachrichten kommen nicht ins Gedächtnis")

-- höchstens 500 Partner: der mit dem ältesten letzten Kontakt fällt heraus
db.partners = {}
for i = 1, 500 do db.partners[("%08x"):format(i)] = { s = NOW, t = NOW - 1000 + i, h = "" } end
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;3", "GUILD", "Neuer Partner")
run()
local n = 0
for _ in pairs(db.partners) do n = n + 1 end
ok(n == 500, "weiter 500 Partner: " .. n)
ok(db.partners[("%08x"):format(1)] == nil and db.partners[("%08x"):format(2)] ~= nil, "der älteste ist herausgefallen")
ok(db.partners[NS.ReporterHash("Neuer-Partner")] ~= nil, "der neue ist drin")

-- höchstens 500 Prüfsummen je Partner
local big = NS.ReporterHash("Neuer-Partner")
db.partners[big].h = string.rep("abcdef01", 499)
Login(db)
run()
SENT = {}
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;3", "GUILD", "Neuer Partner")
run()
ok(#db.partners[big].h == 500 * 8, "höchstens 500 Prüfsummen: " .. #db.partners[big].h / 8)

-- keine Namen: nur Kürzel als Schlüssel, nur Zahlen und Hexziffern als Werte
local clean = true
for k, v in pairs(db.partners) do
  if not k:match("^%x%x%x%x%x%x%x%x$") or type(v.s) ~= "number" or type(v.t) ~= "number" or not v.h:match("^%x*$") then
    clean = false
  end
end
ok(clean, "im Gedächtnis stehen keine Namen und keine Inhalte")
