-- Forever Hunter Pets · Beobachtungen im Spiel teilen. Addons kommen nicht ins Internet; die Daten
-- wandern als Addon-Nachrichten zwischen Spielern, die gleichzeitig online sind: über Gilde
-- und Gruppe, Antworten auf Grüße per Flüstern. Abschaltbar in den Einstellungen („Beobachtungen teilen“).
--
-- Kein Kanal mehr (#153): Seit dem Start von Forever lehnt der Server Addon-Nachrichten im eigenen Kanal ab
-- („Dieser Vorgang ist in diesem Kanal nicht erlaubt.“), obwohl SendAddonMessage 0 liefert. YELL nimmt der
-- Client gar nicht erst an (Ergebnis 4). Ein Weg zu Spielern außerhalb von Gilde und Gruppe fehlt damit. Weil
-- beides in der Beta ging, prüft das Addon YELL einmal je Sitzung und nutzt es, sobald der Client es wieder nimmt;
-- den Kanal prüft der Selbsttest (#158).
-- Kanal als Treffpunkt (#237): Seit 1.5.0 tritt das Addon ForeverHunterPetsNet bei (Core/Channel.lua), nur um andere mit
-- dem Addon zu finden; gesendet wird darin weiter nie, gegrüßt und getauscht wird per Flüstern.
--
-- Nachrichten (Prefix FHPets, höchstens 255 Byte):
--   O1;npc;stufe;zauberIDs;tempo;zeit;melder   eine Beobachtung, wie in ForeverHunterPetsDB.obs
--   S1;npc;stufe;einstufung;familie;sprache;name;zeit;melder[;tempo]
--                                              eine Sichtung, wie in ForeverHunterPetsDB.sights; gesendet
--                                              nur, was die mitgelieferten Daten nicht kennen
--   F1;npc;uiMapID;zellen;melder               neue eigene Fundort-Zellen (Core/Places.lua), gebündelt
--                                              höchstens alle 5 Minuten, bis zu 100 Zellen
--   L1;familie;zeilen;zeit;melder              ein Stück einer bestätigten Lesung der Wildtierausbildung, je
--                                              Fähigkeit (Core/Readings.lua, #111); zeilen = id:s:tp:stufe,…
--   H1;version;anzahl[;R]                      Gruß nach dem Einloggen und beim Beitritt in eine Gruppe;
--                                              Antwort: ein Gespräch per Flüstern an den, der gegrüßt hat
--                                              (#233), gemischt ausgewählt (#235), ohne was er schon hat
--                                              (#236). R: Rückgruß (#156, Gilde seit #234), nicht erwidert
-- Der Melder ist ein Kürzel aus acht Hexziffern, gerechnet aus dem vollen Namen. Gespeichert werden nie
-- Namen, nur die Kürzel – sie zählen, wie viele verschiedene Charaktere etwas gesehen haben.
--
-- Protokollregel (#12): Im Spiel laufen viele Versionen nebeneinander. Neue Felder kommen deshalb nur hinten
-- an eine Nachricht, und wer ein Feld am Ende nicht kennt, liest die Nachricht trotzdem und übergeht es.
-- Ein neues Kürzel (O2 …) nur, wenn sich ein vorhandenes Feld ändert; ältere Versionen lesen das dann nicht.
local _, ns = ...
local D = ns.Data

local PREFIX = "FHPets"
local OLD_CHANNEL = "FHPetsNet"   -- bis 1.1.0 der Weg zu allen; wird beim Einloggen verlassen (#153)
local INTERVAL = 2.0          -- Sekunden zwischen zwei Nachrichten (Blizzard drosselt bei etwa 1/s)
local MAX_QUEUE = 80
local REPLY_MAX = 20          -- Beobachtungen als Antwort auf einen Gruß
local CELL_REPLY = 10         -- Fundort-Bündel als Antwort auf einen Gruß
local SIGHT_REPLY = 10        -- eigene Sichtungen als Antwort auf einen Gruß (#157); zusammen höchstens 40 Nachrichten
local READING_REPLY = 10      -- Stücke von Lesungen der Wildtierausbildung als Antwort auf einen Gruß (#111)
local PER_SENDER = 200        -- angenommene Beobachtungen je Absender und Sitzung
local MAX_STORED = 5000
local MIN_TIME = 1788220800   -- 01.09.2026: ältere Zeitstempel sind unplausibel
local MAX_REJECTS = 20        -- verschiedene verworfene Nachrichten, roh in ForeverHunterPetsDB.shareRejects
local REPLY_EVERY = 300       -- Sekunden: höchstens eine Antwort auf Grüße aus dem Kanal, und so weit zurück zählen (#52)
local JOIN_DELAY = 5          -- Sekunden nach dem Beitritt in eine Gruppe bis zum Gruß (#156)

-- Zwei Stufen (#233): queue hält fertige Nachrichten, die vorgehen (eigene neue Funde, Grüße, Rückgrüße, Selbsttest),
-- talks die offenen Gespräche, also Antworten auf Grüße. Ein Gespräch merkt sich nur, mit wem; seine Nachrichten
-- entstehen erst, wenn es an der Reihe ist. Gesprochen wird nacheinander, ohne Grenze, nichts verfällt.
local queue, talks, busy = {}, {}, false
-- Zähler dieser Sitzung für /fhp teilen (M4, Plan Veröffentlichung V1): rein lokal, kein zusätzlicher Verkehr.
-- Je Art (O1 Zähmung, S1 Sichtung, F1 Zellen, H1 Gruß): gesendet, empfangen, davon neu gespeichert, und warum
-- verworfen. Dazu je Weg (#153): vom Client angenommen und empfangen, ohne Selbsttest-Nachrichten.
-- Verlauf (#160): Jede Sitzung ist ein Eintrag in ForeverHunterPetsDB.shareLog, die letzten LOG_MAX über alle
-- Charaktere (bis dahin lag nur die laufende Sitzung in shareStats). So lässt sich nach einem Release nachsehen, ob
-- Rückgruß und Suche ankommen. Ohne Namen: nur Kürzel, Zahlen, Versionen, Gründe. Felder in newStats().
local KINDS = { "O1", "S1", "F1", "L1", "H1" }
local LOG_MAX = 30
local HIT_WINDOW = 120        -- Sekunden: Antwortet ein per Suche Gegrüßter so bald, ist das ein Treffer (#160)
local function newStats()
  return {
    at = time and time() or 0, last = nil, v = ns.version, rep = nil, yell = "ungeprüft",
    sent = {}, recv = {}, new = {}, dropped = {}, sentWay = {}, recvWay = {}, lastIn = nil, replied = 0, skipped = 0,
    groupGreets = 0, backSent = 0, backRecv = 0, whisperGreets = 0,      -- Gruß (#156): Beitritt, Rückgruß, geflüstert ohne R
    searches = 0, whoLists = 0, searchGreeted = 0, hits = 0,           -- Suche (#154) und Treffer
    knownGreeted = 0,                                                    -- davon Bekannte, ohne Obergrenze (#166)
    versions = {}, senders = {}, errors = {}, queueMax = 0, throttled = 0,
    talks = 0, talksDone = 0, talksAborted = 0, talksMax = 0,         -- Gespräche (#233): begonnen, beendet, abgebrochen
    picked = {},                                                         -- gesendete Zähmungen je Gruppe (#235): dev, own, foreign, sure
    memSkipped = 0,                                                      -- übersprungen, weil der Partner es schon hat (#236)
    newWay = {},                                                         -- je Weg neu gespeichert (#232)
    chan = nil, chanAfter = nil, chanPw = 0,                             -- Kanal (#239, Core/Channel.lua): Platz oder Grund,
                                                                         -- Sekunden bis zum Beitritt, Passwort entfernt
    chanPresent = 0, chanGreeted = 0, chanGuild = 0, chanSeen = 0,       -- Grüßen im Kanal (#240): Anwesende, gegrüßt, Gilde
    chanAnswered = 0, chanSkipped = 0, chanExpired = 0,                  -- ausgelassen, später beigetreten, beantwortet,
                                                                         -- über der Grenze, verfallen
  }
end
local stats = newStats()
function ns.ShareStats() return stats end   -- für Core/Channel.lua (#239)
local function count(t, k, n) t[k] = (t[k] or 0) + (n or 1) end
-- nur für die Sitzung: wer per Suche gegrüßt wurde (Zeit), wessen Version und welche Absender je Weg schon zählen
local searchedAt, versionOf, senderSeen = {}, {}, {}
local function active() stats.last = time and time() or 0 end
-- greeted: wem schon geantwortet wurde; greetedOut: wem schon ein eigener Gruß geflüstert wurde (#156). Beide je
-- Name (plain), nur für die Sitzung, keine Namen in den SavedVariables.
local perSender, greeted, greetedOut = {}, {}, {}
local selfName, selfRep
local registered = false

-- ---- Melder-Kürzel ----
local function hash(s)
  local h = 5381
  for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
  return ("%08x"):format(h)
end
ns.ReporterHash = hash

local function me()
  if selfName then return selfName, selfRep end
  local ok, name, realm = pcall(UnitFullName, "player")
  name, realm = ok and ns.clean(name), ok and ns.clean(realm)
  if type(name) ~= "string" then return nil end
  if type(realm) ~= "string" or realm == "" then
    local ok2, r = pcall(GetNormalizedRealmName)
    realm = ok2 and ns.clean(r) or ""
  end
  selfName = name .. "-" .. realm
  selfRep = hash(selfName)
  return selfName, selfRep
end

-- Kürzel eines Absenders, wie me() es für sich rechnet: „Vorname Nachname“ → „Vorname-Nachname“
local function senderRep(sender)
  return hash((sender:gsub(" ", "-")))
end

-- ---- Herkunft fremder Kürzel (#15) ----
-- Das Kürzel steht in der Nachricht und ist nicht an den Absender gebunden (Weitergereichtes trägt das des
-- ursprünglichen Melders). Deshalb merkt sich das Addon je fremdem Kürzel, über welche Absender es kam:
-- ForeverHunterPetsDB.via[melder] = „abs1abs2…“ (Kürzel der Absender, keine Namen). Kommt eine Meldung direkt,
-- ist der Absender das Kürzel selbst. Mehr als VIA_MAX Absender braucht die Regel nicht.
-- Regel: Fremde Melder zählen für „ab 3 Meldern“ nur, wenn sie zusammen über mindestens zwei verschiedene
-- Absender kamen – ein einzelner Absender genügt nie. Kürzel, die schon vor diesem Stand gespeichert waren,
-- stehen einmalig in ForeverHunterPetsDB.viaLegacy und gelten als „Herkunft unbekannt“: Sie zählen wie bisher.
-- Jedes andere Kürzel ohne Angabe zählt nicht, auch wenn via voll ist (#60). Dieselbe Regel steht in
-- tools/build-data.mjs.
local VIA_MAX, VIA_REPS, VIA_PRUNE = 4, 5000, 600
local viaCount, viaOf   -- Zahl der Kürzel in der Tabelle viaOf
local prunedAt

-- via voll (#61): Kürzel entfernen, die in keinem Speicher mehr vorkommen (verdrängt), höchstens alle VIA_PRUNE s.
-- Dasselbe für viaLegacy. Was danach keinen Platz findet, bleibt ohne Herkunft und zählt nicht (#60).
local function pruneVia(via)
  local now = GetTime()
  if prunedAt and now - prunedAt < VIA_PRUNE then return end
  prunedAt = now
  local present = {}
  for _, s in ipairs(ns.db.obs or {}) do
    local o = ns.ParseObservation(s)
    if o then present[o.rep] = true end
  end
  for _, s in ipairs(ns.db.sights or {}) do
    local o = ns.ParseSighting(s)
    if o then present[o.rep] = true end
  end
  if ns.ForeignReadings then
    local _, reps = ns.ForeignReadings()   -- Melder fremder Lesungen (#111)
    for rep in pairs(reps) do present[rep] = true end
  end
  for _, maps in pairs(ns.db.locIn or {}) do
    for _, byRep in pairs(maps) do
      for rep in pairs(byRep) do present[rep] = true end
    end
  end
  viaCount = 0
  for rep in pairs(via) do
    if present[rep] then viaCount = viaCount + 1 else via[rep] = nil end
  end
  for rep in pairs(type(ns.db.viaLegacy) == "table" and ns.db.viaLegacy or {}) do
    if not present[rep] then ns.db.viaLegacy[rep] = nil end
  end
end

local function noteVia(rep, sender)
  if type(rep) ~= "string" or not rep:find("^%x%x%x%x%x%x%x%x$") then return end
  local via = ns.db.via
  if type(via) ~= "table" then via = {}; ns.db.via = via end
  local have = via[rep]
  if type(have) ~= "string" then
    if viaOf ~= via then
      viaOf, viaCount = via, 0
      for _ in pairs(via) do viaCount = viaCount + 1 end
    end
    if viaCount >= VIA_REPS then pruneVia(via) end
    if viaCount >= VIA_REPS then return end
    have = ""
    viaCount = viaCount + 1
  end
  if #have >= VIA_MAX * 8 then return end
  local from = senderRep(sender)
  for i = 1, #have - 7, 8 do
    if have:sub(i, i + 7) == from then return end
  end
  via[rep] = have .. from
end

-- Kamen diese fremden Kürzel ({ [Kürzel] = true }) über mindestens zwei verschiedene Absender – oder ist bei
-- einem die Herkunft unbekannt (viaLegacy)? Dann zählen sie für die Schwelle. Kürzel ohne Angabe tragen nichts
-- bei; im Zweifel (kaputter Speicher) zählen sie nicht (#60).
function ns.ViaDistinct(reps)
  local via = ns.db and ns.db.via
  local legacy = ns.db and ns.db.viaLegacy
  if type(via) ~= "table" then via = {} end
  if type(legacy) ~= "table" then legacy = {} end
  local first
  for rep in pairs(reps) do
    if legacy[rep] then return true end
    local have = via[rep]
    if type(have) ~= "string" then have = "" end
    for i = 1, #have - 7, 8 do
      local from = have:sub(i, i + 7)
      if not first then first = from elseif from ~= first then return true end
    end
  end
  return false
end

-- Kürzel des eingeloggten Charakters; eigene Beobachtungen tragen es von Anfang an
function ns.MyRep()
  local _, rep = me()
  return rep
end

-- Die Kürzel aller eigenen Charaktere merkt sich das Konto (ForeverHunterPetsDB.myReps): Beobachtungen
-- damit sind eigene, auch wenn sie später über andere Spieler zurückkommen. Ältere eigene Einträge ohne
-- Kürzel (bis zum Teilen im Spiel) bekommen das des Charakters, mit dem man sich einloggt.
local function claimOwn()
  local rep = ns.MyRep()
  if not (rep and ns.db) then return end
  ns.db.myReps = ns.db.myReps or {}
  ns.db.myReps[rep] = true
  local changed = false
  for i, s in ipairs(ns.db.obs or {}) do
    if type(s) == "string" and s:sub(-1) == ";" then ns.db.obs[i] = s .. rep; changed = true end
  end
  if changed then ns.ObservationsChanged() end
end

-- Einmalig (#60): Fremde Kürzel, die schon gespeichert sind, aber keine Herkunft haben, stammen von vor #15 und
-- kommen nach viaLegacy. Danach gibt es die Tabelle, auch leer, und die Markierung läuft nie wieder.
local function markLegacy()
  if not ns.db or type(ns.db.viaLegacy) == "table" then return end
  local via = type(ns.db.via) == "table" and ns.db.via or {}
  local mine = ns.db.myReps or {}
  local legacy = {}
  local function note(rep)
    if type(rep) == "string" and #rep == 8 and not mine[rep] and via[rep] == nil then legacy[rep] = true end
  end
  for _, s in ipairs(ns.db.obs or {}) do
    local o = ns.ParseObservation(s)
    if o and not o.own then note(o.rep) end
  end
  for _, s in ipairs(ns.db.sights or {}) do
    local o = ns.ParseSighting and ns.ParseSighting(s)
    if o and not o.own then note(o.rep) end
  end
  for _, maps in pairs(ns.db.locIn or {}) do
    for _, byRep in pairs(type(maps) == "table" and maps or {}) do
      for rep in pairs(type(byRep) == "table" and byRep or {}) do note(rep) end
    end
  end
  ns.db.viaLegacy = legacy
end

local function enabled()
  return ns.db and ns.db.ui and ns.db.ui.share and true or false
end
-- In Kampf und Instanz bleibt alles liegen (ns.Quiet): geheime Werte, und Addon-Nachrichten sind dort gesperrt

-- ---- Senden mit Drosselung ----
local function oldChannelIndex()
  if not GetChannelName then return nil end
  local ok, id = pcall(GetChannelName, OLD_CHANNEL)
  id = ok and tonumber(ns.clean(id)) or 0
  return id > 0 and id or nil
end

local R = (Enum and Enum.SendAddonMessageResult) or {}
local THROTTLED = { [R.AddonMessageThrottle or 3] = true, [R.ChannelThrottle or 8] = true }

-- Liefert, ob die Nachricht erledigt ist (gesendet oder verworfen), was der Client sagte und ob er sie annahm
-- (0 = Erfolg; ältere Clients lieferten true)
local function sendNow(msg, kind, target)
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return true, "keine SendAddonMessage" end
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, kind, target)
  if not ok then return true, "Fehler: " .. tostring(res) end   -- verwerfen, nicht endlos wiederholen
  res = ns.clean(res)
  if type(res) == "number" and THROTTLED[res] then return false, "gedrosselt (" .. res .. ")" end
  return true, "Ergebnis " .. tostring(res), res == 0 or res == true or res == (R.Success or 0)
end

-- Ziel → GetTime() des letzten Flüsterns, für den Chat-Filter unten (#28). Abgesichert: Wirft etwas in pump, plant
-- es sich nicht neu ein, und die Warteschlange stünde für die ganze Sitzung – das Teilen darf daran nie hängen.
local whispered = {}
local function noteWhisper(target)
  whispered[target] = GetTime()
end

-- Nachrichten eines Gesprächs { target, key, theirs } erzeugen, wenn es an der Reihe ist: Liste von { msg, kind,
-- target, onSent }. Gesetzt im Abschnitt Antwort weiter unten.
local buildTalk

-- Nächste Nachricht aus den offenen Gesprächen (#233): das vorderste, bis es leer ist, dann das nächste
local function talkItem()
  while talks[1] do
    local t = talks[1]
    -- abgesichert: Ein Fehler beim Erzeugen darf pump nie anhalten, sonst stünde das Teilen für die ganze Sitzung
    if not t.msgs then
      local ok, msgs = pcall(buildTalk, t)
      if not ok and ns.NoteError then pcall(ns.NoteError, "share", msgs) end
      t.msgs, t.i = ok and type(msgs) == "table" and msgs or {}, 1
    end
    local item = t.msgs[t.i]
    if item then return item, t end
    table.remove(talks, 1)
    stats.talksDone = stats.talksDone + 1
  end
  return nil
end

local pump
pump = function()
  if #queue == 0 and #talks == 0 then busy = false; return end
  busy = true
  if enabled() and not ns.Quiet() then
    -- eigenes zuerst (#52): erst die Warteschlange, dann die Gespräche
    local item, talk = queue[1], nil
    if not item then item, talk = talkItem() end
    if item then
      local done, what, accepted = sendNow(item.msg, item.kind, item.target)
      if item.kind == "WHISPER" and item.target then pcall(noteWhisper, item.target) end
      if item.onSent then item.onSent(what, accepted, done) end
      if done and what:find("^Ergebnis") then count(stats.sent, item.msg:sub(1, 2)); active() end
      if not done then stats.throttled = stats.throttled + 1 end
      if item.msg:sub(1, 3) ~= "T1;" then
        if accepted then count(stats.sentWay, item.kind)
        elseif done then count(stats.dropped, item.kind .. " vom Client abgelehnt (" .. what .. ")") end
      end
      if done then
        if talk then talk.i = talk.i + 1 else table.remove(queue, 1) end
      end
    end
  end
  ns.After(INTERVAL, pump)
end

-- Fertige Nachrichten, die vorgehen. Antworten auf Grüße laufen als Gespräch (startTalk), deshalb wird die Schlange
-- nur bei sehr vielen eigenen Funden voll; was dann nicht hineinpasst, zählt als „Warteschlange voll“ (/fhp teilen).
local function enqueue(msg, kind, target, onSent)
  if #msg > 250 then return end
  if #queue >= MAX_QUEUE then count(stats.dropped, "Warteschlange voll"); return end
  queue[#queue + 1] = { msg = msg, kind = kind, target = target, onSent = onSent }
  if #queue > stats.queueMax then stats.queueMax = #queue end
  if not busy then pump() end
end

-- Ein Gespräch hinten anhängen (#233): key ist der Name ohne Leerzeichen (plain), target der zum Anflüstern, theirs
-- das Kürzel des Partners; chan: das Gespräch kam über den Kanal (#240), Ausschalten bricht es ab
local function startTalk(key, target, theirs, chan)
  talks[#talks + 1] = { key = key, target = target, theirs = theirs, chan = chan }
  stats.talks = stats.talks + 1
  if #talks > stats.talksMax then stats.talksMax = #talks end
  if not busy then pump() end
end

-- YELL je Sitzung (#158): Seit dem Start von Forever lehnt der Client YELL ab (Ergebnis 4, #153); in der Beta ging
-- es. Der Gruß beim Einloggen geht deshalb einmal je Sitzung zusätzlich per YELL. Nimmt der Client ihn an, ist YELL
-- für die Sitzung offen, und broadcast() sendet auch dorthin; sonst bleibt es aus. Kosten: eine unsichtbare
-- Nachricht je Sitzung. yell: nil ungeprüft, "probe" unterwegs, true an, false aus (yellWhy: was der Client sagte).
local yell, yellWhy
local function noteYell(what, accepted, done)
  if not done then return end   -- gedrosselt: es wird wiederholt
  if accepted then yell, yellWhy = true, nil else yell, yellWhy = false, what end
  stats.yell = yell and "an" or ("aus (" .. tostring(yellWhy) .. ")")
end

-- an alle Wege, die gerade offen sind (ohne Kanal, der ist gesperrt, #153; YELL nur, wenn der Client es nimmt)
local function broadcast(msg)
  if IsInGuild and ns.clean(IsInGuild()) then enqueue(msg, "GUILD") end
  if IsInRaid and ns.clean(IsInRaid()) then enqueue(msg, "RAID")
  elseif IsInGroup and ns.clean(IsInGroup()) then enqueue(msg, "PARTY") end
  if yell == true then enqueue(msg, "YELL") end
end

-- eigene Beobachtungen tragen beim Versand das eigene Kürzel, fremde behalten ihres
local function outgoing(s)
  if type(s) ~= "string" then return nil end
  if s:sub(-1) == ";" then
    local _, rep = me()
    if not rep then return nil end
    return "O1;" .. s .. rep
  end
  return "O1;" .. s
end

function ns.ShareOwn(s)
  if not enabled() then return end
  local msg = outgoing(s)
  if msg then broadcast(msg) end
end

-- ---- Empfangen und prüfen ----
local MAX_SPELLS = 20   -- Zauber-IDs je Zähmung; ein Pet-Zauberbuch hat weit weniger

-- Nur, was eine echte Zähmung ergeben kann: Stufe 1–63, plausible Zauber-IDs, plausibles Tempo und
-- eine Zeit zwischen September 2026 und morgen. Liefert sonst false und den Grund – je Prüfung ein eigener,
-- damit /fhp teilen zeigt, was zuschlägt (#12: eigene Zähmungen, die andere zurückschicken, liefen als „ungültig“).
-- Zauber, die hier noch keine Fähigkeit kennt, werden angenommen (#114, bis 0.12.0-beta verworfen): Gerade höhere
-- Ränge und neue Fähigkeiten fehlen in den Daten. Sie werden gespeichert und weitergereicht, widerlegen aber
-- nichts (ns.HasUnknownSpell in Core/Observe.lua).
local function valid(s)
  local o = ns.ParseObservation(s)
  if not o then return false, "unlesbar" end
  local _, rep = me()
  if o.own or o.rep == rep then return false, "eigene" end   -- eigene, auch von Twinks, zurückgeschickt
  if #o.rep ~= 8 then return false, "Melder" end
  if o.level < 1 or o.level > 63 or o.npc < 1 or o.npc > 9999999 then return false, "Stufe oder NPC" end
  local n = 0
  for id in pairs(o.spells) do
    n = n + 1
    if id < 1 or id > 9999999 or n > MAX_SPELLS then return false, "Zauber unplausibel" end
  end
  if o.speed and (o.speed < 0.5 or o.speed > 4) then return false, "Tempo" end
  local now = time and time() or 0
  if not o.time or o.time < MIN_TIME or (now > 0 and o.time > now + 86400) then return false, "Zeit unplausibel" end
  return true, nil, o
end

-- Liefern, ob neu gespeichert, sonst den Grund, und als drittes das Kürzel des Melders, sobald die Meldung
-- gültig ist (für die Herkunft, #15)
local function receiveObservation(body, sender)
  local s = body:sub(4)                    -- ohne „O1;“
  local ok, why, o = valid(s)
  if not ok then return false, why end
  perSender[sender] = (perSender[sender] or 0) + 1
  if perSender[sender] > PER_SENDER then return false, "Obergrenze je Absender" end
  -- voll: die ältesten fremden verdrängen, ein Zwanzigstel auf einmal (#61); nur ohne fremde bleibt es voll
  if ns.ObservationCount() >= MAX_STORED and ns.DropOldObservations(MAX_STORED / 20) == 0 then return false, "Speicher voll" end
  if not ns.AddObservation(s) then return false, "schon bekannt", o.rep end
  ns.receivedNew = (ns.receivedNew or 0) + 1
  if not ns.refreshPending then
    ns.refreshPending = true
    ns.After(5, function()
      ns.refreshPending = false
      ns.ObservationsChanged()
    end)
  end
  return true, nil, o.rep
end

-- ---- Fundort-Zellen (Core/Places.lua) ----
function ns.ShareCells(npc, map, cells)
  local _, rep = me()
  if enabled() and rep then broadcast(("F1;%d;%d;%s;%s"):format(npc, map, cells, rep)) end
end

-- Nur gültige Zellen bekannter Form, höchstens ein Bündel je Nachricht und PER_SENDER Nachrichten
local cellsPerSender = {}
local function receiveCells(body, sender)
  local _, myRep = me()
  local npc, map, cells, rep, rest = body:match("^F1;(%d+);(%d+);([%w]+);(%x+)(.*)$")
  npc, map = tonumber(npc), tonumber(map)
  if not (npc and map and rep) or (rest ~= "" and rest:sub(1, 1) ~= ";") then return false, "unlesbar" end
  if rep == myRep or (ns.db and ns.db.myReps and ns.db.myReps[rep]) then return false, "eigene" end
  if #rep ~= 8 then return false, "Melder" end
  if npc < 1 or npc > 9999999 or map < 1 or map > 100000 or #cells > ns.CELL_BUNDLE * 2 then return false, "Karte oder Größe" end
  if not ns.ValidCells(cells) then return false, "Zellen" end
  if ns.Blocked(npc, map) then return false, "nicht zähmbar" end   -- ältere Versionen anderer Spieler (#90)
  cellsPerSender[sender] = (cellsPerSender[sender] or 0) + 1
  if cellsPerSender[sender] > PER_SENDER then return false, "Obergrenze je Absender" end
  if (ns.AddCells(npc, map, cells, rep) or 0) == 0 then return false, "schon bekannt", rep end
  return true, nil, rep
end

-- ---- Sichtungen (Core/Sightings.lua) ----
-- ---- Lesungen der Wildtierausbildung (Core/Readings.lua, #111) ----
function ns.ShareReading(s)
  if enabled() and type(s) == "string" then broadcast("L1;" .. s) end
end

local readingsPerSender = {}
local function receiveReading(body, sender)
  readingsPerSender[sender] = (readingsPerSender[sender] or 0) + 1
  if readingsPerSender[sender] > PER_SENDER then return false, "Obergrenze je Absender" end
  if not ns.ReceiveReading then return false, "unlesbar" end
  return ns.ReceiveReading(body:sub(4))   -- ohne „L1;“
end

function ns.ShareSighting(s)
  if enabled() and type(s) == "string" then broadcast("S1;" .. s) end
end

-- Nur, was ein Anvisieren ergeben kann: Stufe 1–63, Einstufung 0–4, eine Familie, eine bekannte
-- Client-Sprache, ein Name ohne Steuerzeichen und eine plausible Zeit
local sightPerSender = {}
local function receiveSighting(body, sender)
  local _, rep = me()
  local s = body:sub(4)                    -- ohne „S1;“
  local o = ns.ParseSighting(s)
  if not o then return false, "unlesbar" end
  if o.own or (rep and o.rep == rep) then return false, "eigene" end
  if #o.rep ~= 8 then return false, "Melder" end
  if o.level < 1 or o.level > 63 or o.cls > 4 or o.fam < 1 or o.fam > 1000 or o.npc > 9999999 then return false, "Stufe oder Werte" end
  if not ns.LOCALES[o.lang] or #o.name > 60 or o.name:find("%c") then return false, "Sprache oder Name" end
  if o.speed and (o.speed < 0.5 or o.speed > 5) then return false, "Tempo" end
  if ns.DEMON_FAMILY[o.fam] then return false, "keine Jäger-Familie" end   -- Dämonen älterer Versionen (#80)
  if ns.BlockedSighting(o.npc, o.level) then return false, "nicht zähmbar" end   -- Begleiter von NPCs (#90)
  local now = time and time() or 0
  if not o.time or o.time < MIN_TIME or (now > 0 and o.time > now + 86400) then return false, "Zeit unplausibel" end
  sightPerSender[sender] = (sightPerSender[sender] or 0) + 1
  if sightPerSender[sender] > PER_SENDER then return false, "Obergrenze je Absender" end
  if not ns.AddSighting(s) then return false, "schon bekannt", o.rep end
  return true, nil, o.rep
end

-- Auf einen Gruß eine Antwort per Flüstern, als offenes Gespräch (#233): bis zu REPLY_MAX Zähmungen, gemischt nach
-- pickTames (#235), dazu bis zu CELL_REPLY eigene Fundort-Bündel, READING_REPLY Stücke von Lesungen und SIGHT_REPLY
-- eigene Sichtungen (#157), jeweils zufällig gemischt. Weitergeleitet wird nichts Fremdes außer Zähmungen und
-- Lesungen, und nichts, was der Grüßende selbst gemeldet hat (#12). Sein Kürzel kommt aus dem Namen wie in me():
-- „Vorname Nachname“ → „Vorname-Nachname“. Twinks tragen ein anderes Kürzel, deren Zähmungen, Zellen und Sichtungen
-- gehen weiter mit.
--
-- Damit die Antworten nicht mit der Zahl der Spieler wachsen (#52), gilt für Grüße aus dem Kanal (Gilde und Gruppe
-- immer): höchstens eine Antwort je REPLY_EVERY Sekunden, und auch dann nur mit Wahrscheinlichkeit 1/n, n = Zahl
-- der Grüße aus dem Kanal in den letzten REPLY_EVERY Sekunden. So antworten im Schnitt etwa gleich viele Spieler,
-- egal wie viele online sind. Wer nicht antwortet, verbraucht kein Budget und merkt sich den Grüßenden nicht.
-- Seit #153 kommt über den Kanal nichts mehr an; die Bremse gilt auch für Grüße per YELL, sobald das wieder geht (#158).
local heardAt, lastReply = {}, nil   -- GetTime() der gehörten Grüße aus dem Kanal und der letzten Antwort darauf
local function noteGreeting()
  local now = GetTime()
  for i = #heardAt, 1, -1 do
    if now - heardAt[i] > REPLY_EVERY then table.remove(heardAt, i) end
  end
  heardAt[#heardAt + 1] = now
end

local function mayReply()
  local now = GetTime()
  if lastReply and now - lastReply < REPLY_EVERY then return false end
  if math.random() >= 1 / #heardAt then return false end
  lastReply = now
  return true
end

-- ---- Gedächtnis je Partner (#236) ----
-- Was ein Partner schon bekommen hat, kommt nicht noch einmal. ForeverHunterPetsDB.partners[Kürzel] = { s = erster
-- Kontakt, t = letzter Kontakt, h = Prüfsummen } (Zeit in Sekunden seit 1970). Schlüssel ist das Kürzel des Partners
-- wie bei den Meldern, h die Prüfsummen der Nachrichten, die der Client angenommen hat, je 8 Hexziffern aneinander
-- (dieselbe Rechnung wie die Kürzel). Keine Namen, keine Inhalte. Grenzen: PARTNER_MAX Partner (fällt der mit dem
-- ältesten letzten Kontakt heraus), PARTNER_SUMS Prüfsummen je Partner (die ältesten zuerst), zusammen unter rund
-- 2 MB. Nach PARTNER_DAYS Tagen ab dem ersten Kontakt wird ein Partner vergessen und bekommt alles noch einmal; das
-- gleicht Verlorenes und Neuinstallationen aus. Ab dem ersten, nicht dem letzten Kontakt, sonst würde ein Partner,
-- mit dem man oft spielt, nie zurückgesetzt.
local PARTNER_MAX, PARTNER_SUMS, PARTNER_DAYS = 500, 500, 30
local function clock() return time and time() or 0 end

local function partnerStore()
  if not ns.db then return {} end
  if type(ns.db.partners) ~= "table" then ns.db.partners = {} end
  return ns.db.partners
end

local function expired(e, now)
  return type(e) ~= "table" or type(e.s) ~= "number" or type(e.t) ~= "number" or type(e.h) ~= "string"
    or now - e.s > PARTNER_DAYS * 86400
end

-- Eintrag eines Partners; abgelaufene und kaputte fallen weg. create: neu anlegen, wenn es keinen gibt
local function partnerOf(rep, create)
  local store, now = partnerStore(), clock()
  local e = store[rep]
  if e ~= nil and expired(e, now) then store[rep], e = nil, nil end
  if e or not create then return e end
  local n, oldest = 0, nil
  for r, x in pairs(store) do
    n = n + 1
    if not oldest or (tonumber(x.t) or 0) < (tonumber(store[oldest].t) or 0) then oldest = r end
  end
  if n >= PARTNER_MAX and oldest then store[oldest] = nil end
  e = { s = now, t = now, h = "" }
  store[rep] = e
  return e
end

-- Prüfsummen, die ein Partner schon hat: { [Prüfsumme] = true }
local function remembered(rep)
  local have, e = {}, partnerOf(rep)
  if e then
    for i = 1, #e.h - 7, 8 do have[e.h:sub(i, i + 7)] = true end
  end
  return have
end

local function remember(rep, msg)
  local e = partnerOf(rep, true)
  e.h = e.h .. hash(msg)
  if #e.h > PARTNER_SUMS * 8 then e.h = e.h:sub(-PARTNER_SUMS * 8) end
  e.t = clock()
end

-- beim Einloggen: Abgelaufenes und Kaputtes wegräumen
local function prunePartners()
  local store, now = partnerStore(), clock()
  for rep, e in pairs(store) do
    if type(rep) ~= "string" or expired(e, now) then store[rep] = nil end
  end
end

-- Zähmungen für eine Antwort (#235): REPLY_MAX Plätze, in dieser Reihenfolge und innerhalb jeder Gruppe zufällig
-- gemischt: Abweichungen von den Stammdaten (eigene wie fremde), eigene noch nicht sicher belegte, fremde noch nicht
-- sicher belegte. Sicher Belegtes (ns.ShareClasses) bekommt höchstens SURE_REPLY Plätze, die frischesten zuerst;
-- aufgefüllt wird damit nicht, was so in den Stammdaten steht, hat der Partner schon. Nichts, was der Partner selbst
-- gemeldet hat (theirs), und nichts, was er laut Gedächtnis schon hat (have, #236); das fällt weg, bevor die Plätze
-- vergeben werden. Weitergereichtes behält das Kürzel des Melders (outgoing). Liefert die fertigen Nachrichten.
local SURE_REPLY = 2
local function pickTames(theirs, have)
  local groups = { dev = {}, own = {}, foreign = {}, sure = {} }
  for _, c in ipairs(ns.ShareClasses and ns.ShareClasses() or {}) do
    if c.o.own or c.o.rep ~= theirs then
      local g = c.class == "dev" and "dev" or c.class == "sure" and "sure" or c.o.own and "own" or "foreign"
      groups[g][#groups[g] + 1] = c
    end
  end
  table.sort(groups.sure, function(x, y) return (x.o.time or 0) > (y.o.time or 0) end)
  local out = {}
  local function take(list, max, g)
    for _, c in ipairs(list) do
      if #out >= max then return end
      local msg = outgoing(c.s)
      if msg and have[hash(msg)] then
        stats.memSkipped = stats.memSkipped + 1
      elseif msg then
        out[#out + 1] = msg; count(stats.picked, g)
      end
    end
  end
  local sure = math.min(SURE_REPLY, #groups.sure)
  for _, g in ipairs({ "dev", "own", "foreign" }) do take(ns.Shuffle(groups[g]), REPLY_MAX - sure, g) end
  take(groups.sure, #out + sure, "sure")
  return out
end

-- Die Nachrichten eines Gesprächs, erzeugt erst, wenn es an der Reihe ist (#233)
buildTalk = function(t)
  local out, target, theirs = {}, t.target, t.theirs
  local have = remembered(theirs)
  -- als geschickt gilt, was der Client angenommen hat (#236); Grüße kommen nicht ins Gedächtnis
  local function sent(msg)
    return function(_, accepted) if accepted then pcall(remember, theirs, msg) end end
  end
  local function add(msg) out[#out + 1] = { msg = msg, kind = "WHISPER", target = target, onSent = sent(msg) } end
  -- Fundorte, Lesungen, Sichtungen: alle, die in Frage kommen, gemischt; was der Partner hat, fällt vor dem Abzählen weg
  local function addNew(list, max, fmt)
    local n = 0
    for _, x in ipairs(list) do
      if n >= max then return end
      local msg = fmt(x)
      if have[hash(msg)] then stats.memSkipped = stats.memSkipped + 1 else add(msg); n = n + 1 end
    end
  end
  local ALL = 100000
  local _, rep = me()
  if rep and ns.OwnCellBundles then
    addNew(ns.OwnCellBundles(ALL), CELL_REPLY, function(b) return ("F1;%d;%d;%s;%s"):format(b.npc, b.map, b.cells, rep) end)
  end
  for _, msg in ipairs(pickTames(theirs, have)) do add(msg) end
  -- Stücke von Lesungen der Wildtierausbildung (#111): eigene zuerst, dann fremde, nicht die des Grüßenden
  addNew(ns.ReadingsToShare and ns.ReadingsToShare(ALL, theirs) or {}, READING_REPLY, function(x) return "L1;" .. x end)
  -- eigene Sichtungen, die die Daten nicht kennen, auch von Twinks (#157)
  addNew(ns.OwnSightingsToShare and ns.OwnSightingsToShare(ALL) or {}, SIGHT_REPLY, function(x) return "S1;" .. x end)
  return out
end

local function reply(sender, target, open, chan)
  if open then noteGreeting() end
  if greeted[sender] then return end
  if open and not mayReply() then stats.skipped = stats.skipped + 1; return end
  greeted[sender] = true
  stats.replied = stats.replied + 1
  target = target or sender
  startTalk(sender, target, hash((target:gsub(" ", "-"))), chan)
end

-- ---- Gruß ----
local function greeting(back)
  local msg = ("H1;%s;%d"):format((tostring(ns.version):gsub(";", "")), ns.ObservationCount())
  return back and msg .. ";R" or msg
end

-- Rückgruß (#156): Ein Gruß holt nur die Daten der anderen zum Grüßenden. Damit auch er seine teilt, flüstert ihm
-- das Addon einmal je Sitzung den eigenen Gruß zurück, und er antwortet darauf wie auf jeden Gruß. Auf Grüße über
-- Gilde (#234), Gruppe, Schlachtzug und Flüstern, überall gleich. In der Gilde fehlte er bis 1.4.0, weil die Antworten
-- die Warteschlange gesprengt hätten; seit den offenen Gesprächen (#233) verfällt nichts mehr. Auf einen Rückgruß (R)
-- und an jemanden, dem schon ein Gruß geflüstert wurde, wird nicht zurückgegrüßt; so endet jeder Austausch nach
-- höchstens zwei Grüßen. Ältere Versionen antworten, grüßen in der Gilde aber nicht zurück.
local GREET_BACK = { GUILD = true, PARTY = true, RAID = true, WHISPER = true }
local function greetBack(key, target, kind, text)
  if not GREET_BACK[kind] or greetedOut[key] or text:find("^H1;[^;]*;[^;]*;R") then return end
  greetedOut[key] = true
  stats.backSent = stats.backSent + 1
  enqueue(greeting(true), "WHISPER", target)
end

-- ---- Selbsttest (/fhp teilen test): ohne zweiten Spieler den echten Weg prüfen ----
-- Schickt über jeden offenen Weg eine Testnachricht „T1;kennung;weg;beobachtung“ an sich selbst. Der Client
-- gibt eigene Addon-Nachrichten in der Regel zurück; ankommen heißt: Warteschlange, Drosselung, Weg
-- und Empfang funktionieren. Die Beobachtung darin wird wie eine fremde geprüft, aber nicht gespeichert.
local test
-- Alles landet auch in ForeverHunterPetsDB.probe, damit es nach /reload aus der Datei lesbar ist
local function testOut(text)
  if test then test.log[#test.log + 1] = text end
  ns.Print(text)
end

local function testDone()
  if not test then return end
  local reg = "?"
  if C_ChatInfo and C_ChatInfo.IsAddonMessagePrefixRegistered then
    local ok, r = pcall(C_ChatInfo.IsAddonMessagePrefixRegistered, PREFIX)
    reg = ok and tostring(ns.clean(r)) or "Fehler"
  end
  -- Kürzel statt Namen (#68): In der SavedVariables-Datei steht kein Spielername, auch nicht der eigene
  testOut(("Selbsttest: Prefix %s registriert: %s · eigenes Kürzel %s · Addon-Nachrichten mit unserem Prefix empfangen: %d")
    :format(PREFIX, reg, tostring(select(2, me())), #test.heard))
  for _, h in ipairs(test.heard) do testOut("  empfangen: " .. h) end
  for _, w in ipairs(test.ways) do
    local r = test.back[w]
    local sent = test.sent[w] and ("gesendet, " .. test.sent[w])
      or test.why[w] or "nicht gesendet (Warteschlange, Kampf oder Instanz?)"
    if r then
      testOut(("Selbsttest %s: %s, zurück nach %.1f s, Prüfung %s"):format(w, sent, r.after, r.ok and "bestanden" or "NICHT bestanden"))
    else
      testOut(("Selbsttest %s: %s, nicht zurückgekommen"):format(w, sent))
    end
  end
  if test.channel then
    local n = test.channel.notices
    testOut("Selbsttest Kanal, Meldungen des Servers: " .. (#n > 0 and table.concat(n, ", ") or "keine"))
    if LeaveChannelByName then pcall(LeaveChannelByName, OLD_CHANNEL) end
  end
  ns.SaveProbe(test.log)
  test = nil
end

-- Kanal im Selbsttest (#158): Ob der Server Addon-Nachrichten im Kanal wieder durchlässt, zeigt nur das Echo oder
-- eine Meldung des Servers, und dafür muss man im Kanal sein. Der Selbsttest tritt FHPetsNet deshalb kurz bei, sendet
-- nach CHANNEL_WAIT Sekunden, merkt sich die Meldungen des Servers zu diesem Kanal (nur ihre Art, keine Namen) und
-- verlässt ihn am Ende wieder. Kommt der Kanal zurück, schaltet ihn das Addon nicht von selbst ein (Platzfrage, #149).
local CHANNEL_WAIT = 3
local function channelNotice(event, kind, _, _, chanString, _, _, _, _, baseName)
  if not (test and test.channel) then return end
  kind, chanString, baseName = ns.clean(kind), ns.clean(chanString), ns.clean(baseName)
  local ours = baseName == OLD_CHANNEL or (type(chanString) == "string" and chanString:find(OLD_CHANNEL, 1, true))
  local n = test.channel.notices
  if ours and type(kind) == "string" and #n < 10 then
    n[#n + 1] = ("%s%s nach %.1f s"):format(kind:sub(1, 40), event, GetTime() - test.started)
  end
end
ns.On("CHAT_MSG_CHANNEL_NOTICE", function(...) channelNotice("", ...) end)
ns.On("CHAT_MSG_CHANNEL_NOTICE_USER", function(...) channelNotice(" (Spieler)", ...) end)

function ns.ShareTest()
  if not enabled() then ns.Print("Selbsttest: Teilen ist ausgeschaltet."); return end
  if ns.Quiet() then ns.Print("Selbsttest: im Kampf oder in einer Instanz wird nicht gesendet."); return end
  local name = me()
  if not name then ns.Print("Selbsttest: eigener Name nicht lesbar."); return end
  local id = ("%04x"):format(math.random(0, 65535))
  -- eine erfundene, aber gültige Beobachtung: Großer Fleischreißer, Stufe 17, Demoralisierendes Kreischen 1
  local sample = ("154;17;24423;2.0;%d;7e570001"):format(time and time() or MIN_TIME)
  test = { id = id, started = GetTime(), back = {}, ways = {}, sent = {}, why = {}, heard = {}, log = {} }
  testOut("=== Selbsttest Teilen " .. (date and date("%Y-%m-%d %H:%M:%S") or "") .. " · Addon " .. ns.version .. " ===")
  local t = test
  local function send(label, kind, target, also)
    enqueue(("T1;%s;%s;%s"):format(id, label, sample), kind, target, function(what, accepted, done)
      t.sent[label] = what
      if also then also(what, accepted, done) end
    end)
  end
  local function way(label, kind, target, also)
    test.ways[#test.ways + 1] = label
    send(label, kind, target, also)
  end
  if IsInGuild and ns.clean(IsInGuild()) then way("Gilde", "GUILD") end
  if IsInRaid and ns.clean(IsInRaid()) then way("Schlachtzug", "RAID")
  elseif IsInGroup and ns.clean(IsInGroup()) then way("Gruppe", "PARTY") end
  way("Flüstern", "WHISPER", name)
  way("Rufen", "YELL", nil, noteYell)   -- nimmt der Client YELL wieder an, ist es ab jetzt offen (#158)
  if JoinTemporaryChannel then
    test.ways[#test.ways + 1] = "Kanal"
    test.channel = { notices = {} }
    pcall(JoinTemporaryChannel, OLD_CHANNEL)
    ns.After(CHANNEL_WAIT, function()
      if test ~= t then return end
      local ch = oldChannelIndex()
      if ch then send("Kanal", "CHANNEL", ch) else t.why.Kanal = "nicht beigetreten" end
    end)
  end
  local wait = #test.ways * INTERVAL + 10 + CHANNEL_WAIT
  ns.Print(("Selbsttest läuft über %s; Ergebnis in etwa %d Sekunden."):format(table.concat(test.ways, ", "), wait))
  ns.After(wait, testDone)
end

local function receiveTest(text)
  if not test then return end
  local id, label, s = text:match("^T1;(%x+);([^;]+);(.+)$")
  if id ~= test.id or test.back[label] then return end
  test.back[label] = { after = GetTime() - test.started, ok = valid(s) }
end

-- In Forever heißen Charaktere „Vorname Nachname“. Als Absender kommt „Grimmbart Hesingway“ (mit
-- Leerzeichen), UnitFullName liefert dagegen Vor- und Nachname getrennt, woraus hier „Grimmbart-Hesingway“
-- wird (Selbsttest 14.10.2026). Verglichen wird deshalb ohne Leerzeichen, Bindestriche und
-- Groß-/Kleinschreibung – immer der volle Name, nie der Vorname allein: den können andere auch tragen.
local function plain(s)
  return (s:gsub("[%s%-]", "")):lower()
end

local function isSelf(sender, name)
  return name ~= nil and plain(sender) == plain(name)
end
function ns.IsMe(sender) return type(sender) == "string" and isSelf(sender, me()) end   -- Core/Channel.lua (#239)

-- ---- Flüstern an Spieler, die offline gegangen sind (#28) ----
-- Die Antwort auf einen Gruß braucht wegen der Drosselung bis zu einer Minute. Geht der Grüßende vorher offline,
-- quittiert der Client jede weitere Nachricht mit „Momentan ist kein Spieler mit dem Namen '…' online.“ Deshalb:
-- Meldet der Client das oder „… ist jetzt offline“, fallen die wartenden Flüster-Nachrichten und die offenen
-- Gespräche (#233) an ihn weg, und die Meldung „kein Spieler …“ wird verschluckt – nur für Namen, an die das Addon in
-- der letzten Minute geflüstert hat oder für die noch etwas wartet. Die Muster kommen aus den Textvorlagen des Clients, damit jede Sprache greift.
-- Alles hier ist Beiwerk: Was beim Laden fehlschlägt (Textvorlage oder Filter-API fehlt oder sieht anders aus),
-- schaltet nur diesen Schutz ab, nie das Teilen. Deshalb läuft jeder Schritt beim Laden in pcall.
local WHISPER_MEMORY = 60   -- Sekunden
local function pattern(fmt)
  if type(fmt) ~= "string" or not fmt:find("%s", 1, true) then return nil end
  local p = fmt:gsub("([%^%$%(%)%.%[%]%*%+%-%?%%])", "%%%1"):gsub("%%%%s", "(.+)")
  return "^" .. p .. "$"
end
local okNF, NOT_FOUND = pcall(pattern, ERR_CHAT_PLAYER_NOT_FOUND_S)
local okWO, WENT_OFFLINE = pcall(pattern, ERR_FRIEND_OFFLINE_S)
if not okNF then NOT_FOUND = nil end
if not okWO then WENT_OFFLINE = nil end

-- Name aus einer Systemmeldung, ohne Spieler-Link und Farbe
local function nameIn(msg, pat)
  if not pat then return nil end
  local name = msg:match(pat)
  if not name then return nil end
  return (name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h%[?(.-)%]?|h", "%1"))
end

-- Hat das Addon gerade etwas an diesen Namen geflüstert oder wartet noch etwas?
local function addonWhispers(name)
  local key, now = plain(name), GetTime()
  for target, at in pairs(whispered) do
    if now - at > WHISPER_MEMORY then
      whispered[target] = nil
    elseif plain(target) == key then
      return true
    end
  end
  for _, item in ipairs(queue) do
    if item.kind == "WHISPER" and item.target and plain(item.target) == key then return true end
  end
  for _, t in ipairs(talks) do
    if plain(t.target) == key then return true end
  end
  return false
end

local function dropWhispers(name)
  local key, n = plain(name), 0
  for i = #queue, 1, -1 do
    local item = queue[i]
    if item.kind == "WHISPER" and item.target and plain(item.target) == key then
      table.remove(queue, i)
      n = n + 1
    end
  end
  if n > 0 then count(stats.dropped, "Flüstern an Offline-Spieler", n) end
  -- offene Gespräche mit ihm fallen weg, auch das laufende (#233)
  for i = #talks, 1, -1 do
    if plain(talks[i].target) == key then
      table.remove(talks, i)
      stats.talksAborted = stats.talksAborted + 1
    end
  end
end

ns.On("CHAT_MSG_SYSTEM", function(raw)
  local msg = ns.clean(raw)
  if type(msg) ~= "string" then return end   -- geheimer Wert (Kampf, Instanz): nichts tun
  local name = nameIn(msg, NOT_FOUND) or nameIn(msg, WENT_OFFLINE)
  if name then dropWhispers(name) end
end)

-- Der Filter läuft für jedes Chatfenster einzeln; er räumt deshalb nichts ab, er entscheidet nur.
local function hideNotFound(_, _, raw, ...)
  local ok, hide = pcall(function()
    local msg = ns.clean(raw)
    if type(msg) ~= "string" then return false end
    local name = nameIn(msg, NOT_FOUND)
    return name ~= nil and addonWhispers(name)
  end)
  if ok and hide then return true end
  return false, raw, ...
end
pcall(function()
  local addFilter = ChatFrame_AddMessageEventFilter or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
  if addFilter and NOT_FOUND then addFilter("CHAT_MSG_SYSTEM", hideNotFound) end
end)

-- Verworfene Nachrichten mit einem echten Fehlergrund roh aufheben, die letzten MAX_REJECTS über alle
-- Sitzungen (#12): nach /reload aus den SavedVariables lesbar. Ohne Absendernamen, wie überall nur Kürzel.
-- Dieselbe Nachricht mit demselben Grund steht nur einmal da: n zählt die Empfänge, at ist der letzte, und sie
-- rückt ans Ende (#107). Ältere Einträge ohne n gelten als einer.
local EXPECTED = { ["eigene"] = true, ["schon bekannt"] = true, ["Obergrenze je Absender"] = true, ["Speicher voll"] = true }
local function keepReject(text, why, kind)
  if not ns.db then return end
  local list = ns.db.shareRejects or {}
  ns.db.shareRejects = list
  local msg, n = text:sub(1, 255), 1
  why = tostring(why)
  for i = #list, 1, -1 do
    local e = list[i]
    if type(e) == "table" and e.msg == msg and e.why == why then
      n = n + (tonumber(e.n) or 1)
      table.remove(list, i)
    end
  end
  list[#list + 1] = { at = time and time() or 0, why = why, way = tostring(ns.clean(kind)), msg = msg, n = n }
  while #list > MAX_REJECTS do table.remove(list, 1) end
end

-- Für den Verlauf (#160), nach jeder gelesenen Nachricht eines anderen: verschiedene Absender je Weg, Treffer der
-- Suche (Antwort innerhalb von HIT_WINDOW s, je Name einmal), bei einem Gruß die Version (je Absender einmal, höchstens
-- 10 verschiedene) und ob es ein Rückgruß oder ein geflüsterter Gruß ohne R war.
local function noteHeard(key, kind, text)
  active()
  local seen = senderSeen[kind] or {}
  senderSeen[kind] = seen
  if not seen[key] then seen[key] = true; count(stats.senders, kind) end
  local at = searchedAt[key]
  if at then
    searchedAt[key] = nil
    if GetTime() - at <= HIT_WINDOW then stats.hits = stats.hits + 1 end
  end
  if text:sub(1, 3) ~= "H1;" then return end
  if text:find("^H1;[^;]*;[^;]*;R") then stats.backRecv = stats.backRecv + 1
  elseif kind == "WHISPER" then stats.whisperGreets = stats.whisperGreets + 1 end
  if versionOf[key] then return end
  local v = (text:match("^H1;([^;]*)") or ""):sub(1, 20)
  if v == "" then v = "?" end
  local n = 0
  for _ in pairs(stats.versions) do n = n + 1 end
  if stats.versions[v] or n < 10 then
    versionOf[key] = v
    count(stats.versions, v)
  end
end

-- ---- Kanal als Treffpunkt: Grüßen (#240) ----
-- Im Kanal ForeverHunterPetsNet (Core/Channel.lua) grüßt der Neue, die Anwesenden antworten nur (Maintainer,
-- 02.12.2026). Beim eigenen Beitritt meldet der Client die Anwesenden als CHAT_MSG_CHANNEL_JOIN, im selben Augenblick
-- wie YOU_CHANGED (Probe #238). Was vom Beitrittsversuch bis PRESENT_WINDOW s nach YOU_CHANGED kommt, gilt als
-- anwesend; daraus grüßt das Addon zufällig höchstens PRESENT_MAX per Flüstern, ohne sich selbst, die Gilde (die
-- läuft über die Gilde) und schon Gegrüßte. Spätere Beitritte sind Neue, die selbst grüßen: Ihre Namen merkt sich das
-- Addon LATE_KEEP s, und ein geflüsterter Gruß von ihnen ist ein Gruß aus dem Kanal. Darauf antwortet es (Gespräch und
-- Rückgruß wie überall) höchstens ANSWER_MAX Neuen je ANSWER_WINDOW s, darüber gar nicht. Kommt der Gruß in Kampf oder
-- Instanz, wartet die Antwort bis zu LATE_KEEP s und geht erst dann von den ANSWER_MAX ab; danach verfällt sie. Das
-- Protokoll ändert sich dafür nicht. Namen leben nur in der Sitzung, gespeichert werden nur Zahlen.
local PRESENT_WINDOW, PRESENT_MAX = 5, 30
local ANSWER_MAX, ANSWER_WINDOW, LATE_KEEP = 10, 3600, 600
-- collecting: Beitritt läuft (closeAt: Ende des Fensters); present: Name → { target }; late: Name → GetTime();
-- answeredAt: GetTime() der Antworten; pending: Name → { target, text, at }; chanTargets: im Kanal gegrüßte Namen
local collecting, closeAt, present = false, nil, {}
local late, answeredAt, pending, chanTargets = {}, {}, {}, {}

local function channelOn()
  return enabled() and ns.db.ui.shareChannel ~= false
end

local function chanCount(k) stats[k] = (stats[k] or 0) + 1 end

-- Namen der eigenen Gilde (ohne Leerzeichen und Bindestriche), einmal beim Grüßen gelesen
local function guildNames()
  local names = {}
  if not (IsInGuild and ns.clean(IsInGuild()) and GetNumGuildMembers and GetGuildRosterInfo) then return names end
  local ok, n = pcall(GetNumGuildMembers)
  n = ok and tonumber(ns.clean(n)) or 0
  for i = 1, math.min(n, 1000) do
    local okI, name = pcall(GetGuildRosterInfo, i)
    name = okI and ns.clean(name)
    if type(name) == "string" then names[plain(name)] = true end
  end
  return names
end

local function greetPresent()
  collecting = false
  local list = {}
  for _, p in pairs(present) do list[#list + 1] = p end
  present = {}
  if not channelOn() then return end
  local guild = guildNames()
  local candidates = {}
  for _, target in ipairs(list) do
    local key = plain(target)
    if guild[key] then chanCount("chanGuild")
    elseif not greetedOut[key] then candidates[#candidates + 1] = target end
  end
  table.sort(candidates)   -- fester Ausgang, dann gemischt: pairs hat keine Reihenfolge
  for i, target in ipairs(ns.Shuffle(candidates)) do
    if i > PRESENT_MAX then break end
    local key = plain(target)
    greetedOut[key], chanTargets[key] = true, true
    chanCount("chanGreeted")
    enqueue(greeting(), "WHISPER", target)
  end
end

-- Core/Channel.lua: der Beitritt beginnt bzw. der Server hat ihn bestätigt
function ns.ChannelJoining()
  collecting, closeAt, present = true, nil, {}
end
function ns.ChannelJoined()
  if not collecting then return end   -- etwa nach /reload: kein eigener Beitritt, niemand ist „anwesend“
  closeAt = GetTime() + PRESENT_WINDOW
  ns.After(PRESENT_WINDOW, function() ns.SafeCall("share", greetPresent) end)
end

-- Kanal verlassen oder ausgeschaltet: alles Wartende aus dem Kanal fällt weg
function ns.ChannelLeft()
  collecting, closeAt, present, pending = false, nil, {}, {}
  for i = #queue, 1, -1 do
    local item = queue[i]
    if item.kind == "WHISPER" and item.target and chanTargets[plain(item.target)] then table.remove(queue, i) end
  end
  for i = #talks, 1, -1 do
    if talks[i].chan then
      table.remove(talks, i)
      stats.talksAborted = stats.talksAborted + 1
    end
  end
end

local function myGUID()
  if not UnitGUID then return nil end
  local ok, g = pcall(UnitGUID, "player")
  return ok and ns.clean(g) or nil
end

ns.On("CHAT_MSG_CHANNEL_JOIN", function(_, who, _, chanString, _, _, _, _, baseName, _, _, guid)
  baseName, chanString = ns.clean(baseName), ns.clean(chanString)
  local ours = baseName == ns.CHANNEL
    or (type(chanString) == "string" and chanString:match("^%d+%.%s*(.-)$") == ns.CHANNEL)
  if not ours or not channelOn() then return end
  who, guid = ns.clean(who), ns.clean(guid)
  if type(who) ~= "string" or who == "" then return end   -- geheim oder leer: auslassen
  if (guid and guid == myGUID()) or isSelf(who, me()) then return end
  local key = plain(who)
  if collecting and (not closeAt or GetTime() <= closeAt) then
    if not present[key] then present[key] = who; chanCount("chanPresent") end
  else
    late[key] = GetTime()
    chanCount("chanSeen")
    -- in einem vollen Kanal nicht endlos sammeln: alle 100 Beitritte das Abgelaufene wegräumen
    if stats.chanSeen % 100 == 0 then
      for k, at in pairs(late) do
        if GetTime() - at > LATE_KEEP then late[k] = nil end
      end
    end
  end
end)

-- Antwort auf einen Gruß aus dem Kanal; false, wenn die Grenze erreicht ist
local function answer(key, target, text)
  local now = GetTime()
  for i = #answeredAt, 1, -1 do
    if now - answeredAt[i] > ANSWER_WINDOW then table.remove(answeredAt, i) end
  end
  if not greeted[key] then
    if #answeredAt >= ANSWER_MAX then chanCount("chanSkipped"); return false end
    answeredAt[#answeredAt + 1] = now
    chanCount("chanAnswered")
  end
  chanTargets[key] = true
  reply(key, target, false, true)
  greetBack(key, target, "WHISPER", text)
  return true
end

local waitingPending = false
local function processPending()
  waitingPending = false
  local now, left = GetTime(), false
  for key, p in pairs(pending) do
    if now - p.at > LATE_KEEP then
      pending[key] = nil
      chanCount("chanExpired")
    elseif not ns.Quiet() and channelOn() then
      pending[key] = nil
      answer(key, p.target, p.text)
    else
      left = true
    end
  end
  if left and not waitingPending then
    waitingPending = true
    ns.After(5, function() ns.SafeCall("share", processPending) end)
  end
end

-- Ein geflüsterter Gruß: kam er von einem, der eben dem Kanal beitrat? Dann gelten die Grenzen des Kanals, und
-- true heißt: erledigt (beantwortet, aufgeschoben oder ausgelassen).
local function channelGreeting(key, target, text)
  local at = late[key]
  if not at then return false end
  late[key] = nil
  if GetTime() - at > LATE_KEEP or not channelOn() then return false end
  if ns.Quiet() then
    pending[key] = { target = target, text = text, at = GetTime() }
    processPending()
    return true
  end
  answer(key, target, text)
  return true
end

ns.On("CHAT_MSG_ADDON", function(prefix, text, kind, sender)
  if not enabled() then return end
  prefix, text, sender = ns.clean(prefix), ns.clean(text), ns.clean(sender)
  if prefix ~= PREFIX or type(text) ~= "string" or type(sender) ~= "string" then return end
  local name = me()
  if test and #test.heard < 20 then
    test.heard[#test.heard + 1] = ("%s von %s über %s: %s"):format(text:sub(1, 3), senderRep(sender), tostring(ns.clean(kind)), text:sub(1, 40))
  end
  local own = isSelf(sender, name)
  if text:sub(1, 3) == "T1;" then
    if own then receiveTest(text) end
    return
  end
  if own then return end
  local key = plain(sender)
  local t = text:sub(1, 2)
  local ok, why, rep
  if text:sub(1, 3) == "O1;" then
    ok, why, rep = receiveObservation(text, key)
  elseif text:sub(1, 3) == "S1;" then
    ok, why, rep = receiveSighting(text, key)
  elseif text:sub(1, 3) == "L1;" then
    ok, why, rep = receiveReading(text, key)
  elseif text:sub(1, 3) == "F1;" then
    ok, why, rep = receiveCells(text, key)
  elseif text:sub(1, 3) == "H1;" then
    ok = true
    -- zurückgeflüstert wird an den Namen, den der Client nannte; Grüße aus dem Kanal mit dessen Grenzen (#240)
    if not (ns.clean(kind) == "WHISPER" and channelGreeting(key, sender, text)) then
      reply(key, sender, ns.clean(kind) == "CHANNEL" or ns.clean(kind) == "YELL", chanTargets[key])
      greetBack(key, sender, ns.clean(kind), text)
    end
  else
    return
  end
  count(stats.recvWay, tostring(ns.clean(kind)))
  -- Herkunft vermerken, auch bei „schon bekannt“: genau dann bestätigt ein zweiter Absender (#15). Abgesichert –
  -- das Vermerken darf den Empfang nie stören.
  if rep and (ok or why == "schon bekannt") and ns.db then pcall(noteVia, rep, sender) end
  count(stats.recv, t)
  if ok then
    count(stats.new, t)
    if t ~= "H1" then count(stats.newWay, tostring(ns.clean(kind))) end
  else
    count(stats.dropped, t .. " " .. tostring(why))
  end
  if not ok and not EXPECTED[why] then keepReject(text, why, kind) end
  stats.lastIn = { at = time and time() or 0, t = t, way = tostring(ns.clean(kind)) }
  pcall(noteHeard, key, tostring(ns.clean(kind)), text)
end)

-- ---- Jäger aus der Wer-Liste grüßen (#154) ----
-- Der einzige Weg zu Spielern außerhalb von Gilde und Gruppe (#153): Kommt eine Wer-Liste (WHO_LIST_UPDATE, nach
-- /fhp suchen oder einem /who des Spielers), flüstert das Addon jedem Jäger darin einmal je Sitzung den Gruß. Wer
-- das Addon hat, antwortet mit seinen Daten und grüßt zurück (#156), und die eigenen gehen zu ihm. Erkannt an
-- filename == "HUNTER", angeflüstert wird fullName („Vorname Nachname“, Probe vom 10.11.2026). Nicht man selbst,
-- nicht die eigene Gilde (die hat beim Einloggen einen Gruß bekommen), keiner zweimal (greetedOut). Höchstens
-- SEARCH_PER_LIST je Liste und SEARCH_MAX je Sitzung. Gesucht wird nur auf Befehl, nie im Hintergrund: Die Suche ist
-- für den Client eine Spieleraktion und wird gebremst („1 Sek. warten“), und ständiges Anflüstern Fremder wäre zu
-- viel Verkehr. Die Ergebnisse kommen erst mit WHO_LIST_UPDATE, nicht direkt nach SendWho.
-- Bekannte zuerst (#166): Jäger, deren Kürzel das Addon schon als Addon-Nutzer kennt, werden vor allen anderen
-- gegrüßt und zählen nicht gegen SEARCH_PER_LIST und SEARCH_MAX – auch nach 100 Grüßen. Mehr als einen Gruß je
-- Sitzung bekommen auch sie nicht (greetedOut), und eine Liste hat höchstens 50 Einträge.
local SEARCH_PER_LIST, SEARCH_MAX = 20, 100

-- Kürzel bekannter Addon-Nutzer (#166): Melder (Schlüssel von via und viaLegacy) und Absender (Werte von via, je
-- 8 Zeichen), ohne die eigenen. Nur Kürzel, keine Namen; einmal je Wer-Liste gebildet.
local function knownReps()
  local known, db = {}, ns.db or {}
  for rep, from in pairs(type(db.via) == "table" and db.via or {}) do
    known[rep] = true
    if type(from) == "string" then
      for i = 1, #from - 7, 8 do known[from:sub(i, i + 7)] = true end
    end
  end
  for rep in pairs(type(db.viaLegacy) == "table" and db.viaLegacy or {}) do known[rep] = true end
  for rep in pairs(type(db.myReps) == "table" and db.myReps or {}) do known[rep] = nil end
  return known
end

local function greetWhoList()
  if not enabled() or ns.Quiet() then return end
  if not (C_FriendList and C_FriendList.GetNumWhoResults and C_FriendList.GetWhoInfo) then return end
  stats.whoLists = stats.whoLists + 1
  local okN, n = pcall(C_FriendList.GetNumWhoResults)
  n = okN and tonumber(ns.clean(n)) or 0
  local okG, guild = pcall(GetGuildInfo, "player")
  guild = okG and ns.clean(guild) or nil
  local name = me()
  -- Jäger der Liste, die man grüßen darf: nicht man selbst, nicht die eigene Gilde, noch nicht gegrüßt
  local hunters = {}
  for i = 1, math.min(n, 50) do
    local ok, info = pcall(C_FriendList.GetWhoInfo, i)
    if ok and type(info) == "table" and ns.clean(info.filename) == "HUNTER" then
      local full, theirGuild = ns.clean(info.fullName), ns.clean(info.fullGuildName)
      local sameGuild = type(guild) == "string" and guild ~= "" and theirGuild == guild
      if type(full) == "string" and full ~= "" and not sameGuild and not isSelf(full, name) then hunters[#hunters + 1] = full end
    end
  end
  local function greet(full)
    if greetedOut[plain(full)] then return false end
    greetedOut[plain(full)] = true
    searchedAt[plain(full)] = GetTime()
    enqueue(greeting(), "WHISPER", full)
    return true
  end
  -- erst die Bekannten, ohne Obergrenze, dann die übrigen wie bisher
  local known, rest = knownReps(), {}
  for _, full in ipairs(hunters) do
    if known[senderRep(full)] then
      if greet(full) then stats.knownGreeted = (stats.knownGreeted or 0) + 1 end
    else
      rest[#rest + 1] = full
    end
  end
  local per = 0
  for _, full in ipairs(rest) do
    if per >= SEARCH_PER_LIST or stats.searchGreeted >= SEARCH_MAX then break end
    if greet(full) then per, stats.searchGreeted = per + 1, stats.searchGreeted + 1 end
  end
end
ns.On("WHO_LIST_UPDATE", function() ns.SafeCall("share", greetWhoList) end)

-- /fhp suchen: eine Suche nach Jägern, mit dem Klassennamen in der Sprache des Clients; den Rest macht greetWhoList
function ns.ShareSearch()
  local L = ns.L
  if not enabled() then ns.Print(L["Sharing is switched off (settings: Share observations)."]); return end
  if ns.Quiet() then ns.Print(L["Not in combat or in an instance."]); return end
  if not (C_FriendList and C_FriendList.SendWho) then return end
  local class = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE.HUNTER or "Hunter"
  pcall(C_FriendList.SendWho, ('c-"%s"'):format(class))
  stats.searches = stats.searches + 1
  -- auch nach SEARCH_MAX: bekannte Addon-Nutzer werden weiter gegrüßt (#166)
  if stats.searchGreeted >= SEARCH_MAX then
    ns.Print((L["Already greeted %d hunters this session; only known addon users are greeted now."]):format(stats.searchGreeted))
  else
    ns.Print(L["Searching for hunters online. Those who have the addon get a greeting and share with you."])
  end
end

-- ---- Alter Kanal und Gruß ----
-- Bis 1.1.0 trat das Addon FHPetsNet bei. Der Client tritt gespeicherten Kanälen beim Einloggen selbst wieder bei,
-- deshalb verlassen wir ihn nach 15 s und, falls er erst später kam, noch einmal nach 60 s (#153, #149). Immer,
-- auch bei abgeschaltetem Teilen: Der Kanal nützt nichts mehr und belegt nur einen Platz in der Kanalliste.
local function leave()
  if test and test.channel then return end   -- der Selbsttest ist gerade im Kanal und verlässt ihn selbst (#158)
  if oldChannelIndex() and LeaveChannelByName then pcall(LeaveChannelByName, OLD_CHANNEL) end
end

local function hello()
  if not enabled() then return end
  local msg = greeting()
  broadcast(msg)
  if yell == nil then
    yell = "probe"
    enqueue(msg, "YELL", nil, noteYell)
  end
end

-- Gruß beim Beitritt in eine Gruppe oder einen Schlachtzug (#156): Gegrüßt wird sonst nur beim Einloggen, und wer
-- später dazukommt, bekäme nur, was ab dann neu entsteht. GROUP_ROSTER_UPDATE statt GROUP_JOINED, weil es das in
-- jedem Client gibt; gegrüßt wird nur beim Wechsel von „ohne Gruppe“ zu „in einer Gruppe“, die Umwandlung in einen
-- Schlachtzug grüßt nicht neu. Nicht in Kampf und Instanz: Ein liegengebliebener Gruß ginge nach dem Verlassen ins
-- Leere (die Gruppe eines Schlachtfelds löst sich auf). Nicht über die Gilde, die hat beim Einloggen gegrüßt.
local inGroup   -- nil bis zum Einloggen
local function grouped()
  return ((IsInRaid and ns.clean(IsInRaid())) or (IsInGroup and ns.clean(IsInGroup()))) and true or false
end

local function greetGroup()
  if not enabled() or ns.Quiet() then return end
  if IsInRaid and ns.clean(IsInRaid()) then enqueue(greeting(), "RAID")
  elseif IsInGroup and ns.clean(IsInGroup()) then enqueue(greeting(), "PARTY")
  else return end
  stats.groupGreets = stats.groupGreets + 1
end

ns.On("GROUP_ROSTER_UPDATE", function()
  if inGroup == nil then return end
  local now = grouped()
  if now and not inGroup and enabled() and not ns.Quiet() then
    ns.After(JOIN_DELAY, function() ns.SafeCall("share", greetGroup) end)
  end
  inGroup = now
end)

local function start()
  if not registered and C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    registered = pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
  end
  if not enabled() then return end
  ns.After(25, function() ns.SafeCall("share", hello) end)
end

-- Verlauf (#160): je Einloggen ein neuer Eintrag, höchstens LOG_MAX; shareStats (bis 1.1.0) entfällt
local function openLog()
  if not ns.db then return end
  local log = type(ns.db.shareLog) == "table" and ns.db.shareLog or {}
  ns.db.shareLog = log
  stats = newStats()
  stats.rep = select(2, me())
  if yell == true or yell == false then stats.yell = yell and "an" or ("aus (" .. tostring(yellWhy) .. ")") end
  searchedAt, versionOf, senderSeen = {}, {}, {}
  -- neue Sitzung: wem geantwortet und zurückgegrüßt wurde, gilt nur für die Sitzung (im Spiel nach dem Login ohnehin
  -- leer; die Prüfung ohne Spiel loggt mehrmals ein, #236)
  greeted, greetedOut, perSender = {}, {}, {}
  collecting, closeAt, present, late, answeredAt, pending, chanTargets = false, nil, {}, {}, {}, {}, {}   -- Kanal (#240)
  log[#log + 1] = stats
  while #log > LOG_MAX do table.remove(log, 1) end
  ns.db.shareStats = nil
end

-- Fehler im Teilen (#160): Init meldet jeden Fehler hierher, auch die, die der Chat nur einmal zeigt. Gezählt werden
-- die Stellen des Teilens, je Stelle mit dem ersten Text (gekürzt), höchstens ERR_MAX Stellen.
local ERR_MAX = 5
local SHARE_WHERE = { share = true, CHAT_MSG_ADDON = true, CHAT_MSG_SYSTEM = true, WHO_LIST_UPDATE = true,
  GROUP_ROSTER_UPDATE = true, CHAT_MSG_CHANNEL_NOTICE = true, CHAT_MSG_CHANNEL_NOTICE_USER = true,
  CHANNEL_UI_UPDATE = true, CHANNEL_PASSWORD_REQUEST = true, CHAT_MSG_CHANNEL_JOIN = true }
function ns.NoteError(where, err)
  if not SHARE_WHERE[where] then return end
  local e = stats.errors[where]
  if not e then
    local n = 0
    for _ in pairs(stats.errors) do n = n + 1 end
    if n >= ERR_MAX then return end
    e = { n = 0, first = tostring(err):sub(1, 200) }
    stats.errors[where] = e
  end
  e.n = e.n + 1
end

ns.On("PLAYER_LOGIN", function()
  ns.SafeCall("share", openLog)
  inGroup = grouped()
  ns.SafeCall("share", claimOwn)
  ns.SafeCall("share", markLegacy)
  ns.SafeCall("share", prunePartners)
  ns.SafeCall("share", start)
  ns.After(15, function() ns.SafeCall("share", leave) end)
  ns.After(60, function() ns.SafeCall("share", leave) end)
end)

-- Fremde Bestände: Zähmungen, Sichtungen und Zellen anderer Spieler, mit der Zahl der Melder
-- (ältere Zellen ohne Melder zählen bei den Meldern nicht mit)
local function foreignStock()
  local tames, unknown, sights, reps = 0, 0, 0, {}
  for _, s in ipairs((ns.db and ns.db.obs) or {}) do
    local o = ns.ParseObservation(s)
    if o and not o.own then
      tames = tames + 1; reps[o.rep] = true
      if ns.HasUnknownSpell(o) then unknown = unknown + 1 end
    end
  end
  for _, s in ipairs((ns.db and ns.db.sights) or {}) do
    local o = ns.ParseSighting(s)
    if o and not o.own then sights = sights + 1; reps[o.rep] = true end
  end
  local cells = ns.ForeignCellCount and ns.ForeignCellCount() or 0
  for _, maps in pairs((ns.db and ns.db.locIn) or {}) do
    for _, byRep in pairs(maps) do
      for rep in pairs(type(byRep) == "table" and byRep or {}) do
        if #rep == 8 then reps[rep] = true end
      end
    end
  end
  local n = 0
  for _ in pairs(reps) do n = n + 1 end
  return tames, sights, cells, n, unknown
end

-- Ausgabe von /fhp teilen in der Sprache des Clients (#63). Gezählt und im Verlauf (shareLog) gespeichert wird weiter
-- nach Kürzel (O1 …) und Weg (GUILD …), die Gründe unter „Verworfen“ deutsch wie bisher; übersetzt wird nur beim Zeigen.
local L = ns.L
local NAMES = { O1 = L["Tames"], S1 = L["Sightings"], F1 = L["Cell bundles"], L1 = L["Readings"], H1 = L["Greetings"] }
local function perKind(t)
  local parts = {}
  for _, k in ipairs(KINDS) do parts[#parts + 1] = NAMES[k] .. " " .. (t[k] or 0) end
  return table.concat(parts, " · ")
end

-- Je Weg (#153): die üblichen immer, alles andere (etwa CHANNEL oder YELL) nur, wenn es vorkam
local WAYS = { "GUILD", "PARTY", "RAID", "WHISPER" }
local WAY_NAMES = { GUILD = L["Guild"], PARTY = L["Party"], RAID = L["Raid"], YELL = L["Yell"], WHISPER = L["Whisper"],
  CHANNEL = L["Channel"] }
local function perWay(t)
  local parts, known = {}, {}
  for _, w in ipairs(WAYS) do
    known[w] = true
    parts[#parts + 1] = WAY_NAMES[w] .. " " .. (t[w] or 0)
  end
  local extra = {}
  for w, n in pairs(t) do
    if not known[w] then extra[#extra + 1] = (WAY_NAMES[w] or w) .. " " .. n end
  end
  table.sort(extra)
  for _, s in ipairs(extra) do parts[#parts + 1] = s end
  return table.concat(parts, " · ")
end

-- gespeicherter Grund (deutsch, siehe receive… und Core/Readings.lua) → englischer Schlüssel für L[]
local REASONS = {
  ["eigene"] = "own", ["schon bekannt"] = "already known", ["Obergrenze je Absender"] = "limit per sender",
  ["Speicher voll"] = "storage full", ["unlesbar"] = "unreadable", ["Melder"] = "short code",
  ["Stufe oder NPC"] = "level or NPC", ["Zauber unplausibel"] = "implausible spells", ["Tempo"] = "attack speed",
  ["Zeit unplausibel"] = "implausible time", ["Karte oder Größe"] = "map or size", ["Zellen"] = "cells",
  ["nicht zähmbar"] = "not tameable", ["Stufe oder Werte"] = "level or values", ["Sprache oder Name"] = "language or name",
  ["keine Jäger-Familie"] = "not a hunter family", ["Größe"] = "size", ["unbekannter Rang"] = "unknown rank",
  ["mehrere Fähigkeiten"] = "several abilities", ["fremde Familie"] = "wrong family",
  ["widerspricht den Daten"] = "contradicts the data", ["Familie"] = "family", ["Werte"] = "values",
  ["Warteschlange voll"] = "queue full", ["Flüstern an Offline-Spieler"] = "whispers to offline players",
}
local function reasonText(why) return L[REASONS[why] or why] end
-- was der Client beim Senden sagte („Ergebnis 4“)
local function clientText(what)
  local res = tostring(what):match("^Ergebnis (.+)$")
  return res and (L["result %s"]):format(res) or tostring(what)
end
-- Schlüssel unter „Verworfen“: „O1 schon bekannt“, „WHISPER vom Client abgelehnt (Ergebnis 4)“ oder ein Grund allein
local function droppedText(k)
  local kind, why = k:match("^(%u%d) (.+)$")
  if kind and NAMES[kind] then return NAMES[kind] .. " – " .. reasonText(why) end
  local way, what = k:match("^(%u+) vom Client abgelehnt %((.*)%)$")
  if way then return (L["%s rejected by the client (%s)"]):format(WAY_NAMES[way] or way, clientText(what)) end
  return reasonText(k)
end

-- /fhp teilen: kurzer Stand im Chat
function ns.ShareStatus()
  local own = 0
  for _, s in ipairs((ns.db and ns.db.obs) or {}) do
    local o = ns.ParseObservation(s)
    if o and o.own then own = own + 1 end
  end
  local _, rep = me()
  local yellText = yell == true and L["on"] or yell == false and (L["off (%s)"]):format(clientText(yellWhy))
    or L["unchecked"]
  ns.Print((L["Sharing %s · own observations %d · queue %d · your short code %s · yell: %s"])
    :format(enabled() and L["on"] or L["off"], own, #queue, rep or "?", yellText))
  local tames, sights, cells, nReps, unknown = foreignStock()
  local readings = ns.ForeignReadings and ns.ForeignReadings() or 0
  ns.Print((L["Stored from others: tames %d (with unknown spells %d) · sightings %d · spawn cells %d · readings %d · from %d characters"])
    :format(tames, unknown, sights, cells, readings, nReps))
  if ns.ForeignRankStatus then
    local total, resolved, below = ns.ForeignRankStatus()
    ns.Print((L["Unknown spells from other players' tames: %d, resolved %d, below the threshold %d"])
      :format(total, resolved, below))
  end
  local via = 0
  for _ in pairs(type(ns.db and ns.db.via) == "table" and ns.db.via or {}) do via = via + 1 end
  ns.Print((L["Known origin for %d other characters"]):format(via))
  ns.Print(L["Sent this session:"] .. " " .. perKind(stats.sent))
  ns.Print(L["Received:"] .. " " .. perKind(stats.recv))
  ns.Print(L["Newly stored:"] .. " " .. perKind(stats.new))
  ns.Print(L["Sent per way:"] .. " " .. perWay(stats.sentWay))
  ns.Print(L["Received per way:"] .. " " .. perWay(stats.recvWay))
  ns.Print(L["Newly stored per way:"] .. " " .. perWay(stats.newWay or {}))
  if ns.ChannelStatusText then ns.Print(ns.ChannelStatusText()) end   -- Kanal (#239)
  ns.Print((L["In the channel: present %d, greeted %d, guild skipped %d · joined later %d, answered %d, over the limit %d, expired %d"])
    :format(stats.chanPresent or 0, stats.chanGreeted or 0, stats.chanGuild or 0, stats.chanSeen or 0,
      stats.chanAnswered or 0, stats.chanSkipped or 0, stats.chanExpired or 0))
  local why = {}
  for k, n in pairs(stats.dropped) do why[#why + 1] = droppedText(k) .. " " .. n end
  table.sort(why)
  if #why > 0 then ns.Print(L["Discarded:"] .. " " .. table.concat(why, " · ")) end
  ns.Print((L["Replies to greetings this session: %d, skipped: %d · greeted via search: %d unknown, %d known, of whom replied: %d"])
    :format(stats.replied, stats.skipped, stats.searchGreeted, stats.knownGreeted or 0, stats.hits))
  -- Gespräche (#233), Auswahl (#235) und Gedächtnis (#236)
  local partners = 0
  for _ in pairs(type(ns.db and ns.db.partners) == "table" and ns.db.partners or {}) do partners = partners + 1 end
  local p = stats.picked or {}
  ns.Print((L["Conversations: %d started, %d finished, %d aborted, %d open · tames sent: differences %d, own %d, others' %d, confirmed %d · skipped as already sent %d · partners remembered %d"])
    :format(stats.talks or 0, stats.talksDone or 0, stats.talksAborted or 0, #talks, p.dev or 0, p.own or 0, p.foreign or 0,
      p.sure or 0, stats.memSkipped or 0, partners))
  local versions = {}
  for v, n in pairs(stats.versions) do versions[#versions + 1] = v .. " " .. n end
  table.sort(versions)
  ns.Print((L["Versions heard: %s · history: %d sessions (ForeverHunterPetsDB.shareLog)"])
    :format(#versions > 0 and table.concat(versions, " · ") or L["none"], #((ns.db and ns.db.shareLog) or {})))
  local rejects = ns.db and ns.db.shareRejects
  if rejects and #rejects > 0 then
    local total = 0
    for _, e in ipairs(rejects) do total = total + (type(e) == "table" and tonumber(e.n) or 1) end
    ns.Print((L["Discarded messages kept raw: %d different, %d received (ForeverHunterPetsDB.shareRejects)"])
      :format(#rejects, total))
  end
  if stats.lastIn then
    local ago = (time and time() or 0) - stats.lastIn.at
    local way = stats.lastIn.way
    ns.Print((L["Last received: %s via %s, %d s ago"]):format(NAMES[stats.lastIn.t] or stats.lastIn.t,
      WAY_NAMES[way] or way, ago))
  else
    ns.Print(L["Nothing received from other players yet."])
  end
end

-- Einstellung umgeschaltet
function ns.ShareChanged()
  if enabled() then
    start()
  else
    queue = {}
    stats.talksAborted = stats.talksAborted + #talks
    talks = {}
    if yell == "probe" then yell = nil end   -- die Probe lag noch in der Warteschlange
  end
  if ns.ChannelChanged then ns.ChannelChanged() end   -- Kanal verlassen bzw. wieder prüfen (#239)
end
