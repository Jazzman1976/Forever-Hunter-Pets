-- #298: Editiermodus der Trophäenwand. Kameraabstand je Familie und je Kachel aus den Daten (D.camFam, D.camSkin) mit
-- eigenen Werten des Maintainers (ns.db.camFam, camSkin), die den Standard Eintrag für Eintrag ergänzen.
-- Geprüft: Vorrang Kachel eigen → Kachel Standard → Familie eigen → Familie Standard → 1,6; Schritte nur im
-- Editiermodus, Grenzen, „Standard“ löscht nur den eigenen Wert, der Wert bleibt beim Zusammenlegen bei seiner Nummer.
-- lädt: UI/Widgets.lua UI/MapCanvas.lua UI/Trophies.lua
local FRAMES = {}
local plainCreateFrame = CreateFrame
function CreateFrame(...)
  local f = plainCreateFrame(...)
  FRAMES[#FRAMES + 1] = f
  return f
end
GameTooltip = GameTooltip or CreateFrame()   -- im Spiel immer da
Login()
NS.CONTENT_W, NS.CONTENT_H = 876, 576
local D = NS.Data
for k in pairs(D.beasts) do D.beasts[k] = nil end
local function beast(id, name, min, disp) D.beasts[id] = { fam = 7, de = name, min = min, cls = 0, disp = disp } end
beast(1, "Mesabussard", 34, 388)
beast(2, "Fleischreißer", 16, 1105)
beast(3, "Riesenbussard", 39, 1106)
beast(4, "Bergbussard", 15, 410)
beast(5, "Doppelter", 20, { 1105, 1106 })
beast(6, "Graubussard", 22, 1107)
D.sameSkin = { [1106] = 1105, [1107] = 1105 }
D.camFam = { [7] = 1.2 }
D.camSkin = { [410] = 0.9 }
NS.ResetTrophies()
NS.char.modeChosen, NS.char.discover = true, false

-- ---- Schritt 1: Vorrang ----
local function dist(m) local v, src = NS.SkinCamDist(7, m) return v .. " " .. src end
ok(dist(388) == "1.2 Familie", "ohne Kachelwert: Standard der Familie: " .. dist(388))
ok(dist(410) == "0.9 Standard", "Standard der Kachel vor der Familie: " .. dist(410))
ok((NS.SkinCamDist(99, 1)) == 1.6, "ohne alles 1,6")
NS.db.camFam = { [7] = 1.4 }
ok(dist(388) == "1.4 Familie" and select(2, NS.FamCamDist(7)) == "eigen", "eigener Wert der Familie vor ihrem Standard")
ok(dist(410) == "0.9 Standard", "Standard der Kachel vor eigenem Wert der Familie")
NS.db.camSkin = { [410] = 0.7 }
ok(dist(410) == "0.7 eigen", "eigener Wert der Kachel vor allem")
NS.db.camFam, NS.db.camSkin = nil, nil

-- ---- Schritt 2: Zoom im Editiermodus ----
local DLG = "FOREVERHUNTERPETS_SKIN_GROUPS"
NS.CamStep("skin", 388, -0.1, 7)
ok(NS.db.camSkin == nil, "ohne Editiermodus: kein Schritt")
NS.SkinSurvey("skins edit")
StaticPopupDialogs[DLG].OnAccept()
ok(NS.skinMerge.on, "Editiermodus an")
NS.CamStep("skin", 388, -0.1, 7)
ok(NS.db.camSkin[388] == 1.1, "„+“ an der Kachel: vom Wert der Familie aus näher, 1,1: " .. tostring(NS.db.camSkin[388]))
ok(D.camSkin[388] == nil and D.camFam[7] == 1.2, "die Stammdaten bleiben")
for _ = 1, 30 do NS.CamStep("skin", 388, -0.1, 7) end
ok(NS.db.camSkin[388] == 0.3, "Grenze 0,3")
for _ = 1, 40 do NS.CamStep("skin", 388, 0.1, 7) end
ok(NS.db.camSkin[388] == 3.0, "Grenze 3,0")
NS.CamReset("skin", 388)
ok(NS.db.camSkin[388] == nil and dist(388) == "1.2 Familie", "„Standard“ löscht nur den eigenen Wert")
NS.CamStep("fam", 7, 0.1)
ok(NS.db.camFam[7] == 1.3 and dist(388) == "1.3 Familie" and dist(410) == "0.9 Standard", "Familie: eigener Wert, Kachelwerte bleiben")
NS.CamReset("fam", 7)
ok(NS.db.camFam[7] == nil and (NS.FamCamDist(7)) == 1.2, "Familie zurück auf den Standard")

-- der Wert bleibt bei seiner Nummer: zusammenlegen und trennen
local function tile(d)
  for _, t in ipairs(NS.TrophyView(7).tiles) do if t.disp == d then return t end end
end
NS.CamStep("skin", 1105, -0.2, 7)
NS.SkinMergeClick(tile(388))
NS.SkinMergeClick(tile(1105))
ok(tile(1105) == nil and dist(388) == "1.2 Familie", "zusammengelegt: es gilt der Wert der bleibenden Kachel")
ok(NS.db.camSkin[1105] == 1.0, "der Wert von 1105 ruht")
NS.SkinMergeClick(tile(388), true)
ok(tile(1105) ~= nil and NS.SkinCamDist(7, 1105) == 1.0 and select(2, NS.SkinCamDist(7, 1105)) == "eigen", "getrennt: 1105 hat seinen Wert wieder: " .. dist(1105))
NS.skinMerge.first = nil

-- Ansicht: Zoom-Zeilen nur im Editiermodus, der Abstand kommt beim Modell an
NS.ResetTrophies()
local view = NS.BuildTrophies(CreateFrame())
view:Render()
LoadModels()
local function zoomRows()
  local n, row = 0, nil
  for _, f in ipairs(FRAMES) do
    if f.zoom and f.zoom.shown ~= false and f.shown ~= false then
      n = n + 1
      if f.zoom.key == 1105 then row = f end
    end
  end
  return n, row
end
local n, t1105 = zoomRows()
ok(n == 5 and view.famZoom.shown ~= false, "Editiermodus: Zoom-Zeile je Kachel (nach dem Trennen 5) und für die Familie: " .. n)
ok(t1105 and t1105.zoom.val.text == "1,0" and t1105.zoom.src.text == "eigen", "Kachel zeigt Wert und Herkunft")
ok(t1105.img.Model().cam == 1.0, "das Modell steht im Abstand der Kachel: " .. tostring(t1105.img.Model().cam))
t1105.zoom.plus.scripts.OnClick(t1105.zoom.plus)
view:Render()
ok(NS.db.camSkin[1105] == 0.9 and t1105.img.Model().cam == 0.9, "Klick auf „+“: näher, sofort am Modell")
t1105.zoom.std.scripts.OnClick(t1105.zoom.std)
view:Render()
ok(t1105.zoom.src.text == "Familie" and t1105.img.Model().cam == 1.2, "„Standard“: wieder der Wert der Familie")
NS.SkinSurvey("skins edit")
view:Render()
n = zoomRows()
ok(n == 0 and view.famZoom.shown == false, "Editiermodus aus: keine Zoom-Zeile mehr")

-- ---- Schritt 3: Gruppe ansehen und einzelne Nummern lösen ----
beast(7, "Sturmbussard", 25, 1108)
for i = 0, 9 do beast(10 + i, "Bussard " .. i, 30, 3001 + i) end
NS.ResetTrophies()
NS.SkinSurvey("skins edit")
ok(NS.skinMerge.on, "Editiermodus wieder an")
NS.SkinMergeClick(tile(1105))
for _, d in ipairs({ 1106, 1107, 1108 }) do NS.SkinMergeClick(tile(d)) end
NS.skinMerge.first = nil
NS.db.skinSame[2000] = 1105   -- eine Nummer ohne Tier in dieser Familie
for i = 1, 9 do NS.db.skinSame[3001 + i] = 3001 end
NS.ResetTrophies()
local parentFrame = CreateFrame()
view = NS.BuildTrophies(parentFrame)
view:Render()
local function groupBtn(main)
  for _, f in ipairs(FRAMES) do
    if f.group and f.group.shown ~= false and f.shown ~= false and f.group.main == main then return f.group end
  end
end
local gb = groupBtn(1105)
ok(gb and gb.text == "Gruppe 4", "Kachel mit vier Nummern: Knopf „Gruppe 4“")
ok(groupBtn(388) == nil, "Kachel mit einer Nummer: kein Gruppenknopf")
local models = #MODELS
gb.scripts.OnClick(gb)
LoadModels()
local G, cells = view.group, view.groupCells
local function shownCells()
  local out = {}
  for _, c in ipairs(cells) do if c.shown ~= false then out[#out + 1] = c.num.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end end
  return table.concat(out, ", ")
end
ok(G.shown ~= false and G.main == 1105, "Gruppenansicht offen")
ok(shownCells() == "► Haupt 1105, 1106, 1107, 1108", "alle Nummern nebeneinander, die Haupt-Nummer markiert: " .. shownCells())
ok(#MODELS - models == 4, "vier neue Modelle: " .. (#MODELS - models))
ok(cells[2].img.Model().cam == 1.2 and cells[2].img.Model().disp == 1106, "jedes Modell mit seiner Nummer im Abstand der Kachel")
ok(cells[1].count.text == "2 Tiere" and cells[4].count.text == "1 Tier", "Zahl der Tiere je Nummer: " .. tostring(cells[1].count.text))

-- eine Nummer lösen
cells[2].release.scripts.OnClick(cells[2].release)
ok(NS.db.skinSame[1106] == nil and NS.SkinMain(1106) == 1106, "1106 gelöst, steht einzeln")
ok(shownCells() == "► Haupt 1105, 1107, 1108", "die Gruppe zeigt noch drei: " .. shownCells())
-- die Haupt-Nummer lösen: die kleinste übrige wird die neue
cells[1].release.scripts.OnClick(cells[1].release)
ok(G.main == 1107 and NS.SkinMain(1108) == 1107 and NS.db.skinSame[1107] == nil, "1105 gelöst, neue Haupt-Nummer 1107")
ok(NS.db.skinSame[2000] == 1107 and NS.SkinMain(1105) == 1105, "auch die Nummer ohne Tier zeigt auf 1107, 1105 steht einzeln")
ok(shownCells() == "► Haupt 1107, 1108", "die Ansicht folgt der neuen Haupt-Nummer: " .. shownCells())
-- bleibt nur eine Nummer, schließt die Ansicht
cells[2].release.scripts.OnClick(cells[2].release)
ok(G.shown == false, "nur noch eine Nummer: Ansicht zu")
ok(cells[1].img.Model().shown == false and cells[1].img.Model().want == nil, "Modelle entladen")

-- blättern: zehn Nummern, höchstens acht Modelle
NS.ResetTrophies()
view:Render()
gb = groupBtn(3001)
ok(gb and gb.text == "Gruppe 10", "Gruppe mit zehn Nummern")
gb.scripts.OnClick(gb)
ok(#cells == 8, "höchstens acht Kacheln: " .. #cells)
local pageText
for _, f in ipairs(FRAMES) do if type(f.text) == "string" and f.text:find("^Seite ") then pageText = f.text end end
ok(pageText == "Seite 1/2", "Seite 1/2: " .. tostring(pageText))
local nextBtn
for _, f in ipairs(FRAMES) do if f.text == ">" then nextBtn = f end end
nextBtn.scripts.OnClick(nextBtn)
ok(shownCells() == "3009, 3010", "Seite 2: die letzten zwei: " .. shownCells())
ok(cells[3].shown == false and cells[3].img.Model().want == nil, "die übrigen Rahmen entladen")

-- Editiermodus aus: Ansicht zu, Modelle frei, die Wand ohne Bedienelemente
NS.SkinSurvey("skins edit")
view:Render()
ok(G.shown == false and cells[1].img.Model().want == nil, "Editiermodus aus: Gruppenansicht zu, Modelle entladen")
n = zoomRows()
ok(n == 0 and groupBtn(3001) == nil and groupBtn(1107) == nil, "keine Zoom-Zeile und kein Gruppenknopf mehr")
-- Reiter schließen: ebenso
NS.SkinSurvey("skins edit")
view:Render()
groupBtn(3001).scripts.OnClick(groupBtn(3001))
ok(G.shown ~= false, "wieder offen")
parentFrame.scripts.OnHide(parentFrame)
ok(G.shown == false and cells[1].img.Model().want == nil, "Reiter zu: Gruppenansicht zu, Modelle entladen")
