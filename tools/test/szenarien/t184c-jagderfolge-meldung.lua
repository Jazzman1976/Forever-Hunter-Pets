-- #184: Meldung eines Jagderfolgs. Eben Geschafftes einzeln, Nachgetragenes in einem Banner (genau einer: sein Name,
-- keiner: nichts), nie im Kampf; Klick öffnet den Reiter; ohne die Vorlage des Clients bleiben Ton und Chatzeile.
-- lädt: UI/Widgets.lua UI/Feats.lua UI/FeatAlert.lua UI/Main.lua
local D = NS.Data
C_Map = { GetMapInfo = function(id) return { name = "Zone " .. id } end }
GameFontBlackTiny, GameFontNormal, GameFontNormalSmall = {}, {}, {}
local loaded, systems, alerts, sounds = 0, 0, {}, {}
AchievementFrame_LoadUI = function() loaded = loaded + 1 end
PlaySound = function(id, channel) sounds[#sounds + 1] = id .. channel end
local setUp
AlertFrame = { AddQueuedAlertFrameSubSystem = function(_, template, fn, visible, queued)
  assert(template == "AchievementAlertFrameTemplate" and visible == 2 and queued == 6)
  systems = systems + 1
  setUp = fn
  return { AddAlert = function(_, a)
    local f = CreateFrame()
    f.Unlocked, f.Name, f.Shield, f.Icon = CreateFrame(), CreateFrame(), CreateFrame(), CreateFrame()
    f.Shield.Points, f.Shield.Icon, f.Icon.Texture = CreateFrame(), CreateFrame(), CreateFrame()
    f.Icon.Texture.SetTexture = function(self, t) self.tex = t end
    if fn(f, a) then alerts[#alerts + 1] = f end
  end }
end }
local function reset() alerts, sounds = {}, {}; for i = #PRINTED, 1, -1 do PRINTED[i] = nil end end
local function chat(s)
  for _, p in ipairs(PRINTED) do if p:find(s, 1, true) then return true end end
  return false
end

local list = {}
for npc, zones in pairs(D.coords) do
  local map = next(zones)
  if D.beasts[npc] and D.beasts[npc].cls == 0 and not NS.Blocked(npc, map) then list[#list + 1] = { npc, map } end
end
table.sort(list, function(x, y) return x[1] < y[1] end)
local loc, lore = {}, {}
for i = 1, 25 do loc[list[i][1]] = { [list[i][2]] = "AA" }; lore[list[i][1]] = true end
ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = loc, seenIn = {}, lore = lore }
Login({ loc = loc, seenIn = {}, lore = lore })
ok(loaded == 0 and systems == 0, "vor der ersten Meldung nichts angelegt")

-- ---- gesammelt ----
reset()
RunTimers()
local n, points = 0, 0
for _, f in ipairs(NS.Feats()) do if NS.FeatDone(f.id) then n = n + 1; points = points + f.points end end
ok(n > 1 and #alerts == 1, n .. " nachgetragene in einem Banner")
local a = alerts[1]
ok(loaded == 1 and systems == 1, "Oberfläche geladen, eine Warteschlange")
ok(a.Unlocked.text == "Jagderfolg" and a.Name.text == n .. " Jagderfolge nachgetragen", "Kopfzeile und Name: " .. a.Name.text)
ok(a.Shield.Points.text == points and a.Icon.Texture.tex == NS.FEATS_ICON and a.duration == 8, "Summe im Wappen, Jagdhorn, 8 Sekunden")
ok(#sounds == 1 and sounds[1] == "73277Master", "ein Ton")
ok(chat(n .. " Jagderfolge nachgetragen (" .. points .. " Jagdpunkte). Du findest sie im Reiter „Jagderfolge“."), "Chatzeile: " .. tostring(PRINTED[#PRINTED]))

-- ---- keiner ----
reset()
NS.ModeChanged()
RunTimers()
ok(#alerts == 0 and #sounds == 0 and #PRINTED == 0, "nichts Neues: keine Meldung")

-- ---- genau einer ----
NS.char.featsDone["studied.owner"] = nil
NS.ModeChanged()
RunTimers()
ok(#alerts == 1 and alerts[1].Name.text == "Tierbesitzer" and alerts[1].Shield.Points.text == 1, "genau einer: sein Name")
ok(chat("Jagderfolg nachgetragen: Tierbesitzer (1 Jagdpunkt)"), "Chatzeile in der Einzahl")
ok(alerts[1].Icon.Texture.tex == NS.FEAT_GROUPS[2].icon, "Symbol der Gruppe")

-- ---- eben geschafft, je ein Banner ----
NS.char.featsDone["studied.friend"] = nil
NS.char.featsDone["studied.owner"] = nil
reset()
NS.FeatsTouched()
RunTimers()
ok(#alerts == 2 and alerts[1].Name.text == "Tierbesitzer" and alerts[2].Name.text == "Tierfreund", "zwei Banner")
ok(chat("Jagderfolg geschafft: Tierfreund (1 Jagdpunkt)") and #sounds == 1 and systems == 1, "Chatzeilen, ein Ton, dieselbe Warteschlange")

-- ---- neuer Jägerrang: eigenes Banner nach dem Jagderfolg, der ihn bringt, beim Nachtragen keins ----
local stalker = NS.HUNTER_RANKS[2]
local old = stalker.at
stalker.at = NS.FeatPoints()
NS.char.featsDone["studied.friend"] = nil
reset()
NS.FeatsTouched()
RunTimers()
ok(#alerts == 2 and alerts[1].Name.text == "Tierfreund" and alerts[1].Unlocked.text == "Jagderfolg", "erst der Jagderfolg")
ok(alerts[2].Unlocked.text == "Neuer Jägerrang" and alerts[2].Name.text == "Pirschjäger"
  and alerts[2].Shield.Points.text == NS.FeatPoints(), "dann der Rang mit allen Jagdpunkten")
ok(chat("Neuer Jägerrang: Pirschjäger (" .. NS.FeatPoints() .. " Jagdpunkte)") and #sounds == 1, "Chatzeile, weiter ein Ton")
NS.char.featsDone["studied.friend"] = nil
reset()
NS.ModeChanged()
RunTimers()
ok(#alerts == 1 and not chat("Neuer Jägerrang"), "nachgetragen: kein Banner für den Rang")
stalker.at = old

-- ---- im Kampf nichts ----
NS.char.featsDone["studied.friend"] = nil
reset()
local combat = true
InCombatLockdown = function() return combat end
NS.FeatsTouched()
RunTimers()
ok(#alerts == 0 and #PRINTED == 0, "im Kampf keine Meldung")
combat = false
FireEvent("PLAYER_REGEN_ENABLED")
ok(#alerts == 1, "danach schon")

-- ---- Klick ----
local view, toggled
NS.frame = CreateFrame()
NS.frame:Hide()
NS.frame.ShowView = function(key) view = key end
NS.Toggle = function() toggled = true; NS.frame:Show() end
alerts[1].scripts.OnClick(alerts[1], "LeftButton")
ok(toggled and view == "feats", "Klick öffnet das Fenster mit „Jagderfolge“")
view = nil
AlertFrame_OnClick = function(_, button) return button == "RightButton" end
alerts[1].scripts.OnClick(alerts[1], "RightButton")
ok(view == nil, "Rechtsklick schließt nur")
NS.char.feats = false
alerts[1].scripts.OnClick(alerts[1], "LeftButton")
ok(view == nil, "inzwischen ausgeschaltet: Klick tut nichts")
NS.char.feats = true

-- ---- Vorlage passt nicht mehr: gemeldet, aber Chatzeile und Ton bleiben ----
local function broken()
  NS.char.featsDone["studied.friend"] = nil
  reset()
  NS.FeatsTouched()
  RunTimers()
  return chat("Jagderfolg geschafft: Tierfreund") and #sounds == 1
end
local f = CreateFrame()   -- ohne die Felder der Vorlage
ok(setUp(f, { name = "x", points = 1 }) == false and #ERRORS == 1, "Fehler beim Einrichten: Banner bleibt weg, einmal gemeldet")
ERRORS = {}
ok(broken() and #alerts == 0, "danach ohne Banner, mit Ton und Chatzeile")
