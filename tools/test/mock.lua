-- Forever Hunter Pets · nachgebildete WoW-API für die Prüfung ohne Spiel (tools/test/run.mjs)
-- Nur, was die Dateien aus Core/, Locales/ und Data/ beim Laden und in den Szenarien brauchen. Zeit, Uhr und
-- Timer stellt das Szenario selbst: NOW (time), CLOCK (GetTime), RunTimers().
NS = {}

-- Lua 5.3 (fengari) kennt %x nur für ganze Zahlen; das Addon hasht mit Zahlen bis 2^32
local fmt = string.format
string.format = function(f, ...)
  if f == "%08x" then
    local h = ...
    local hi, lo = math.floor(h / 65536), h % 65536
    return fmt("%04x%04x", hi, lo)
  end
  return fmt(f, ...)
end

-- Frames: Skripte und Ereignisse; für UI-Dateien, die ein Szenario mitlädt (#120), auch Sichtbarkeit, Wert
-- und Text. Create… (Texturen, Schriften) liefert wieder einen Frame, alle anderen Methoden tun nichts.
local frames = {}
local frameMT = { __index = function(t, k)
  -- nur Methoden (großer Anfangsbuchstabe) sind nachgebildet; eigene Felder des Addons sind wie im Spiel nil (#131)
  if type(k) ~= "string" or not k:match("^%u") then return nil end
  if k:sub(1, 6) == "Create" then return function() return CreateFrame() end end
  return function(self, ...)
    if k == "SetScript" then local s, fn = ...; self.scripts[s] = fn end
    -- HookScript hängt sich hinter ein vorhandenes Skript (#294)
    if k == "HookScript" then
      local s, fn = ...
      local old = self.scripts[s]
      self.scripts[s] = old and function(...) old(...); fn(...) end or fn
    end
    if k == "RegisterEvent" then local e = ...; self.events[e] = true end
    if k == "Show" then self.shown = true end
    if k == "Hide" then self.shown = false end
    if k == "SetShown" then self.shown = (...) and true or false end
    if k == "IsShown" then return self.shown ~= false end
    if k == "SetValue" then self.value = ... end
    if k == "SetText" then self.text = ... end
    if k == "GetText" then return self.text end
    if k == "SetAlpha" then self.alpha = ... end
    if k == "GetAlpha" then return self.alpha or 1 end
    if k == "GetFrameLevel" then return 1 end
    -- Maße für Dialoge, deren Höhe den Texten folgt (#177): ohne Schrift im Test immer 0
    if k:match("^Get.*Height$") or k:match("^Get.*Width$") then return 0 end
  end end }
-- Modellrahmen (#289, #291): CREATURES[NPC-ID] = displayID, die der Client zu einer NPC-ID kennt; fehlt sie, lädt
-- SetCreature nichts (Tier nicht im Kreaturen-Cache). Geladen wird erst mit LoadModels(), wie im Client mit Verzögerung:
-- dann stehen Nummer und Modelldatei im Rahmen, und OnModelLoaded feuert. Ohne Laden nennt GetDisplayInfo 0 bzw. die
-- Nummer des vorigen Modells. MODELS zählt die angelegten Rahmen.
CREATURES, MODELS = {}, {}
local loading = {}
local function playerModel(f)
  f.disp, f.file = 0, 0
  MODELS[#MODELS + 1] = f
  f.GetDisplayInfo = function(self) return self.disp end
  f.GetModelFileID = function(self) return self.file end
  f.SetCreature = function(self, id)
    if CREATURES[id] then loading[#loading + 1] = { self, CREATURES[id] } end
  end
  f.SetDisplayInfo = function(self, d) loading[#loading + 1] = { self, d } end
  f.SetFacing = function(self, v) self.facing = v end
  f.SetCamDistanceScale = function(self, v) self.cam = v end
  f.FreezeAnimation = function(self) self.frozen = true end
  f.SetPaused = function(self, on) self.paused = on end
  f.ClearModel = function() end
end
function LoadModels()
  local l = loading
  loading = {}
  for _, x in ipairs(l) do
    local f, d = x[1], x[2]
    f.disp, f.file = d, 100000 + d
    if f.scripts.OnModelLoaded then f.scripts.OnModelLoaded(f) end
  end
end
function CreateFrame(kind)
  local f = setmetatable({ scripts = {}, events = {} }, frameMT)
  frames[#frames + 1] = f
  if kind == "PlayerModel" then playerModel(f) end
  return f
end
UIParent = CreateFrame()
UISpecialFrames = {}   -- Fenster, die ESC schließt
function FireEvent(e, ...)
  for _, f in ipairs(frames) do
    if f.events[e] and f.scripts.OnEvent then f.scripts.OnEvent(f, e, ...) end
  end
end

NOW = 1792500000
function time() return NOW end
CLOCK = 1000
function GetTime() return CLOCK end
TIMERS = {}
C_Timer = { After = function(s, fn) TIMERS[#TIMERS + 1] = fn end, NewTicker = function() return { Cancel = function() end } end }
function RunTimers() local t = TIMERS; TIMERS = {}; for _, fn in ipairs(t) do pcall(fn) end end

function GetLocale() return "deDE" end
function UnitFullName() return "Test", "Realm" end
function GetNormalizedRealmName() return "Realm" end
function InCombatLockdown() return false end
-- geheime Werte (Kampf, Instanz): Ein Szenario trägt Werte in SECRETS ein, ns.clean macht daraus nil
SECRETS = {}
function issecretvalue(v) return v ~= nil and SECRETS[v] == true end
function IsInInstance() return false end
function strsplit(sep, s)
  local out = {}
  for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
  return table.unpack(out)
end
SlashCmdList = {}
PRINTED = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) PRINTED[#PRINTED + 1] = m end }
C_Spell = { GetSpellName = function(id) return "Zauber " .. id end, GetSpellSubtext = function() return nil end }
-- Textvorlagen des Clients für „nicht online“ (#28, #233)
ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."
ERR_FRIEND_OFFLINE_S = "%s has gone offline."
C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end, SendAddonMessage = function() return true end }

-- Kanalliste (#239): CHANNELS = { { id, name, zone } … } nach Platz; zone > 0 heißt Standardkanal. Leer heißt: noch
-- keine Plätze (wie im Intro), das Addon tritt dann nie bei. Ein Beitritt nimmt den ersten freien Platz hinter allen
-- (wie in der Probe #238), JOINED und LEFT zählen mit; Meldungen des Servers feuert das Szenario selbst.
CHANNELS, JOINED, LEFT, PASSWORDS = {}, {}, {}, {}
function GetChannelList()
  local out = {}
  for _, c in ipairs(CHANNELS) do out[#out + 1] = c[1]; out[#out + 1] = c[2]; out[#out + 1] = false end
  return table.unpack(out)
end
function GetChannelName(name)
  for _, c in ipairs(CHANNELS) do if c[2] == name then return c[1], c[2] end end
  return 0, nil
end
function JoinTemporaryChannel(name)
  JOINED[#JOINED + 1] = name
  local last = 0
  for _, c in ipairs(CHANNELS) do last = math.max(last, c[1]) end
  CHANNELS[#CHANNELS + 1] = { last + 1, name, 0 }
end
function LeaveChannelByName(name)
  for i, c in ipairs(CHANNELS) do
    if c[2] == name then table.remove(CHANNELS, i); LEFT[#LEFT + 1] = name; return end
  end
end
function SetChannelPassword(name, pw) PASSWORDS[#PASSWORDS + 1] = name .. "=" .. pw end
-- Mitgliederliste (#249): ListChannelByName zählt nur mit (LISTED), die Teile der Liste feuert das Szenario selbst als
-- CHAT_MSG_CHANNEL_LIST. Filter für Chatfenster stehen in CHAT_FILTERS; ChatShows fragt sie wie ein Chatfenster.
LISTED = {}
function ListChannelByName(name) LISTED[#LISTED + 1] = name end
CHAT_FILTERS = {}
function ChatFrame_AddMessageEventFilter(event, fn)
  CHAT_FILTERS[event] = CHAT_FILTERS[event] or {}
  table.insert(CHAT_FILTERS[event], fn)
end
function ChatShows(event, ...)
  for _, fn in ipairs(CHAT_FILTERS[event] or {}) do
    if fn(DEFAULT_CHAT_FRAME, event, ...) then return false end
  end
  return true
end
C_ChatInfo.GetChannelInfoFromIdentifier = function(name)
  for _, c in ipairs(CHANNELS) do if c[2] == name then return { zoneChannelID = c[3] } end end
  return nil
end

-- Fehler, die das Addon über ns.SafeCall meldet (run.mjs leitet ns.ReportError hierher)
ERRORS = {}

-- Prüfung: zählt für die Zusammenfassung, bricht das Szenario beim ersten Fehler ab
CHECKS = 0
function ok(cond, msg)
  if not cond then error("FEHLER: " .. msg, 2) end
  CHECKS = CHECKS + 1
  print("  ok  " .. msg)
end

-- Einloggen mit diesem Speicher (ForeverHunterPetsDB)
function Login(db)
  ForeverHunterPetsDB = db or {}
  FireEvent("ADDON_LOADED", "Forever-Hunter-Pets")
  FireEvent("PLAYER_LOGIN")
end

-- Haken an Funktionen und Methoden (#278): erst das Original, dann der Haken, Ergebnis des Originals
function hooksecurefunc(t, name, fn)
  if type(t) == "string" then t, name, fn = _G, t, name end
  local orig = t[name]
  t[name] = function(...)
    local r = table.pack(orig(...))
    fn(...)
    return table.unpack(r, 1, r.n)
  end
end

-- Rückfragen des Spiels (#179): StaticPopup_Show merkt sich den Namen, das Szenario klickt selbst
StaticPopupDialogs = {}
POPUPS = {}
function StaticPopup_Show(name) POPUPS[#POPUPS + 1] = name end
