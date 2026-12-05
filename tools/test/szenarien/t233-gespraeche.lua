-- #233: Antworten auf Grüße laufen als offene Gespräche statt als fertige Nachrichten in der Warteschlange. Ein
-- Gespräch erzeugt seine Nachrichten erst, wenn es an der Reihe ist; gesprochen wird nacheinander, ohne Grenze,
-- nichts verfällt. Eigene neue Funde gehen vor, Kampf pausiert, gestrichen wird nur, wer offline geht, und alles,
-- wenn Teilen ausgeschaltet wird.

SENT = {}
C_ChatInfo.SendAddonMessage = function(_, msg, kind, target)
  SENT[#SENT + 1] = { msg = msg, kind = kind, target = target }
  if kind == "YELL" then return 4 end
  return 0
end
function IsInGuild() return true end
function IsInGroup() return false end
function IsInRaid() return false end
local combat = false
function InCombatLockdown() return combat end
local function step(n) for _ = 1, n or 1 do RunTimers() end end
local function run() step(3000) end

-- 30 eigene Zähmungen: Eine Antwort hat damit 20 Zähmungen
local obs = {}
for i = 1, 30 do obs[i] = ("%d;17;24423;2.0;%d;"):format(1000 + i, 1792400000 + i) end
local db = { ui = { share = true }, obs = obs }
Login(db)
run()
local e = db.shareLog[#db.shareLog]

-- Nachrichten eines Gesprächs an diesen Namen (ohne Rückgruß, #234)
local function whispersTo(name)
  local n = 0
  for _, s in ipairs(SENT) do
    if s.kind == "WHISPER" and s.target == name and s.msg:sub(1, 3) ~= "H1;" then n = n + 1 end
  end
  return n
end

-- 30 Grüße über die Gilde: 30 Gespräche, keines verfällt (früher: Warteschlange voll nach 80 Nachrichten)
SENT = {}
for i = 1, 30 do FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.4.0;3", "GUILD", "Jaeger Nr" .. i) end
ok(e.talks == 30, "30 Gespräche begonnen: " .. e.talks)
ok(e.talksMax >= 29, "bis zu 30 offen: " .. e.talksMax)
run()
local all = true
for i = 1, 30 do if whispersTo("Jaeger Nr" .. i) < 20 then all = false end end
ok(all, "jeder der 30 bekam seine Antwort (mindestens 20 Zähmungen)")
ok(e.talksDone == 30 and e.talksAborted == 0, "30 beendet, keines abgebrochen")
ok(not e.dropped["Warteschlange voll"], "nichts wegen voller Warteschlange verworfen")

-- nacheinander: Erst sind alle Nachrichten an den ersten raus, dann kommt der zweite (die Rückgrüße, #234, gehen
-- als Grüße vorweg und zählen hier nicht)
local order, last = {}, nil
for _, s in ipairs(SENT) do
  if s.kind == "WHISPER" and s.msg:sub(1, 3) ~= "H1;" and s.target ~= last then order[#order + 1] = s.target; last = s.target end
end
ok(#order == 30 and order[1] == "Jaeger Nr1" and order[30] == "Jaeger Nr30", "Gespräche nacheinander, in der Reihenfolge der Grüße")

-- Nachrichten entstehen erst, wenn das Gespräch dran ist: Was nach dem Gruß hinzukommt, ist dabei (mit einem
-- unbekannten Zauber, also eine Abweichung, die in der gemischten Auswahl immer vorne steht, #235)
SENT = {}
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.4.0;3", "GUILD", "Erster Spaeter")
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.4.0;3", "GUILD", "Zweiter Spaeter")
step(3)
table.insert(db.obs, "4242;20;999998;2.0;1792450000;")
NS.ObservationsChanged()
run()
local got
for _, s in ipairs(SENT) do
  if s.target == "Zweiter Spaeter" and s.msg:find("^O1;4242;") then got = true end
end
ok(got, "das zweite Gespräch enthält die Zähmung, die nach dem Gruß dazukam")

-- eigene neue Funde gehen vor: Mitten im Gespräch kommt der Fund als nächste Nachricht
SENT = {}
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.4.0;3", "GUILD", "Dritter Spaeter")
step(5)
local before = #SENT
NS.ShareOwn("5151;20;24423;2.0;1792460000;")
step(1)
ok(SENT[before + 1] and SENT[before + 1].kind == "GUILD" and SENT[before + 1].msg:find("^O1;5151;"), "eigener Fund vor dem Rest des Gesprächs")
run()

-- Kampf pausiert, danach geht es weiter
SENT = {}
combat = true
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.4.0;3", "GUILD", "Vierter Spaeter")
step(50)
ok(#SENT == 0, "im Kampf wird nichts gesendet")
combat = false
run()
ok(whispersTo("Vierter Spaeter") >= 20, "nach dem Kampf kommt die ganze Antwort")

-- offline: nur das Gespräch mit ihm fällt weg, das laufende wie ein wartendes
SENT = {}
local aborted = e.talksAborted
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.4.0;3", "GUILD", "Fuenfter Spaeter")
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.4.0;3", "GUILD", "Sechster Spaeter")
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.4.0;3", "GUILD", "Siebter Spaeter")
step(3)
FireEvent("CHAT_MSG_SYSTEM", "Fuenfter Spaeter has gone offline.")
FireEvent("CHAT_MSG_SYSTEM", "No player named 'Sechster Spaeter' is currently playing.")
local sentFifth = whispersTo("Fuenfter Spaeter")
run()
ok(whispersTo("Fuenfter Spaeter") == sentFifth, "an den Offline-Gegangenen geht nichts mehr")
ok(whispersTo("Sechster Spaeter") == 0, "das wartende Gespräch mit einem Offline-Spieler fällt weg")
ok(whispersTo("Siebter Spaeter") >= 20, "die anderen Gespräche laufen weiter")
ok(e.talksAborted == aborted + 2, "zwei Gespräche abgebrochen gezählt")

-- Teilen aus: alle offenen Gespräche weg
SENT = {}
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.4.0;3", "GUILD", "Achter Spaeter")
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.4.0;3", "GUILD", "Neunter Spaeter")
step(2)
db.ui.share = false
NS.ShareChanged()
db.ui.share = true
local n = #SENT
run()
ok(#SENT == n, "nach dem Ausschalten wird nichts mehr gesendet")
ok(e.talksAborted == aborted + 4, "die beiden Gespräche zählen als abgebrochen")

-- Ein Fehler beim Erzeugen eines Gesprächs hält das Teilen nicht an: das Gespräch fällt aus, das nächste läuft
SENT = {}
local real = NS.ShareClasses
NS.ShareClasses = function() error("kaputt") end
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.4.0;3", "GUILD", "Zehnter Spaeter")
run()
NS.ShareClasses = real
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.4.0;3", "GUILD", "Elfter Spaeter")
run()
ok(whispersTo("Elfter Spaeter") >= 20, "nach einem Fehler läuft das nächste Gespräch")
ok(e.errors.share and e.errors.share.n >= 1, "der Fehler steht im Verlauf")
