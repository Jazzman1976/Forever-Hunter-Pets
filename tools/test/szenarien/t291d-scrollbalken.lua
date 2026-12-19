-- #291, Change Request vom 19.12.2026: Der Scrollbalken lässt sich greifen und ziehen (vorher ging der Klick durch und
-- zog das ganze Fenster). Geprüft: die Griff-Fläche ist ein eigener Rahmen mit Maus, Ziehen nach unten scrollt anteilig,
-- über das Ende hinaus wird begrenzt, Loslassen beendet das Ziehen, ohne Überlauf kein Balken.
-- lädt: UI/Widgets.lua
Login()
local W = NS.W
local sf = W.Scroll(UIParent, 200, 100)
sf.GetEffectiveScale = function() return 1 end
local cy = 500
GetCursorPosition = function() return 0, cy end
sf.grip.IsMouseOver = function() return false end
-- der Mock nennt keine Höhen und keinen Bildlauf: hier nachgebildet
local ch, vs = 0, 0
sf.content.SetHeight = function(_, h) ch = h end
sf.content.GetHeight = function() return ch end
sf.SetVerticalScroll = function(_, v) vs = v end
sf.GetVerticalScroll = function() return vs end

sf:SetContentHeight(50)
ok(not sf.grip:IsShown(), "ohne Überlauf kein Balken")

sf:SetContentHeight(400)   -- 300 zu scrollen, Balken 100*100/400 = 25 hoch, Weg 75
ok(sf.grip:IsShown(), "mit Überlauf ein Balken")
ok(sf.grip.scripts.OnMouseDown and sf.grip.scripts.OnMouseUp, "der Balken nimmt Mausklicks an")
ok(sf.contentWidth == 190, "Inhalt lässt Platz für die Griff-Fläche: " .. sf.contentWidth)

sf.grip.scripts.OnMouseDown(sf.grip, "LeftButton")
cy = 500 - 25             -- ein Drittel des Wegs nach unten
sf.grip.scripts.OnUpdate(sf.grip, 0.02)
ok(sf:GetVerticalScroll() == 100, "ein Drittel des Wegs: 100 von 300 gescrollt: " .. tostring(sf:GetVerticalScroll()))
cy = 500 - 500            -- weit über das Ende hinaus
sf.grip.scripts.OnUpdate(sf.grip, 0.02)
ok(sf:GetVerticalScroll() == 300, "über das Ende hinaus: begrenzt auf 300")
sf.grip.scripts.OnMouseUp(sf.grip, "LeftButton")
ok(sf.grip.scripts.OnUpdate == nil, "Loslassen beendet das Ziehen")

sf.grip.scripts.OnMouseDown(sf.grip, "RightButton")
ok(sf.grip.scripts.OnUpdate == nil, "rechte Maustaste zieht nicht")
