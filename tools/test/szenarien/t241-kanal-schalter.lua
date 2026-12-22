-- #241: Eigener Haken für den Kanal unter „Beobachtungen teilen“, Standard an. Aus verlässt den Kanal sofort und
-- bricht Wartendes ab, an tritt nach denselben Regeln wieder bei; wer Teilen aus hat, tritt nie bei. Das Start-Fenster
-- nennt den Kanal, solange er an ist.
-- lädt: UI/Widgets.lua UI/ModeDialog.lua
local L = NS.L
local de = NS.Locales.deDE
local CH = "ForeverHunterPetsNet"

-- Texte des Start-Fensters merken (die nachgebildete API kennt keine Kinder)
local plainCreateFrame = CreateFrame
local made = {}
function CreateFrame(...)
  local f = plainCreateFrame(...)
  made[#made + 1] = f
  return f
end
local START = "To find other players, the addon joins the channel ForeverHunterPetsNet. Your character name is visible there; the data is whispered invisibly, and only a short code is stored."
local BOTH, ONE = "You can switch off both in the settings.", "You can switch this off in the settings."
local SHARING = "Teilen ist an:"   -- Anfang des Absatzes zum Teilen (deutscher Client im Test)
local function shareText()
  for _, f in ipairs(made) do
    if type(f.text) == "string" and f.text:find(SHARING, 1, true) then return f.text, f end
  end
end

ok(de[START] ~= nil and de[BOTH] ~= nil and de[ONE] ~= nil and de["Also share via the channel"] == "Auch über den Kanal teilen",
  "Texte zum Kanal übersetzt")

CHANNELS = { { 1, "Allgemein", 1 }, { 2, "Handel", 2 }, { 3, "LokaleVerteidigung", 22 }, { 4, "Handel (lokal)", 46 } }
local function wait(sec) for _ = 1, math.ceil(sec / 5) do CLOCK = CLOCK + 5; RunTimers() end end
local function joins() local n = 0; for _, c in ipairs(JOINED) do if c == CH then n = n + 1 end end; return n end

ForeverHunterPetsCharDB = {}
local db = {}
Login(db)
FireEvent("PLAYER_ENTERING_WORLD", true, false)
ok(db.ui.share == true and db.ui.shareChannel == true, "Standard: Teilen und Kanal an")
wait(140)
ok(joins() == 1 and GetChannelName(CH) == 5, "mit beiden Haken beigetreten")

-- Start-Fenster nennt den Kanal
NS.ShowModeDialog()
local text = shareText()
ok(text and text:find(L[START], 1, true), "Start-Fenster nennt den Kanal")
ok(text:find(L[BOTH], 1, true) and not text:find(L[ONE], 1, true), "Kanal an: „Beides“ lässt sich ausschalten (#303)")

-- Kanal aus: sofort verlassen, Wartendes aus dem Kanal fällt weg, keine Sperre für die Sitzung
FireEvent("CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", "5. " .. CH, "", "", 0, 5, CH)
wait(10)   -- Mitgliederliste angefordert (#249), ein Teil kommt, fertig ist sie noch nicht
FireEvent("CHAT_MSG_CHANNEL_LIST", "Jemand Anwesend", "", "", "5. " .. CH, "", "", 0, 5, CH)
db.ui.shareChannel = false
NS.ChannelChanged()
FireEvent("CHAT_MSG_CHANNEL_NOTICE", "YOU_LEFT", "", "", "5. " .. CH, "", "", 0, 5, CH)
local SENT = {}
C_ChatInfo.SendAddonMessage = function(_, msg, kind, target) SENT[#SENT + 1] = target; return 0 end
for _ = 1, 50 do RunTimers() end
ok(GetChannelName(CH) == 0 and db.shareLog[#db.shareLog].chan == "aus", "Kanal aus: sofort verlassen")
ok(ForeverHunterPetsCharDB.chanBlock == nil, "keine Sperre durch das eigene Verlassen")
local greetedPresent = false
for _, t in ipairs(SENT) do if t == "Jemand Anwesend" then greetedPresent = true end end
ok(not greetedPresent, "die angefangene Liste fällt weg, niemand aus ihr gegrüßt")
wait(400)
ok(joins() == 1, "Kanal aus: kein neuer Beitritt")
NS.ShowModeDialog()
text = shareText()
ok(text and not text:find(L[START], 1, true), "Start-Fenster ohne den Satz zum Kanal")
ok(text and text:find(L[ONE], 1, true) and not text:find(L[BOTH], 1, true), "Kanal aus: „Das“ lässt sich ausschalten (#303)")

-- wieder an: tritt nach denselben Regeln bei (die Wartezeit seit dem Login ist um)
db.ui.shareChannel = true
NS.ChannelChanged()
wait(20)
ok(joins() == 2, "Kanal wieder an: neuer Beitritt")

-- von Hand verlassen, dann der Haken aus und an: die Sperre fällt weg
FireEvent("CHAT_MSG_CHANNEL_NOTICE", "YOU_CHANGED", "", "", "5. " .. CH, "", "", 0, 5, CH)
LeaveChannelByName(CH)
FireEvent("CHAT_MSG_CHANNEL_NOTICE", "YOU_LEFT", "", "", "5. " .. CH, "", "", 0, 5, CH)
ok(ForeverHunterPetsCharDB.chanBlock == "von Hand verlassen", "von Hand verlassen")
db.ui.shareChannel = false
NS.ChannelChanged()
db.ui.shareChannel = true
NS.ChannelChanged()
wait(20)
ok(ForeverHunterPetsCharDB.chanBlock == nil and joins() == 3, "Haken wieder an hebt „von Hand verlassen“ auf")

-- andere Sperren bleiben
ForeverHunterPetsCharDB.chanBlock = "Passwort"
LeaveChannelByName(CH)
db.ui.shareChannel = false
NS.ChannelChanged()
db.ui.shareChannel = true
NS.ChannelChanged()
wait(400)
ok(joins() == 3 and ForeverHunterPetsCharDB.chanBlock == "Passwort", "Passwort-Sperre bleibt bis zum Login")

-- Teilen aus: Start-Fenster ohne den Absatz, nie beitreten
db.ui.share = false
NS.ShareChanged()
NS.ShowModeDialog()
local _, f = shareText()
ok(f and f.shown == false, "Teilen aus: Absatz zum Teilen ausgeblendet")
