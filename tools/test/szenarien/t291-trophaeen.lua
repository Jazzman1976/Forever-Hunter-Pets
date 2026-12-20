-- #291: Reiter „Trophäen“. Tiere nach Familie und Skin; Kacheln erst aufgedeckte, dann verborgene, jeweils nach
-- Skin-Nummer, „Trophäe unbekannt“ am Ende; Tiere erst studierte, dann verborgene, nach Stufe (bei „7–8“ zählt 7), dann
-- nach Name; ein Tier mit zwei Skins unter beiden; Tiere ohne Familie fehlen. Entdeckermodus: nur über „Tier studiert“
-- offen; Komplettmodus: alles offen. Dazu das ruhende Modell der Kachel und ein Probelauf der Ansicht.
-- lädt: UI/Widgets.lua UI/MapCanvas.lua UI/Trophies.lua
Login()
NS.CONTENT_W, NS.CONTENT_H = 876, 576   -- sonst aus UI/Main.lua
local D = NS.Data
for k in pairs(D.beasts) do D.beasts[k] = nil end
local function beast(id, fam, name, min, max, disp) D.beasts[id] = { fam = fam, de = name, min = min, max = max, cls = 0, disp = disp } end
beast(201, 4, "Bär A", 7, 8, 820)
beast(202, 4, "Bär B", 10, nil, 820)
beast(203, 4, "Bär C", 7, nil, 820)
beast(204, 4, "Bär D", 13, nil, { 820, 830 })
beast(205, 4, "Bär E", 5, nil, 840)
beast(206, 4, "Bär F", 3, nil, nil)
beast(207, nil, "Ohne Familie", 9, nil, 999)
beast(301, 11, "Raptor", 20, nil, 960)
NS.ResetTrophies()
local studied = { [203] = true, [204] = true }
NS.Studied = function(npc) return studied[npc] == true end
NS.char.modeChosen = true

