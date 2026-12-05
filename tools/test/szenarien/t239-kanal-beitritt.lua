-- #239: Das Addon tritt ForeverHunterPetsNet nur bei, wenn alles gilt (kein Intro, kein Ladebildschirm, 120 s Ruhe,
-- Platz 1 belegt, Kanalliste 10 s unverändert, nicht in Kampf oder Instanz, Teilen und Kanal an), einmal je Login.
-- Steht ein Standardkanal hinter dem eigenen Platz, verlässt es den Kanal. Sperren (von Hand verlassen, Passwort,
-- Standardkanal) überstehen /reload, nicht den Login. Wird man Besitzer, geht das Passwort weg, höchstens dreimal.

local CH = "ForeverHunterPetsNet"
local function std()
  return { { 1, "Allgemein", 1 }, { 2, "Handel", 2 }, { 3, "LokaleVerteidigung", 22 }, { 4, "Handel (lokal)", 46 } }
end
local function step(sec) CLOCK = CLOCK + sec; RunTimers() end
local function wait(sec) for _ = 1, math.ceil(sec / 5) do step(5) end end
local function joins() local n = 0; for _, c in ipairs(JOINED) do if c == CH then n = n + 1 end end; return n end
local function left() local n = 0; for _, c in ipairs(LEFT) do if c == CH then n = n + 1 end end; return n end
local function notice(kind, slot) FireEvent("CHAT_MSG_CHANNEL_NOTICE", kind, "", "", (slot or 5) .. ". " .. CH, "", "", 0, slot or 5, CH) end
local function slot() local id = GetChannelName(CH); return id end
local db
local function fresh(channels, ui)
  CHANNELS, JOINED, LEFT, PASSWORDS = channels, {}, {}, {}
  TIMERS = {}
  ForeverHunterPetsCharDB = {}
  db = { ui = ui or { share = true } }
  Login(db)
  FireEvent("PLAYER_ENTERING_WORLD", true, false)
