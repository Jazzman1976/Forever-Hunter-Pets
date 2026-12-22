-- #295: Der Rand eines Kästchens ist rundum ganze Pixel breit, mindestens einen, bei jeder Skalierung. Vorher rundete der
-- Client Rand und Fläche einzeln, und manchen Kästchen fehlte die untere Linie.
-- lädt: UI/Widgets.lua
Login()
local W = NS.W
local SCALE = 0.9
local function frame()
  local f = CreateFrame()
  f.points = {}
  f.ClearAllPoints = function(self) self.points = {} end
  f.SetPoint = function(self, p, x, y) self.points[p] = { x, y } end
  f.SetSnapToPixelGrid = function(self, on) self.snap = on end
  f.GetEffectiveScale = function() return SCALE end
  f.CreateTexture = frame
  return f
end
local plain = CreateFrame
CreateFrame = function(...) if frame and FAKE then FAKE = false; local f = frame(); FAKE = true; return f end return plain(...) end
-- ein Pixel ist hier 768 / 1080 Einheiten durch die Skalierung, wie im Client bei 1080 Zeilen
local function pixel() return 768 / 1080 / SCALE end
PixelUtil = { GetNearestPixelSize = function(size, scale, min)
  local n = math.max(min, math.floor(size / (768 / 1080 / scale) + 0.5))
  return n * (768 / 1080 / scale)
end }
FAKE = true
local box = W.CheckBox(plain())
FAKE = false
local function check(what)
  local a, b = box.inner.points.TOPLEFT, box.inner.points.BOTTOMRIGHT
  local n = a[1] / pixel()
  ok(math.abs(n - math.floor(n + 0.5)) < 1e-6 and n > 0.99, what .. ": ganze Pixel, mindestens einer")
  ok(a[2] == -a[1] and b[1] == -a[1] and b[2] == a[1], what .. ": rundum gleich")
end
check("Skalierung 0,9")
ok(box.rim.snap == false and box.inner.snap == false, "Rand und Fläche werden nicht einzeln gerundet")
SCALE = 0.5
box.scripts.OnShow(box)
check("nach dem Verkleinern auf 0,5")
PixelUtil = nil
box.scripts.OnShow(box)
ok(box.inner.points.TOPLEFT[1] == 1, "Client ohne PixelUtil: eine Einheit wie bisher")