local famList = NS.TrophyFamilies()
ok(#famList == 2, "zwei Familien, das Tier ohne Familie fehlt")

-- Entdeckermodus
NS.char.discover = true
local v = NS.TrophyView(4)
ok(v.total == 6 and v.studied == 2, "6 Tiere, 2 studiert")
ok(v.skins == 3 and v.skinsOpen == 2, "3 Trophäen, 2 aufgedeckt")
ok(NS.TrophyCount(4) == "2 / 3", "Zähler der Familienliste: aufgedeckte von allen Trophäen: " .. NS.TrophyCount(4))
local order = {}
for i, t in ipairs(v.tiles) do order[i] = t.unknown and "?" or (t.disp .. (t.open and "+" or "-")) end
ok(table.concat(order, " ") == "820+ 830+ 840- ?", "Kacheln: aufgedeckte, verborgene, unbekannt: " .. table.concat(order, " "))
local function npcs(t)
  local out = {}
  for i, e in ipairs(t.beasts) do out[i] = e.npc .. (e.open and "+" or "-") end
  return table.concat(out, " ")
end
ok(npcs(v.tiles[1]) == "203+ 204+ 201- 202-", "Tiere: studierte, dann verborgene, nach Stufe: " .. npcs(v.tiles[1]))
ok(npcs(v.tiles[2]) == "204+", "Tier mit zwei Skins auch unter der zweiten Trophäe")
ok(not v.tiles[3].open and npcs(v.tiles[3]) == "205-", "verborgene Trophäe mit verborgenem Tier")
ok(v.tiles[4].unknown and v.tiles[4].n == 1, "Trophäe unbekannt: 1 Tier ohne Skin-Nummer")

-- Komplettmodus: alles offen, nach Stufe, bei gleicher Stufe nach Name
NS.char.discover = false
v = NS.TrophyView(4)
order = {}
for i, t in ipairs(v.tiles) do order[i] = t.unknown and "?" or (t.disp .. (t.open and "+" or "-")) end
ok(table.concat(order, " ") == "820+ 830+ 840+ ?", "Komplettmodus: alle Kacheln offen, nach Skin-Nummer")
ok(npcs(v.tiles[1]) == "203+ 201+ 202+ 204+", "Komplettmodus: nach Stufe, „7“ vor „7-8“: " .. npcs(v.tiles[1]))
ok(NS.TrophyCount(4) == "3", "Komplettmodus: nur die Zahl der Trophäen")
ok(NS.TrophyView(99).total == 0, "unbekannte Familie: leer")

-- ruhendes Modell: unsichtbar bis geladen, dann gedreht, Abstand, angehalten, eingeblendet
local holder = NS.CreateStillModel(CreateFrame(), 100, 100)
local before = #MODELS
holder:SetSkin(820, 4, 2.0)
local m = MODELS[#MODELS]
ok(#MODELS == before + 1 and m.alpha == 0, "neuer Rahmen, unsichtbar")
ok(holder.icon.shown ~= false, "bis dahin das Familien-Icon")
LoadModels()
ok(m.alpha == 1 and m.facing == 0.87 and m.cam == 2.0 and m.frozen and m.paused, "geladen: 50 Grad, Abstand, angehalten, sichtbar")
ok(holder.icon.shown == false, "Icon weg")
-- ein Rahmen je Kachel (Absturz mit OutOfMemory am 19.12.2026): ein anderer Skin wechselt im selben Rahmen
holder:SetSkin(830, 4)
ok(#MODELS == before + 1, "anderer Skin: kein neuer Rahmen")
ok(m.alpha == 0 and holder.icon.shown ~= false, "bis der neue Skin geladen ist: unsichtbar, Icon")
LoadModels()
ok(m.alpha == 1 and m.disp == 830 and holder.icon.shown == false, "neuer Skin geladen: sichtbar")
-- ein verspätetes Laden des vorigen Skins blendet nichts ein
holder:SetSkin(840, 4)
m.disp = 830
m.scripts.OnModelLoaded(m)
ok(m.alpha == 0, "Laden des alten Skins zählt nicht")
LoadModels()
ok(m.alpha == 1 and m.disp == 840, "erst der gewünschte Skin wird gezeigt")
holder:SetSkin(840, 4)
ok(m.alpha == 1 and holder.icon.shown == false, "derselbe Skin noch einmal: sofort da")
-- Der Client setzt die Kamera beim Einblenden manchmal zurück (Befund 20.12.2026): OnShow setzt die Pose neu
m.cam, m.facing = nil, nil
m.scripts.OnShow(m)
ok(m.cam == 1.6 and m.facing == 0.87, "Einblenden setzt Abstand und Drehung neu: " .. tostring(m.cam))
m.alpha, m.cam = 0, nil
m.scripts.OnShow(m)
ok(m.cam == nil, "noch nicht geladen: Einblenden lässt die Pose")
m.alpha = 1
holder:SetSkin(nil)
ok(m.shown == false and holder.icon.shown == false, "ohne Skin: leer")
holder:SetSkin(840, 4)
ok(m.shown ~= false and m.alpha == 1 and #MODELS == before + 1, "wieder derselbe Skin: derselbe Rahmen, sofort da")

-- Probelauf der Ansicht im Entdeckermodus: zwei aufgedeckte Trophäen, zwei Modellrahmen
NS.char.discover = true
local view = NS.BuildTrophies(CreateFrame())
before = #MODELS
view:Render()
-- dazu der eine Rahmen, der die Nummer des Tiers ohne Skin liest (#294, Core/Skins.lua)
ok(#MODELS == before + 3, "Ansicht: je aufgedeckter Trophäe ein Modell, verborgene ohne, dazu der Leserahmen")
-- viele Neuzeichnungen und Wechsel: die Zahl der Rahmen wächst nicht (nur so viele wie Kacheln)
NS.char.discover = false
for _ = 1, 5 do
  view:Render()
  NS.db.ui.trophyFam = 11
  view:Render()
  NS.db.ui.trophyFam = 4
end
LoadModels()
ok(#MODELS <= before + 4, "nach vielen Wechseln höchstens ein Rahmen je Kachel und der Leserahmen: " .. (#MODELS - before))
NS.db.ui.trophyFam = nil
NS.char.discover = true
ok(NS.db.ui.trophyFam == nil, "nichts gewählt: nichts gespeichert, erste Familie gezeigt")
