-- #240, #249: Im Kanal grüßt der Neue. Wer anwesend ist, liest er nach dem eigenen Beitritt aus der Mitgliederliste
-- (ListChannelByName, Antwort als CHAT_MSG_CHANNEL_LIST, mal in Teilen, die erste Anforderung manchmal ohne Antwort);
-- die Liste bleibt dabei aus den Chatfenstern heraus. Daraus grüßt er per Flüstern zufällig höchstens 30, ohne sich
-- selbst und die Gilde. Ein geflüsterter erster Gruß ist einer aus dem Kanal; darauf antwortet ein Anwesender höchstens
-- 10 Neuen je Stunde. Im Kampf wartet die Antwort bis zu 10 Minuten und geht erst dann von den 10 ab; danach verfällt
-- sie. Namen werden nie gespeichert.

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
local function listArgs(names) return table.concat(names, ", "), "", "", "5. " .. CH, "", "", 0, 5, CH end
local function listPart(names) FireEvent("CHAT_MSG_CHANNEL_LIST", listArgs(names)) end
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

-- neu einloggen und dem Kanal beitreten (vorher draußen, wie nach einem Logout)
local function freshJoin()
  LeaveChannelByName(CH)
  Login(db)
  FireEvent("PLAYER_ENTERING_WORLD", true, false)
  wait(140)
  ok(GetChannelName(CH) == 5, "beigetreten")
  FireEvent("CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", "5. " .. CH, "", "", 0, 5, CH)
  return db.shareLog[#db.shareLog]
end

-- ---- ohne Filterfunktion: keine Liste anfordern, statt sie im Chat zu zeigen ----
local addFilter = ChatFrame_AddMessageEventFilter
ChatFrame_AddMessageEventFilter = nil
local log = freshJoin()
wait(30)
ok(#LISTED == 0 and log.chanList == "kein Filter" and log.chanGreeted == 0, "ohne Filterfunktion keine Anforderung")
ChatFrame_AddMessageEventFilter = addFilter

-- ---- Der Neue: Liste in zwei Teilen, die erste Anforderung ohne Antwort ----
log = freshJoin()
wait(5)
ok(#LISTED == 0, "noch keine Anforderung vor der Prüfung des Platzes")
wait(5)
ok(#LISTED == 1 and LISTED[1] == CH, "Liste angefordert")
wait(5)
ok(#LISTED == 2, "ohne Antwort: noch einmal angefordert")
local part1, part2 = {}, {}
for i = 1, 40 do part1[#part1 + 1] = "Jaeger " .. i end
part1[#part1 + 1] = "*Chef Name"
for i = 41, 45 do part2[#part2 + 1] = "Jaeger " .. i end
for _, g in ipairs(GUILD) do part2[#part2 + 1] = g end
part2[#part2 + 1] = "Test Realm"   -- man selbst
part2[#part2 + 1] = " @Mod Name "
part2[#part2 + 1] = "Jaeger 1"     -- doppelt
ok(not ChatShows("CHAT_MSG_CHANNEL_LIST", listArgs(part1)), "die angeforderte Liste erreicht kein Chatfenster")
ok(ChatShows("CHAT_MSG_CHANNEL_LIST", "A, B", "", "", "3. Anderer", "", "", 0, 3, "Anderer"), "Liste eines anderen Kanals bleibt sichtbar")
SENT = {}
listPart(part1)
listPart(part2)
wait(5)
run()
ok(#LISTED == 2, "nach der Antwort keine weitere Anforderung")
local greeted, seen = 0, {}
for _, s in ipairs(SENT) do
  if s.kind == "WHISPER" and s.msg:sub(1, 3) == "H1;" then
    greeted = greeted + 1
    ok(not seen[s.target], "niemand zweimal gegrüßt: " .. s.target)
    ok(not s.target:find("^[%*@%s]"), "Zeichen für Besitzer und Moderator entfernt: " .. s.target)
    seen[s.target] = true
  end
end
ok(greeted == 30, "höchstens 30 aus der Liste gegrüßt: " .. greeted)
ok(not seen["Test Realm"], "nicht sich selbst")
for _, g in ipairs(GUILD) do ok(not seen[g], "Gildenmitglied nicht im Kanal gegrüßt: " .. g) end
ok(log.chanListed == 50 and log.chanListParts == 2 and log.chanListTries == 2 and log.chanGreeted == 30 and log.chanGuild == 3,
  ("gezählt: Liste %d, Teile %d, Anforderungen %d, gegrüßt %d, Gilde %d"):format(log.chanListed, log.chanListParts,
    log.chanListTries, log.chanGreeted, log.chanGuild))
wait(30)
ok(ChatShows("CHAT_MSG_CHANNEL_LIST", listArgs({ "Jaeger 1" })), "eine selbst angeforderte Liste später: sichtbar")

-- ein Gegrüßter grüßt zurück: der Neue antwortet mit einem Gespräch, ohne erneuten Rückgruß und ohne Grenze
local first = next(seen)
SENT = {}
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;3;R", "WHISPER", first)
run()
ok(greetsTo(first) == 0, "auf den Rückgruß kein weiterer Gruß")
ok(log.talks >= 1 and log.chanAnswered == 0, "Rückgruß eines Gegrüßten: Gespräch begonnen, zählt nicht als Gruß aus dem Kanal")

-- ---- Als Anwesender: geflüsterte erste Grüße sind Grüße aus dem Kanal, höchstens 10 je Stunde ----
SENT = {}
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

-- ein Rückgruß von jemandem, der uns kennt, läuft ohne Grenze
local replied = log.replied
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;3;R", "WHISPER", "Rueck Gruss")
run()
ok(log.replied == replied + 1 and log.chanSkipped == 2, "Rückgruß über der Grenze: beantwortet, nicht ausgelassen")

-- bei abgeschaltetem Kanal gilt ein geflüsterter Gruß wie bisher, ohne Grenze
db.ui.shareChannel = false
SENT = {}
whisperGreeting("Ohne Kanal")
run()
ok(greetsTo("Ohne Kanal", true) == 1 and log.chanSkipped == 2, "Kanal aus: beantwortet wie bisher")
db.ui.shareChannel = true

-- nach einer Stunde wieder Platz
CLOCK = CLOCK + 3601
SENT = {}
whisperGreeting("Neu 13")
run()
ok(greetsTo("Neu 13", true) == 1 and log.chanAnswered == 11, "nach einer Stunde wieder beantwortet")

-- ---- Kampf: Antwort wartet bis zu 10 Minuten ----
InCombatLockdown = function() return true end
whisperGreeting("Kampf Neu")
SENT = {}
wait(60)
ok(greetsTo("Kampf Neu") == 0 and log.chanAnswered == 11, "im Kampf: noch keine Antwort, nichts abgezogen")
InCombatLockdown = function() return false end
wait(10)
run()
ok(greetsTo("Kampf Neu", true) == 1 and log.chanAnswered == 12, "nach dem Kampf nachgeholt")

InCombatLockdown = function() return true end
whisperGreeting("Zu Spaet")
wait(605)
InCombatLockdown = function() return false end
wait(10)
run()
ok(greetsTo("Zu Spaet") == 0 and log.chanExpired == 1 and log.chanAnswered == 12, "nach 10 Minuten verfallen, ohne Abzug")

-- ---- Kanal verlassen bricht Wartendes aus dem Kanal ab, anderes bleibt ----
run()
local before = log.talksAborted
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
for _, p in ipairs(PRINTED) do if p:find("Im Kanal: Liste 50 Namen (2 Teile, 2 Anforderungen), gegrüßt 30", 1, true) then line = true end end
ok(line, "/fhp teilen: Zeile zum Grüßen im Kanal")

-- ---- dreimal keine Antwort: kein Gruß, Grund im Verlauf ----
ForeverHunterPetsCharDB.chanBlock = nil
LISTED = {}
log = freshJoin()
SENT = {}
wait(30)
ok(#LISTED == 3 and log.chanList == "keine Antwort" and log.chanGreeted == 0 and greetsTo("Jaeger 1") == 0,
  "drei Anforderungen ohne Antwort: Grund „keine Antwort“")
PRINTED = {}
NS.ShareStatus()
line = false
for _, p in ipairs(PRINTED) do if p:find("keine Liste: keine Antwort", 1, true) then line = true end end
ok(line, "/fhp teilen nennt den Grund")
listPart({ "Zu Spaet Liste" })   -- kommt die Liste nach dem Aufgeben doch noch, grüßt das Addon nicht
run()
ok(greetsTo("Zu Spaet Liste") == 0, "Liste nach dem Aufgeben: kein Gruß")

-- ---- geheime Liste: ohne Fehler, ohne Namen ----
LISTED = {}
log = freshJoin()
wait(10)
SECRETS["Geheim Eins, Geheim Zwei"] = true
listPart({ "Geheim Eins", "Geheim Zwei" })
wait(5)
run()
ok(log.chanListParts == 1 and log.chanListed == 0 and log.chanGreeted == 0 and #LISTED == 1, "geheime Liste: gezählt, niemand gegrüßt")

-- ---- nach /reload: kein eigener Beitritt, also keine Liste, auch nicht bei einem Platzwechsel ----
Login(db)
FireEvent("PLAYER_ENTERING_WORLD", false, true)
log = db.shareLog[#db.shareLog]
LISTED = {}
FireEvent("CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", "5. " .. CH, "", "", 0, 5, CH)
wait(30)
ok(#LISTED == 0 and log.chanListTries == 0, "nach /reload und Platzwechsel: keine Anforderung")

-- keine Namen in den SavedVariables
local function hasName(t, seen2)
  seen2 = seen2 or {}
  if seen2[t] then return false end
  seen2[t] = true
  for k, v in pairs(t) do
    for _, n in ipairs({ "Jaeger 1", "Neu 1", "Kampf Neu", "Chef Name", "Mod Name" }) do
      if v == n or k == n then return true end
    end
    if type(v) == "table" and hasName(v, seen2) then return true end
  end
  return false
end
ok(not hasName(db) and not hasName(ForeverHunterPetsCharDB), "keine Namen aus dem Kanal gespeichert")
ok(#ERRORS == 0, "keine Fehler")
