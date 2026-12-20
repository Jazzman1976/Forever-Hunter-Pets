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
