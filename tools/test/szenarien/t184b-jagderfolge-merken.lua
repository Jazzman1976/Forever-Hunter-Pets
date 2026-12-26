-- #184: Jagderfolge, Merken. Eben Geschafftes trägt ein Datum, Nachgetragenes nicht; „Funde anderer Charaktere“ blendet
-- nur aus; erreicht bleibt erreicht, auch wenn eine Schwelle steigt; geprüft wird nur im Entdeckermodus, mit der
-- Einstellung, nach dem Einloggen und nie im Kampf.
local D = NS.Data
C_Map = { GetMapInfo = function(id) return { name = "Zone " .. id } end }
local said = {}
NS.AnnounceFeats = function(fresh, late)
  local names = {}
  for _, f in ipairs(fresh) do names[#names + 1] = f.id end
  table.sort(names)
  said[#said + 1] = (late and "late " or "live ") .. table.concat(names, " ")
end
local function last() local s = said[#said]; said = {}; return s end

-- Tiere aus den Daten: ein Fund ist eine Zelle, studiert wird mit Wildtierkunde
local list = {}
for npc, zones in pairs(D.coords) do
  local map = next(zones)
  if D.beasts[npc] and D.beasts[npc].cls == 0 and not NS.Blocked(npc, map) then list[#list + 1] = { npc, map } end
end
table.sort(list, function(x, y) return x[1] < y[1] end)
local function lore(i) NS.StudyByLore(list[i][1], list[i][2], "AA") end

ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = {}, seenIn = {}, lore = { [list[1][1]] = true } }
Login({ loc = {}, seenIn = {}, lore = { [list[1][1]] = true } })

-- vor der Prüfung beim Einloggen löst ein Fund nichts aus
NS.FeatsTouched()
ok(NS.char.featsDone == nil, "vor der ersten Prüfung nichts gespeichert")
RunTimers()
ok(last() == "late studied.owner", "erste Prüfung: nachgetragen")
ok(NS.char.featsDone["studied.owner"] == "0;1", "gespeichert ohne Datum, mit der Schwelle: " .. NS.char.featsDone["studied.owner"])
ok(NS.char.featsNew["studied.owner"] == true, "Nachgetragenes ist noch nicht angesehen")
NS.CheckFeatsNow()
ok(last() == nil, "nichts doppelt")

-- eben geschafft: Datum, eigenes Banner
for i = 2, 19 do lore(i) end
RunTimers()
last()
lore(20)
ok(NS.char.featsDone["studied.friend"] == nil, "geprüft wird erst kurz danach")
NOW = NOW + 60
RunTimers()
local s = last()
ok(s and s:find("^live ") and s:find("studied.friend"), "20 studierte Tiere: eben geschafft (" .. tostring(s) .. ")")
ok(NS.char.featsDone["studied.friend"] == NOW .. ";20", "gespeichert mit Zeit und Zahl")
ok(not NS.char.featsNew["studied.friend"], "eben Geschafftes trägt kein „neu“")

-- im Kampf wartet die Prüfung
for i = 21, 49 do lore(i) end
RunTimers()
last()
local combat = true
InCombatLockdown = function() return combat end
lore(50)
RunTimers()
ok(last() == nil and not NS.FeatDone("studied.connoisseur"), "im Kampf: nichts")
combat = false
FireEvent("PLAYER_REGEN_ENABLED")
s = last()
ok(s and s:find("^live ") and NS.FeatDone("studied.connoisseur").at == 50, "nach dem Kampf nachgeholt, weiter als eben geschafft")

-- ---- Funde anderer Charaktere ----
for i = 51, 105 do
  local npc, map = list[i][1], list[i][2]
  NS.db.lore[npc] = true
  NS.db.loc[npc] = { [map] = "AA" }
end
NS.CheckFeatsNow()
ok(last() == nil and not NS.FeatDone("studied.scholar"), "ohne die Einstellung zählen sie nicht")
NS.char.shareFinds = true
NS.ModeChanged()
RunTimers()
s = last()
ok(s and s:find("^late ") and s:find("studied.scholar"), "eingeschaltet: nachgetragen (" .. tostring(s) .. ")")
ok(NS.char.featsShared["studied.scholar"] == "0;100" and not NS.char.featsDone["studied.scholar"], "in der zweiten Liste")
ok(NS.char.featsDone["studied.friend"]:find(";20$") and not NS.char.featsShared["studied.friend"], "Eigenes bleibt in der ersten")
NS.char.shareFinds = false
NS.ModeChanged()
RunTimers()
ok(not NS.FeatDone("studied.scholar") and NS.FeatDone("studied.connoisseur"), "ausgeschaltet: nur noch der eigene Stand")
ok(NS.char.featsShared["studied.scholar"] ~= nil and last() == nil, "nichts gelöscht, keine Meldung")
NS.char.shareFinds = true
NS.ModeChanged()
RunTimers()
ok(NS.FeatDone("studied.scholar") and last() == nil, "wieder an: wieder da, ohne zweite Meldung")
-- später selbst geschafft: still in die eigene Liste, kein zweites Banner, das Datum bleibt
for i = 51, 100 do lore(i) end
RunTimers()
s = last() or ""
ok(NS.char.featsDone["studied.scholar"] == NOW .. ";100" and not s:find("studied.scholar"), "selbst geschafft: ohne zweite Meldung")
ok(NS.FeatDone("studied.scholar").time == 0, "gezeigt wird weiter der ältere Eintrag")
NS.char.shareFinds = false
ok(NS.FeatDone("studied.scholar").time == NOW, "ausgeschaltet: der eigene mit seinem Datum")

-- ---- Modus und Einstellung ----
NS.char.featsDone["studied.scholar"] = nil
NS.char.discover = false
NS.ModeChanged()
RunTimers()
NS.CheckFeatsNow()
ok(not NS.FeatsOn() and last() == nil and not NS.char.featsDone["studied.scholar"], "Komplettmodus: nichts")
NS.char.discover = true
NS.char.feats = false
NS.ModeChanged()
RunTimers()
NS.FeatsTouched()
RunTimers()
NS.CheckFeatsNow()
ok(not NS.FeatsOn() and last() == nil and not NS.char.featsDone["studied.scholar"], "Einstellung aus: nichts")
ok(NS.char.featsDone["studied.friend"] ~= nil, "der Stand bleibt gespeichert")
NS.char.feats = true
NS.ModeChanged()
RunTimers()
s = last()
ok(s and s:find("^late ") and s:find("studied.scholar"), "wieder an: nachgetragen")

-- ---- Schwellen ändern sich ----
local rows = {}
for _, r in ipairs(NS.FEAT_LIST) do rows[r[1]] = r end
local before = NS.char.featsDone["found.sharp"]
ok(before and before:find(";20$"), "Scharfes Auge geschafft, gemerkt mit 20: " .. tostring(before))
rows["found.sharp"][5] = 5000
NS.CheckFeatsNow()
ok(NS.char.featsDone["found.sharp"] == before and last() == nil, "Schwelle steigt: bleibt geschafft")
local function feat(id) for _, f in ipairs(NS.Feats()) do if f.id == id then return f end end end
ok(NS.FeatGoal(feat("found.sharp"), NS.FeatDone("found.sharp").at) == "Finde 20 Tiere", "der Satz nennt die Zahl von damals")
ok(NS.FeatGoal(feat("found.sharp")) == "Finde 5000 Tiere", "offen wäre es die heutige")
rows["found.wild"][5] = 40
NS.CheckFeatsNow()
ok(last() == "late found.wild" and NS.char.featsDone["found.wild"] == "0;40", "Schwelle sinkt: nachgetragen")

-- eine Ausnahme in der Zählung lässt den Umweg „nur eigene“ nicht hängen
NS.char.shareFinds = true
pcall(NS.OnlyOwnFinds, function() error("x") end)
ok(NS.Finds() == NS.db, "nach einem Fehler gelten wieder die Funde des Kontos")
