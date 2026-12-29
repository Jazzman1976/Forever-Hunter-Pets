-- #242: Fenster „Neue Version“. Nach einem Update sieht ein bestehender Charakter beim Öffnen einmal je Konto, was neu
-- ist; ganz neue Spieler und neue Charaktere nicht für diese Version (die Startansicht verbraucht es nicht). Verglichen
-- wird nur Major.Minor.Patch, eine Beta wie ihre Zielversion. Hotfixes ohne Punkte zeigen nichts. /fhp neu zeigt es
-- jederzeit. Es kündigt nie eine neuere Version oder Beta an, auch nicht aus dem Gruß eines anderen.
-- lädt: UI/Widgets.lua UI/ModeDialog.lua UI/WhatsNew.lua
local L = NS.L
local de = NS.Locales.deDE

local plainCreateFrame = CreateFrame
local news
function CreateFrame(kind, name, ...)
  local f = plainCreateFrame(kind, name, ...)
  if name == "ForeverHunterPetsNewsDialog" then news = f end
  return f
end
local function shown() local v = NS.NewsShown(); return v and table.concat(v, ",") or nil end
local function close() if news then news:Hide() end end

-- Texte übersetzt, höchstens fünf Punkte je Version
for _, e in ipairs(NS.NEWS) do
  ok(#e.items >= 1 and #e.items <= 5, "höchstens fünf Punkte: " .. e.v)
  for _, item in ipairs(e.items) do ok(de[item] ~= nil, "übersetzt: " .. item:sub(1, 40)) end
end
ok(de["What's new in Forever Hunter Pets"] and de["Got it"] == "Verstanden", "Titel und Knopf übersetzt")
ok(NS.VersionCore("1.5.0-beta.2") == "1.5.0" and NS.CompareVersions("1.5.0-beta.1", "1.5.0") == 0
  and NS.CompareVersions("1.4.0", "1.5.0") == -1 and NS.CompareVersions("1.10.0", "1.9.0") == 1, "Versionen vergleichen")

local function login(db, char, version)
  NS.version = version or "1.5.0"
  ForeverHunterPetsDB = db
  ForeverHunterPetsCharDB = char
  FireEvent("ADDON_LOADED", "Forever-Hunter-Pets")
  FireEvent("PLAYER_LOGIN")
  close()
  return ForeverHunterPetsDB
end

-- ganz neuer Spieler: Startansicht, nie „Neue Version“ für diese Version
local db = login(nil, nil)
ok(db.newsSeen == "1.5.0", "neuer Spieler: diese Version gilt als gesehen")
NS.ShowModeDialog()
ok(ForeverHunterPetsCharDB.newsBase == "1.5.0", "Startansicht merkt die Version des Charakters")
NS.SetMode(true)
ok(NS.MaybeNews() == false and shown() == nil, "neuer Spieler: kein Fenster")

-- bestehendes Konto von vor 1.5.0 (ohne newsSeen), neuer Charakter: Startansicht, kein Fenster, nichts verbraucht
db = login({ ui = { share = true } }, {})
ok(db.newsSeen == nil, "bestehendes Konto: nichts gesehen")
NS.ShowModeDialog()
NS.SetMode(true)
ok(NS.MaybeNews() == false and shown() == nil and db.newsSeen == nil, "neuer Charakter: kein Fenster, verbraucht nichts")

-- bestehender Charakter nach dem Update: Fenster mit 1.5.0, danach gesehen
local oldChar = { modeChosen = true, discover = true }
login(db, oldChar)
ok(NS.ModeChosen(), "bestehender Charakter hat einen Modus")
NS.TourStep = function() return 1 end
ok(NS.MaybeNews() == false and db.newsSeen == nil, "läuft die Tour: erst beim nächsten Öffnen")
NS.TourStep = function() return nil end
ok(NS.MaybeNews() == true and shown() == "1.5.0", "bestehender Charakter: Fenster mit 1.5.0")
ok(db.newsSeen == "1.5.0", "beim Zeigen als gesehen gemerkt")
ok(table.concat(UISpecialFrames, ","):find("ForeverHunterPetsNewsDialog"), "ESC schließt das Fenster")
close()
ok(NS.MaybeNews() == false and shown() == nil, "zweites Öffnen: nichts")

-- weiterer bestehender Charakter nach demselben Update: nichts
login(db, { modeChosen = true, discover = false })
ok(NS.MaybeNews() == false and shown() == nil, "weiterer Charakter: nichts")

-- Beta zählt wie ihre Zielversion
db = login({ newsSeen = "1.4.0" }, { modeChosen = true }, "1.5.0-beta.1")
ok(NS.MaybeNews() == true and shown() == "1.5.0" and db.newsSeen == "1.5.0", "Beta 1.5.0-beta.1 zeigt die Punkte von 1.5.0")
close()
login(db, { modeChosen = true }, "1.5.0")
ok(NS.MaybeNews() == false and shown() == nil, "Release derselben Zielversion: nicht noch einmal")

-- Hotfix ohne Punkte: kein Fenster, still gemerkt; /fhp neu zeigt die letzte Version mit Punkten
login(db, { modeChosen = true }, "1.5.1")
ok(NS.MaybeNews() == false and shown() == nil and db.newsSeen == "1.5.1", "Hotfix: kein Fenster, still als gesehen gemerkt")
SlashCmdList.FOREVERHUNTERPETS("neu")
ok(shown() == "1.5.0" and db.newsSeen == "1.5.1", "/fhp neu: letzte Version mit Punkten, ändert nichts")
close()
SlashCmdList.FOREVERHUNTERPETS("news")
ok(shown() == "1.5.0", "/fhp news ebenso")
close()

-- /fhp neu für einen neuen Charakter und bei schon gesehener Version
db = login({ newsSeen = "1.5.0" }, {}, "1.5.0")
SlashCmdList.FOREVERHUNTERPETS("neu")
ok(shown() == "1.5.0", "/fhp neu auch für einen neuen Charakter und bei gesehener Version")
close()

-- #255: Update von 1.5.1 auf 1.6.0 zeigt nur 1.6.0, ein Sprung von 1.4.0 beide, neueste zuerst
db = login({ newsSeen = "1.5.1" }, { modeChosen = true }, "1.6.0")
ok(NS.MaybeNews() == true and shown() == "1.6.0" and db.newsSeen == "1.6.0", "1.5.1 → 1.6.0: Punkte von 1.6.0")
close()
db = login({ newsSeen = "1.4.0" }, { modeChosen = true }, "1.6.0")
ok(NS.MaybeNews() == true and shown() == "1.6.0,1.5.0", "1.4.0 → 1.6.0: 1.6.0 und 1.5.0: " .. tostring(shown()))
close()

-- #264: Update von 1.6.0 auf 1.7.0 zeigt nur 1.7.0, ein Sprung von 1.5.1 beide, neueste zuerst
db = login({ newsSeen = "1.6.0" }, { modeChosen = true }, "1.7.0")
ok(NS.MaybeNews() == true and shown() == "1.7.0" and db.newsSeen == "1.7.0", "1.6.0 → 1.7.0: Punkte von 1.7.0")
close()
db = login({ newsSeen = "1.5.1" }, { modeChosen = true }, "1.7.0")
ok(NS.MaybeNews() == true and shown() == "1.7.0,1.6.0", "1.5.1 → 1.7.0: 1.7.0 und 1.6.0: " .. tostring(shown()))
close()

-- #284: Update von 1.7.0 auf 1.8.0 zeigt nur 1.8.0, ein Sprung von 1.6.0 beide, neueste zuerst
db = login({ newsSeen = "1.7.0" }, { modeChosen = true }, "1.8.0")
ok(NS.MaybeNews() == true and shown() == "1.8.0" and db.newsSeen == "1.8.0", "1.7.0 → 1.8.0: Punkte von 1.8.0")
close()
db = login({ newsSeen = "1.6.0" }, { modeChosen = true }, "1.8.0")
ok(NS.MaybeNews() == true and shown() == "1.8.0,1.7.0", "1.6.0 → 1.8.0: 1.8.0 und 1.7.0: " .. tostring(shown()))
close()

-- #305: Update von 1.8.0 auf 1.9.0 zeigt nur 1.9.0, ein Sprung von 1.7.0 beide, neueste zuerst
db = login({ newsSeen = "1.8.0" }, { modeChosen = true }, "1.9.0")
ok(NS.MaybeNews() == true and shown() == "1.9.0" and db.newsSeen == "1.9.0", "1.8.0 → 1.9.0: Punkte von 1.9.0")
close()
db = login({ newsSeen = "1.7.0" }, { modeChosen = true }, "1.9.0")
ok(NS.MaybeNews() == true and shown() == "1.9.0,1.8.0", "1.7.0 → 1.9.0: 1.9.0 und 1.8.0: " .. tostring(shown()))
close()

-- #305: höchstens 10 Punkte, dann ein Hinweis auf die Projektseite; von 1.7.0 sind es nur 8
db = login({ newsSeen = "1.5.0" }, { modeChosen = true }, "1.9.0")
ok(NS.MaybeNews() == true and shown() == "1.9.0,1.8.0,1.7.0" and news.items == 10, "1.5.0 → 1.9.0: 10 Punkte aus drei Versionen: " .. tostring(shown()))
ok(news.more:IsShown() and news.more:GetText():find("curseforge.com/wow/addons/forever-hunter-pets", 1, true), "mehr als 10: Hinweis auf die Projektseite")
close()
db = login({ newsSeen = "1.7.0" }, { modeChosen = true }, "1.9.0")
ok(NS.MaybeNews() == true and news.items == 8 and not news.more:IsShown(), "1.7.0 → 1.9.0: 8 Punkte, kein Hinweis")
close()

-- #327: 1.10.0 ist neuer als 1.9.0, auch mit zweistelliger Mitte; ein Sprung von 1.8.0 zeigt beide, neueste zuerst
db = login({ newsSeen = "1.9.0" }, { modeChosen = true }, "1.10.0")
ok(NS.MaybeNews() == true and shown() == "1.10.0" and db.newsSeen == "1.10.0", "1.9.0 → 1.10.0: Punkte von 1.10.0")
close()
ok(NS.MaybeNews() == false, "danach nicht noch einmal")
db = login({ newsSeen = "1.8.0" }, { modeChosen = true }, "1.10.0")
ok(NS.MaybeNews() == true and shown() == "1.10.0,1.9.0", "1.8.0 → 1.10.0: 1.10.0 und 1.9.0: " .. tostring(shown()))
close()

-- ältere Version ohne Punkte: Chatzeile
login({}, { modeChosen = true }, "1.4.0")
PRINTED = {}
SlashCmdList.FOREVERHUNTERPETS("neu")
ok(shown() == nil and PRINTED[1] and PRINTED[1]:find(de["There is nothing new to show for this version."], 1, true), "ohne Punkte: Chatzeile statt Fenster")

-- ein Gruß mit höherer Version oder Beta öffnet nichts und ändert nichts
db = login({ ui = { share = true }, newsSeen = "1.5.0" }, { modeChosen = true }, "1.5.0")
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.6.0-beta.1;3", "GUILD", "Anderer Spieler")
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;2.0.0;3", "WHISPER", "Noch Einer")
for _ = 1, 20 do RunTimers() end
ok(shown() == nil and db.newsSeen == "1.5.0" and NS.MaybeNews() == false, "höhere Version im Gruß: kein Fenster, nichts geändert")

-- Hilfe nennt den Befehl
PRINTED = {}
SlashCmdList.FOREVERHUNTERPETS("hilfe")
ok(PRINTED[1] and PRINTED[1]:find("/fhp neu", 1, true), "Hilfe nennt /fhp neu")
