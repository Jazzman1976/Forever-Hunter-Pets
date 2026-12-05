-- Forever Hunter Pets · Kanal als Treffpunkt (#237, #239). Das Addon tritt dem Kanal ForeverHunterPetsNet bei, um andere
-- mit dem Addon zu finden; gesendet wird darin nie (der Server lehnt Addon-Nachrichten im Kanal ab, #153). Gegrüßt und
-- getauscht wird per Flüstern (Core/Comm.lua). Diese Datei kennt nur Beitritt, Verlassen und den Zustand.
--
-- Ein verdrängter Standardkanal rutscht nicht von selbst zurück (#149): Reparieren geht nicht, nur vermeiden. Deshalb
-- tritt das Addon nur bei, wenn alles gilt, nie „trotzdem“ (Probe #238, docs/technik/api-befunde.md):
--   1. kein Intro, kein Ladebildschirm
--   2. seit dem letzten Ende von Intro, Ladebildschirm oder Betreten der Welt mindestens CALM Sekunden
--   3. Platz 1 belegt (während des Intros und auf einer Flugreise gibt es keine Plätze)
--   4. Kanalliste seit STABLE Sekunden unverändert
--   5. nicht in Kampf oder Instanz
--   6. Teilen und Kanal an (#241), nicht schon drin, nicht für diese Sitzung gesperrt
-- Ein Versuch je Login, kein Verschieben, kein Nachrücken, keine Ausweichnamen (Maintainer, 02.12.2026). Der Client
-- vergibt dem Kanal laut Probe immer den ersten freien Platz hinter allen belegten und reservierten; steht trotzdem ein
-- Standardkanal dahinter (an zoneChannelID > 0 erkannt, ohne Namen, in jeder Sprache), verlässt das Addon den Kanal.
-- Der Kanal übersteht /reload, aber kein Ausloggen; gefunden wird er immer über den Namen, nie über eine Nummer.
--
-- Für die Sitzung gesperrt (Grund in ForeverHunterPetsCharDB.chanBlock, damit es ein /reload übersteht; gelöscht beim
-- echten Einloggen): von Hand verlassen, Passwort, gesperrt, vor einem Standardkanal, Prüfung nicht möglich.
-- Absicherung gegen Spaßvögel (02.12.2026): Wird man Besitzer des Kanals, entfernt das Addon das Passwort, immer und
-- höchstens PW_MAX-mal je Sitzung – ein Passwort kann nur der Besitzer setzen.
-- Im Verlauf (shareLog) stehen nur Platz, Grund und Zahlen, nie Namen.
local _, ns = ...

local CHANNEL = "ForeverHunterPetsNet"
ns.CHANNEL = CHANNEL
local CHECK_EVERY = 5   -- Sekunden zwischen zwei Prüfungen, solange gewartet wird
local CALM = 120        -- Sekunden nach Intro, Ladebildschirm oder Betreten der Welt
local STABLE = 10       -- Sekunden ohne Änderung der Kanalliste
local VERIFY = 5        -- Sekunden nach dem eigenen Beitritt bis zur Prüfung des Platzes
local NO_ANSWER = 20    -- Sekunden: ohne Beitritt bis dahin gilt „kein Platz“
local PW_MAX = 3

-- Zustand der Sitzung
local loginAt, calmSince, loading, cinema = nil, nil, false, false
local listKey, listSince
local attempted, waiting, leaving = false, false, false
local pwCleared = 0

local function now() return GetTime() end
local function stats() return ns.ShareStats and ns.ShareStats() or {} end

local function wanted()
  local ui = ns.db and ns.db.ui
  return ui and ui.share and ui.shareChannel ~= false and true or false
end

local function blocked()
  local b = ns.char and ns.char.chanBlock
  return type(b) == "string" and b or nil
end

-- Platz unseres Kanals oder nil
local function index()
  if not GetChannelName then return nil end
  local ok, id = pcall(GetChannelName, CHANNEL)
  id = ok and tonumber(ns.clean(id)) or 0
  return id > 0 and id or nil
end
ns.ChannelIndex = index

-- Kanalliste: { { id, name } … } und ein Schlüssel zum Vergleichen
local function list()
  local out, key = {}, {}
  if not GetChannelList then return out, "" end
  local ok, res = pcall(function() return { GetChannelList() } end)
  if not ok then return out, "" end
  for i = 1, #res - 1, 3 do
    local id, name = tonumber(ns.clean(res[i])), ns.clean(res[i + 1])
    if id and type(name) == "string" then
      out[#out + 1] = { id = id, name = name }
      key[#key + 1] = id .. ":" .. name
    end
  end
  return out, table.concat(key, ";")
end

local function secret(v) return _G.issecretvalue and issecretvalue(v) or false end

local function inCinematic()
  if cinema then return true end
  for _, name in ipairs({ "InCinematic", "IsInCinematicScene" }) do
    local fn = _G[name]
    if fn then
      local ok, r = pcall(fn)
      if ok and (secret(r) or r) then return true end   -- geheim gilt als „ja“
    end
  end
  return false
end

local function note(reason)
  local s = stats()
  s.chan = reason
end

-- Selbst verlassen; block: für die Sitzung sperren (sonst etwa beim Ausschalten)
local function leaveSelf(reason, block)
  if block and ns.char then ns.char.chanBlock = reason end
  note(reason)
  if index() and LeaveChannelByName then
    leaving = true
    pcall(LeaveChannelByName, CHANNEL)
  end
  if ns.ChannelLeft then ns.ChannelLeft() end   -- Wartendes aus dem Kanal abbrechen (Core/Comm.lua)
end

-- Steht hinter unserem Platz ein Standardkanal? Dann verlassen. Ohne die Funktion, bei einem Fehler oder einem geheimen
-- Wert lässt sich das nicht prüfen, und im Zweifel bleibt das Addon nicht im Kanal. Liefert der Client zu einem Kanal
-- nichts, ist es kein Standardkanal (die liefern laut Probe immer eine Tabelle).
local function verify()
  local idx = index()
  if not idx then return end
  local s = stats()
  s.chan = idx
  if not (C_ChatInfo and C_ChatInfo.GetChannelInfoFromIdentifier) then
    leaveSelf("Prüfung nicht möglich", true)
    return
  end
  for _, c in ipairs((list())) do
    if c.id > idx then
      local ok, info = pcall(C_ChatInfo.GetChannelInfoFromIdentifier, c.name)
      if not ok or secret(info) then leaveSelf("Prüfung nicht möglich", true); return end
      if type(info) == "table" then
        local raw = info.zoneChannelID
        if secret(raw) then leaveSelf("Prüfung nicht möglich", true); return end
        local zone = tonumber(raw)
        if zone and zone > 0 then leaveSelf("vor Standardkanal", true); return end
      end
    end
  end
end

local check
local function schedule()
  if waiting then return end
  waiting = true
  ns.After(CHECK_EVERY, function()
    waiting = false
    ns.SafeCall("share", check)
  end)
end

local function join()
  attempted = true
  local s = stats()
  s.chanAfter = loginAt and math.floor(now() - loginAt) or nil
  note("kein Platz")   -- bis der Beitritt kommt
  if ns.ChannelJoining then ns.ChannelJoining() end   -- der Beitritt kommt vom Addon: danach die Liste lesen (#249)
  if JoinTemporaryChannel then pcall(JoinTemporaryChannel, CHANNEL) end
  ns.After(NO_ANSWER, function()
    ns.SafeCall("share", function()
      local idx = index()
      if idx and stats().chan == "kein Platz" then verify() end
    end)
  end)
end

-- Gilt alles? Sonst weiter warten. Liefert für die Prüfung ohne Spiel den Grund des Wartens.
check = function()
  if not wanted() then note("aus"); return "aus" end
  local b = blocked()
  if b then note(b); return b end
  if index() then verify(); return "drin" end
  if attempted then return "versucht" end
  local why
  local t = now()
  local entries, key = list()
  if key ~= listKey then listKey, listSince = key, t end
  if loading or inCinematic() then why = "Intro"
  elseif not calmSince or t - calmSince < CALM then why = "zu früh"
  elseif not entries[1] or entries[1].id ~= 1 then why = "Platz 1 frei"
  elseif t - (listSince or t) < STABLE then why = "Liste ändert sich"
  elseif ns.Quiet() then why = "Kampf oder Instanz" end
  if why then
    note("wartet")
    schedule()
    return why
  end
  join()
  return "beigetreten"
end
ns.ChannelCheck = function() return check() end

local function calm() calmSince = now() end

ns.On("PLAYER_LOGIN", function()
  loginAt, attempted, waiting, leaving, pwCleared = now(), false, false, false, 0
  calm()
  ns.SafeCall("share", check)
end)
ns.On("PLAYER_ENTERING_WORLD", function(isInitialLogin)
  calm()
  -- beim echten Einloggen gilt keine Sperre der letzten Sitzung mehr; PLAYER_LOGIN hat sie womöglich schon gesehen
  if ns.clean(isInitialLogin) == true and ns.char and ns.char.chanBlock then
    ns.char.chanBlock = nil
    ns.SafeCall("share", check)
  end
end)
ns.On("LOADING_SCREEN_ENABLED", function() loading = true end)
ns.On("LOADING_SCREEN_DISABLED", function() loading = false; calm() end)
ns.On("CINEMATIC_START", function() cinema = true end)
ns.On("CINEMATIC_STOP", function() cinema = false; calm() end)
ns.On("PLAY_MOVIE", function() cinema = true end)
ns.On("STOP_MOVIE", function() cinema = false; calm() end)
ns.On("CHANNEL_UI_UPDATE", function()
  local _, key = list()
  if key ~= listKey then listKey, listSince = key, now() end
  if index() then ns.After(1, function() ns.SafeCall("share", verify) end) end
end)

-- Meldungen des Servers zu unserem Kanal: Grundname an 9. Stelle, sonst „6. ForeverHunterPetsNet“ an 4.
local function ours(chanString, baseName)
  baseName, chanString = ns.clean(baseName), ns.clean(chanString)
  if baseName == CHANNEL then return true end
  return type(chanString) == "string" and (chanString == CHANNEL or chanString:match("^%d+%.%s*(.-)$") == CHANNEL)
end
ns.ChannelOurs = ours   -- für die Mitgliederliste in Core/Comm.lua (#249)

ns.On("CHAT_MSG_CHANNEL_NOTICE", function(kind, _, _, chanString, _, _, _, _, baseName)
  if not ours(chanString, baseName) then return end
  kind = ns.clean(kind)
  if kind == "YOU_CHANGED" or kind == "YOU_JOINED" then
    leaving = false
    stats().chan = index() or stats().chan
    if ns.ChannelJoined then ns.ChannelJoined() end   -- Mitgliederliste anfordern (Core/Comm.lua, #240, #249)
    ns.After(VERIFY, function() ns.SafeCall("share", verify) end)
  elseif kind == "YOU_LEFT" then
    if leaving then leaving = false; return end
    if ns.char then ns.char.chanBlock = "von Hand verlassen" end
    note("von Hand verlassen")
    if ns.ChannelLeft then ns.ChannelLeft() end
  elseif kind == "WRONG_PASSWORD" then
    if ns.char then ns.char.chanBlock = "Passwort" end
    note("Passwort")
  elseif kind == "BANNED" then
    if ns.char then ns.char.chanBlock = "gesperrt" end
    note("gesperrt")
  end
end)

ns.On("CHANNEL_PASSWORD_REQUEST", function(name)
  if ns.clean(name) ~= CHANNEL then return end
  if ns.char then ns.char.chanBlock = "Passwort" end
  note("Passwort")
end)

-- Besitzer geworden: Passwort entfernen, ohne zu prüfen, ob eins gesetzt ist (#239, Ergänzung vom 02.12.2026)
ns.On("CHAT_MSG_CHANNEL_NOTICE_USER", function(kind, who, _, chanString, _, _, _, _, baseName)
  if not ours(chanString, baseName) or ns.clean(kind) ~= "OWNER_CHANGED" then return end
  who = ns.clean(who)
  if type(who) ~= "string" or not (ns.IsMe and ns.IsMe(who)) then return end
  if pwCleared >= PW_MAX or not SetChannelPassword then return end
  pwCleared = pwCleared + 1
  local s = stats()
  s.chanPw = (s.chanPw or 0) + 1
  pcall(SetChannelPassword, CHANNEL, "")
end)

-- Teilen oder Kanal umgeschaltet (Core/Comm.lua, UI/Settings.lua): aus verlässt sofort, an prüft wieder von vorn
function ns.ChannelChanged()
  if not wanted() then
    if index() then
      leaveSelf("aus", false)
    else
      note("aus")
      if ns.ChannelLeft then ns.ChannelLeft() end   -- auch ohne Kanal: Wartendes abbrechen
    end
    return
  end
  if blocked() == "von Hand verlassen" then ns.char.chanBlock = nil end
  attempted = false
  check()
end

-- Zeile für /fhp teilen
local REASONS = {
  ["wartet"] = "waiting", ["aus"] = "switched off", ["Passwort"] = "password", ["gesperrt"] = "banned",
  ["vor Standardkanal"] = "in front of a default channel", ["von Hand verlassen"] = "left by hand",
  ["kein Platz"] = "no slot", ["Prüfung nicht möglich"] = "check not possible",
}
function ns.ChannelStatusText()
  local L, c = ns.L, stats().chan
  if type(c) == "number" then return (L["Channel %s: slot %d"]):format(CHANNEL, c) end
  return (L["Channel %s: not joined (%s)"]):format(CHANNEL, L[REASONS[c] or tostring(c or "waiting")])
end