end
local function chan() return db.shareLog[#db.shareLog].chan end

-- Normalfall: in der Stadt, nach dem Login erst nach 120 s Ruhe, dann einmal
fresh(std())
wait(110)
ok(joins() == 0, "in den ersten 120 s nach dem Login kein Beitritt")
ok(NS.ChannelCheck() == "zu früh", "Grund: zu früh")
wait(30)
ok(joins() == 1 and slot() == 5, "danach genau ein Beitritt, auf den ersten freien Platz (5)")
notice("YOU_CHANGED")
wait(10)
ok(left() == 0 and chan() == 5, "kein Standardkanal dahinter: bleibt, Verlauf nennt Platz 5")
ok(db.shareLog[#db.shareLog].chanAfter >= 120, "Sekunden bis zum Beitritt im Verlauf: " .. tostring(db.shareLog[#db.shareLog].chanAfter))
wait(300)
ok(joins() == 1, "kein zweiter Beitritt")
PRINTED = {}
NS.ShareStatus()
local line = false
for _, p in ipairs(PRINTED) do if p:find("Kanal " .. CH .. ": Platz 5", 1, true) then line = true end end
ok(line, "/fhp teilen nennt den Kanal mit Platz")

-- Intro: keine Plätze, danach kommen alle auf einmal; erst 120 s nach dem Ende und 10 s ruhiger Liste
fresh({})
FireEvent("CINEMATIC_START")
wait(400)
ok(joins() == 0 and NS.ChannelCheck() == "Intro", "während des Intros kein Beitritt")
FireEvent("CINEMATIC_STOP")
CHANNELS = std()
wait(100)
ok(joins() == 0, "100 s nach dem Intro noch kein Beitritt")
wait(40)
ok(joins() == 1, "danach Beitritt")

-- Platz 1 frei (etwa auf einer Flugreise): wartet
fresh({ { 2, "Handel", 2 } })
wait(400)
ok(joins() == 0 and NS.ChannelCheck() == "Platz 1 frei", "ohne Platz 1 kein Beitritt")
-- Liste ändert sich: erst nach 10 s Ruhe
CHANNELS = std()
FireEvent("CHANNEL_UI_UPDATE")
ok(NS.ChannelCheck() == "Liste ändert sich", "gerade geänderte Liste: warten")
wait(20)
ok(joins() == 1, "nach 10 s ruhiger Liste Beitritt")

-- Ladebildschirm
fresh(std())
FireEvent("LOADING_SCREEN_ENABLED")
wait(400)
ok(joins() == 0, "während des Ladebildschirms kein Beitritt")
FireEvent("LOADING_SCREEN_DISABLED")
wait(60)
ok(joins() == 0, "kurz nach dem Ladebildschirm kein Beitritt")
wait(80)
ok(joins() == 1, "120 s nach dem Ladebildschirm Beitritt")

-- Kampf und Instanz
fresh(std())
InCombatLockdown = function() return true end
wait(400)
ok(joins() == 0 and NS.ChannelCheck() == "Kampf oder Instanz", "im Kampf kein Beitritt")
InCombatLockdown = function() return false end
IsInInstance = function() return true end
wait(50)
ok(joins() == 0, "in der Instanz kein Beitritt")
IsInInstance = function() return false end
wait(10)
ok(joins() == 1, "draußen Beitritt")

-- Teilen aus, Kanal aus
fresh(std(), { share = false })
wait(400)
ok(joins() == 0, "Teilen aus: nie beitreten")
fresh(std(), { share = true, shareChannel = false })
wait(400)
ok(joins() == 0, "Kanal aus: nie beitreten")

-- ein Versuch je Login, auch wenn er nichts bringt
local realJoin = JoinTemporaryChannel
JoinTemporaryChannel = function(name) JOINED[#JOINED + 1] = name end
fresh(std())
wait(600)
ok(joins() == 1 and chan() == "kein Platz", "ein Versuch, ohne Platz: kein zweiter, Grund im Verlauf")
JoinTemporaryChannel = realJoin

-- Standardkanal hinter dem eigenen Platz: verlassen und für die Sitzung sperren
fresh(std())
wait(140)
notice("YOU_CHANGED")
wait(10)
CHANNELS[#CHANNELS + 1] = { 6, "Neuer Standard", 1 }
FireEvent("CHANNEL_UI_UPDATE")
RunTimers()
ok(left() == 1 and ForeverHunterPetsCharDB.chanBlock == "vor Standardkanal", "Standardkanal dahinter: verlassen und gesperrt")
notice("YOU_LEFT")
ok(ForeverHunterPetsCharDB.chanBlock == "vor Standardkanal", "das eigene Verlassen gilt nicht als „von Hand“")
-- /reload: Sperre bleibt
Login(db)
FireEvent("PLAYER_ENTERING_WORLD", false, true)
wait(400)
ok(joins() == 1 and chan() == "vor Standardkanal", "nach /reload weiter gesperrt, Grund im Verlauf")

-- Von Hand verlassen: gilt über /reload, nicht über den Login
fresh(std())
wait(140)
notice("YOU_CHANGED")
LeaveChannelByName(CH)
notice("YOU_LEFT")
ok(ForeverHunterPetsCharDB.chanBlock == "von Hand verlassen", "von Hand verlassen gesperrt")
Login(db)
FireEvent("PLAYER_ENTERING_WORLD", false, true)
wait(400)
ok(joins() == 1, "nach /reload kein neuer Beitritt")
Login(db)
FireEvent("PLAYER_ENTERING_WORLD", true, false)
ok(ForeverHunterPetsCharDB.chanBlock == nil, "beim Login ist die Sperre weg")
wait(140)
ok(joins() == 2, "nach dem Login wieder ein Beitritt")

-- /reload im Kanal: der Kanal bleibt, kein neuer Beitritt
Login(db)
FireEvent("PLAYER_ENTERING_WORLD", false, true)
wait(400)
ok(joins() == 2 and chan() == 5, "nach /reload im Kanal gefunden, kein neuer Beitritt")

-- Passwort: kein zweiter Versuch
fresh(std())
JoinTemporaryChannel = function(name) JOINED[#JOINED + 1] = name end
wait(140)
FireEvent("CHANNEL_PASSWORD_REQUEST", CH)
notice("WRONG_PASSWORD")
wait(600)
ok(joins() == 1 and ForeverHunterPetsCharDB.chanBlock == "Passwort" and chan() == "Passwort", "Passwort: gesperrt, kein zweiter Versuch")
JoinTemporaryChannel = realJoin

-- Besitzer geworden: Passwort entfernen, höchstens dreimal, nur für einen selbst und unseren Kanal
fresh(std())
wait(140)
notice("YOU_CHANGED")
local function owner(who, base) FireEvent("CHAT_MSG_CHANNEL_NOTICE_USER", "OWNER_CHANGED", who, "", "5. " .. (base or CH), "", "", 0, 5, base or CH) end
owner("Anderer Spieler")
owner("Test Realm", "AndererKanal")
ok(#PASSWORDS == 0, "fremder Besitzer oder fremder Kanal: nichts")
for _ = 1, 5 do owner("Test Realm") end
ok(#PASSWORDS == 3 and PASSWORDS[1] == CH .. "=", "eigener Besitz: Passwort entfernt, höchstens dreimal")
ok(db.shareLog[#db.shareLog].chanPw == 3, "im Verlauf gezählt")
SECRETS["geheimer Name"] = true
owner("geheimer Name")
ok(#PASSWORDS == 3, "geheimer Name: nichts, kein Fehler")

-- Ausschalten verlässt sofort, Einschalten tritt wieder bei
db.ui.share = false
NS.ShareChanged()
ok(left() == 1 and chan() == "aus", "Teilen aus: Kanal sofort verlassen")
notice("YOU_LEFT")
ok(ForeverHunterPetsCharDB.chanBlock == nil, "eigenes Verlassen sperrt nicht")
db.ui.share = true
NS.ShareChanged()
wait(30)
ok(joins() == 2, "Teilen wieder an: neuer Beitritt")

-- Prüfung nicht möglich: im Zweifel raus
fresh(std())
wait(140)
notice("YOU_CHANGED")
local real = C_ChatInfo.GetChannelInfoFromIdentifier
CHANNELS[#CHANNELS + 1] = { 6, "Kaputt", 0 }
C_ChatInfo.GetChannelInfoFromIdentifier = function() error("kaputt") end
FireEvent("CHANNEL_UI_UPDATE")
RunTimers()
ok(left() == 1 and ForeverHunterPetsCharDB.chanBlock == "Prüfung nicht möglich", "Fehler bei der Prüfung: verlassen")
C_ChatInfo.GetChannelInfoFromIdentifier = real

-- nichts davon trägt Namen in die SavedVariables
local function hasName(t, seen)
  seen = seen or {}
  if seen[t] then return false end
  seen[t] = true
  for k, v in pairs(t) do
    if v == "Anderer Spieler" or k == "Anderer Spieler" then return true end
    if type(v) == "table" and hasName(v, seen) then return true end
  end
  return false
end
ok(not hasName(db) and not hasName(ForeverHunterPetsCharDB), "keine fremden Namen gespeichert")
