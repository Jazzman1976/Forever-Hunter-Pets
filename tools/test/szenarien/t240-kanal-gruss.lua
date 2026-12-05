-- #240: Im Kanal grüßt der Neue. Was beim eigenen Beitritt als anwesend gemeldet wird, grüßt er per Flüstern,
-- zufällig höchstens 30, ohne sich selbst, die Gilde und geheime Namen. Spätere Beitritte grüßt er nicht; ihr Gruß ist
-- einer aus dem Kanal, und darauf antwortet ein Anwesender höchstens 10 Neuen je Stunde. Im Kampf wartet die Antwort
-- bis zu 10 Minuten und geht erst dann von den 10 ab; danach verfällt sie. Namen werden nie gespeichert.

local CH = "ForeverHunterPetsNet"
SENT = {}
C_ChatInfo.SendAddonMessage = function(_, msg, kind, target)
  SENT[#SENT + 1] = { msg = msg, kind = kind, target = target }
  if kind == "YELL" then return 4 end
  return 0
end
function IsInGuild() return true end
function IsInGroup() return false end
function IsInRaid() return false end
local GUILD = { "Gilde Eins", "Gilde Zwei", "Gilde Drei" }
function GetNumGuildMembers() return #GUILD end
function GetGuildRosterInfo(i) return GUILD[i] end
function UnitGUID() return "Player-1-0001" end
CHANNELS = { { 1, "Allgemein", 1 }, { 2, "Handel", 2 }, { 3, "LokaleVerteidigung", 22 }, { 4, "Handel (lokal)", 46 } }

local function run() for _ = 1, 300 do RunTimers() end end
local function wait(sec) for _ = 1, math.ceil(sec / 5) do CLOCK = CLOCK + 5; RunTimers() end end
local function join(name, guid) FireEvent("CHAT_MSG_CHANNEL_JOIN", "", name, "", "5. " .. CH, "", "", 0, 5, CH, 0, 0, guid or ("Player-1-" .. name)) end
local function greetsTo(name, back)
  local n = 0
  for _, s in ipairs(SENT) do
    if s.kind == "WHISPER" and s.target == name and s.msg:sub(1, 3) == "H1;" and (back == nil or (s.msg:find(";R$") ~= nil) == back) then n = n + 1 end
  end
  return n
end
local function whisperGreeting(name) FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;3", "WHISPER", name) end

-- drei eigene Zähmungen, damit ein Gespräch ein paar Nachrichten lang dauert
local db = { ui = { share = true }, obs = { "97001;10;;2.0;1792400001;", "97002;10;;2.0;1792400002;", "97003;10;;2.0;1792400003;" } }
ForeverHunterPetsCharDB = {}
Login(db)
FireEvent("PLAYER_ENTERING_WORLD", true, false)
wait(140)
ok(GetChannelName(CH) == 5, "beigetreten")
local log = db.shareLog[#db.shareLog]

-- ---- Der Neue: 50 Anwesende im selben Augenblick wie YOU_CHANGED ----
FireEvent("CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", "5. " .. CH, "", "", 0, 5, CH)
for i = 1, 45 do join("Jaeger " .. i) end
for _, g in ipairs(GUILD) do join(g) end
join("Test Realm", "Player-1-0001")   -- man selbst
SECRETS["Geheim Name"] = true
join("Geheim Name")
join("Jaeger 1")                        -- doppelt gemeldet
SENT = {}
run()
local greeted, seen = 0, {}
for _, s in ipairs(SENT) do
  if s.kind == "WHISPER" and s.msg:sub(1, 3) == "H1;" then
    greeted = greeted + 1
    ok(not seen[s.target], "niemand zweimal gegrüßt: " .. s.target)
    seen[s.target] = true
  end
end
ok(greeted == 30, "höchstens 30 Anwesende gegrüßt: " .. greeted)
ok(not seen["Test Realm"] and not seen["Geheim Name"], "nicht sich selbst, nicht geheime Namen")
for _, g in ipairs(GUILD) do ok(not seen[g], "Gildenmitglied nicht im Kanal gegrüßt: " .. g) end
ok(log.chanPresent == 48 and log.chanGreeted == 30 and log.chanGuild == 3, ("gezählt: anwesend %d, gegrüßt %d, Gilde %d"):format(log.chanPresent, log.chanGreeted, log.chanGuild))

-- ein Anwesender grüßt zurück: der Neue antwortet mit einem Gespräch, ohne erneuten Rückgruß
local first = next(seen)
SENT = {}
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;3;R", "WHISPER", first)
run()
ok(greetsTo(first) == 0, "auf den Rückgruß kein weiterer Gruß")
ok(log.talks >= 1, "Rückgruß eines Anwesenden: Gespräch begonnen")

-- spätere Beitritte grüßt der Neue nicht
CLOCK = CLOCK + 10
SENT = {}
join("Spaeter Kommer")
run()
ok(greetsTo("Spaeter Kommer") == 0 and log.chanSeen == 1, "späterer Beitritt: nicht gegrüßt, gezählt")

-- ---- Als Anwesender: Grüße aus dem Kanal, höchstens 10 je Stunde ----
SENT = {}
for i = 1, 12 do join("Neu " .. i) end
for i = 1, 12 do whisperGreeting("Neu " .. i) end
run()
local answered = 0
for i = 1, 12 do if greetsTo("Neu " .. i, true) == 1 then answered = answered + 1 end end
ok(answered == 10 and log.chanAnswered == 10 and log.chanSkipped == 2, ("10 beantwortet (mit Rückgruß), 2 ausgelassen: %d, %d"):format(log.chanAnswered, log.chanSkipped))
ok(greetsTo("Neu 11") == 0 and greetsTo("Neu 12") == 0, "über der Grenze: kein Rückgruß")
-- ein zweiter Gruß desselben verbraucht nichts
whisperGreeting("Neu 1")
run()
ok(log.chanSkipped == 2 and log.chanAnswered == 10, "zweiter Gruß eines Beantworteten zählt nicht")

-- ein geflüsterter Gruß ohne Kanal (etwa eine ältere Version per Suche) gilt wie bisher, ohne Grenze
SENT = {}
whisperGreeting("Alter Sucher")
run()
ok(greetsTo("Alter Sucher", true) == 1, "Gruß ohne Kanal: beantwortet wie bisher")

-- nach einer Stunde wieder Platz
CLOCK = CLOCK + 3601
SENT = {}
join("Neu 13")
whisperGreeting("Neu 13")
run()
ok(greetsTo("Neu 13", true) == 1 and log.chanAnswered == 11, "nach einer Stunde wieder beantwortet")

-- ---- Kampf: Antwort wartet bis zu 10 Minuten ----
InCombatLockdown = function() return true end
join("Kampf Neu")
whisperGreeting("Kampf Neu")
SENT = {}
wait(60)
ok(greetsTo("Kampf Neu") == 0 and log.chanAnswered == 11, "im Kampf: noch keine Antwort, nichts abgezogen")
InCombatLockdown = function() return false end
wait(10)
run()
ok(greetsTo("Kampf Neu", true) == 1 and log.chanAnswered == 12, "nach dem Kampf nachgeholt")

InCombatLockdown = function() return true end
join("Zu Spaet")
whisperGreeting("Zu Spaet")
wait(605)
InCombatLockdown = function() return false end
wait(10)
run()
ok(greetsTo("Zu Spaet") == 0 and log.chanExpired == 1 and log.chanAnswered == 12, "nach 10 Minuten verfallen, ohne Abzug")

-- ---- Kanal verlassen bricht Wartendes aus dem Kanal ab, anderes bleibt ----
run()
local before = log.talksAborted
join("Letzter Neu")
whisperGreeting("Letzter Neu")                                         -- Gespräch aus dem Kanal
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;3", "GUILD", "Gilde Zwei")   -- Gespräch aus der Gilde
FireEvent("CHAT_MSG_CHANNEL_NOTICE", "YOU_LEFT", "", "", "5. " .. CH, "", "", 0, 5, CH)
ok(log.talksAborted == before + 1, "von Hand verlassen: genau das Gespräch aus dem Kanal abgebrochen")
SENT = {}
run()
ok(greetsTo("Letzter Neu") == 0 and greetsTo("Gilde Zwei", true) == 1, "Rückgruß an den Neuen entfällt, die Gilde läuft weiter")

-- /fhp teilen nennt die Zahlen des Kanals
PRINTED = {}
NS.ShareStatus()
local line = false
for _, p in ipairs(PRINTED) do if p:find("Im Kanal: anwesend 48, gegrüßt 30", 1, true) then line = true end end
ok(line, "/fhp teilen: Zeile zum Grüßen im Kanal")

-- ---- nach /reload: kein eigener Beitritt, also niemand anwesend ----
Login(db)
FireEvent("PLAYER_ENTERING_WORLD", false, true)
log = db.shareLog[#db.shareLog]
SENT = {}
join("Nach Reload")
run()
ok(greetsTo("Nach Reload") == 0 and log.chanPresent == 0 and log.chanSeen == 1, "nach /reload: Beitritt zählt als später, kein Gruß")

-- keine Namen in den SavedVariables
local function hasName(t, seen2)
  seen2 = seen2 or {}
  if seen2[t] then return false end
  seen2[t] = true
  for k, v in pairs(t) do
    for _, n in ipairs({ "Jaeger 1", "Neu 1", "Kampf Neu", "Spaeter Kommer" }) do
      if v == n or k == n then return true end
    end
    if type(v) == "table" and hasName(v, seen2) then return true end
  end
  return false
end
ok(not hasName(db) and not hasName(ForeverHunterPetsCharDB), "keine Namen aus dem Kanal gespeichert")
