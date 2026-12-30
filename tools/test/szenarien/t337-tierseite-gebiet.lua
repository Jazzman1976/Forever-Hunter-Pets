-- #337: Reiter „Gebiet“ – der Name über der Karte öffnet die Tierseite aus „Fähigkeiten“ und „Trophäen“. Komplettmodus:
-- immer; Entdeckermodus: erst ab „Tier studiert“ und nie bei einem hier verborgenen Tier. Die Seite öffnet mit dem
-- gewählten Gebiet und schließt mit „Zurück“, Tier- und Gebietswahl, Moduswechsel und Tour, nicht beim Neuzeichnen.
-- lädt: UI/Widgets.lua UI/MapCanvas.lua UI/Area.lua UI/Tour.lua
local D, W = NS.Data, NS.W
local de = NS.Locales.deDE
local HERE, MANY = 990700, 990701   -- im zweiten Gebiet hat das Tier A mehr Fundorte
local A, B, C = 990711, 990712, 990713
D.beasts[A] = { de = "Aatier", fam = 1, min = 10, max = 11, cls = 0 }
D.beasts[B] = { de = "Betier", fam = 1, min = 10, max = 11, cls = 0 }
D.beasts[C] = { de = "Cetier", fam = 1, min = 10, max = 11, cls = 0 }
D.coords[A] = { [HERE] = "510510", [MANY] = "510510530510550510" }
D.coords[B] = { [HERE] = "510510530510" }
D.coords[C] = { [HERE] = "510510", [MANY] = "530510" }

ForeverHunterPetsCharDB = { discover = false, modeChosen = true, known = {} }
Login({})

local pools, choose, built = {}, nil, 0
local plainPool, plainDropdown, plainPage = W.Pool, W.Dropdown, NS.BuildBeastPage
W.Pool = function(create)
  local p = plainPool(create)
  pools[#pools + 1] = p
  return p
end
W.Dropdown = function(parent, width, options, onChange)
  choose = onChange
  return plainDropdown(parent, width, options, onChange)
end
NS.BuildBeastPage = function(...) built = built + 1; return plainPage(...) end
NS.CONTENT_W, NS.CONTENT_H = 876, 576
local window, pane = CreateFrame(), CreateFrame()
pane.GetParent = function() return window end
pane.IsVisible = function() return true end
local here = HERE
NS.HereZone = function() return here end
local v = NS.BuildArea(pane)
v:Render()

local function click(npc)
  for _, p in ipairs(pools) do
    for i = 1, p.used do
      local b = p.items[i]
      if rawget(b, "sub") and rawget(b, "box") and b.npc == npc then b.scripts.OnClick(b); return end
    end
  end
  error("keine Zeile für " .. npc)
end
local function title() return v.title.text end
local function linked() return v.link:IsShown() and title():sub(-2) == " >" end
local function plain() return not v.link:IsShown() and not title():find(">", 1, true) end
local function open() v.link.scripts.OnClick(v.link) end
local function isOpen()
  local on = v.page ~= nil and v.page:IsShown()
  ok(v.head:IsShown() == not on and v.right:IsShown() == not on, "Titel, Karte und Zähler nur ohne Tierseite")
  return on
end

-- ---- Komplettmodus: jedes Tier ----
choose(HERE)
ok(linked() and title():find("Aatier", 1, true), "Komplettmodus: Link am ersten Tier: " .. title())
ok(built == 0 and not isOpen(), "vor dem ersten Klick gibt es die Seite nicht")
local tip = {}
GameTooltip = CreateFrame()
GameTooltip.AddLine = function(_, t) tip[#tip + 1] = t end
v.link.scripts.OnEnter(v.link)
ok(tip[1] == NS.BeastHeadLine(A) and tip[2] == "Klick: Tierseite öffnen", "Tooltip: Kopfzeile und Klick-Hinweis")

open()
ok(isOpen() and v.page.npc == A, "Klick öffnet die Tierseite des gewählten Tiers")
ok(v.page.zone == HERE, "mit dem gewählten Gebiet, nicht dem mit den meisten Fundorten")
v.page.onBack()
ok(not isOpen() and linked() and title():find("Aatier", 1, true), "Zurück: wieder die Karte, dasselbe Tier")

-- ohne Gebiet oder ohne Fundort darin: das Gebiet mit den meisten Fundorten
v.page:Open(A)
ok(v.page.zone == MANY, "ohne Gebiet wie bisher das mit den meisten Fundorten")
v.page:Open(B, { zone = MANY })
ok(v.page.zone == HERE, "kein Fundort im gewählten Gebiet: das mit den meisten")
v.page.onBack()

-- ---- Schließen ----
open()
v:Render()
ok(isOpen(), "bloßes Neuzeichnen lässt die Seite offen")
click(A)
ok(not isOpen(), "Klick auf dasselbe Tier zeigt die Karte")
open()
click(B)
ok(not isOpen() and title():find("Betier", 1, true), "Klick auf ein anderes Tier zeigt dessen Karte")
open()
ok(v.page.npc == B and built == 1, "eine Seite für alle Tiere")
choose(MANY)
ok(not isOpen(), "Gebiet von Hand gewählt: Seite zu")
choose("current")
click(C)
open()
ok(isOpen() and v.page.npc == C, "Seite offen in „Aktuelles Gebiet“")
here = MANY
v:Render()
ok(not isOpen(), "„Aktuelles Gebiet“ folgt dem Spieler: Seite zu")
here = HERE
v:Render()

-- Tour
open()
local frame = CreateFrame()
frame.ShowView = function() end
frame.tabs = { abilities = CreateFrame(), area = CreateFrame(), trophies = CreateFrame(), training = CreateFrame(), feats = CreateFrame() }
frame.area = v
frame:Show()
NS.frame = frame
NS.char.discover = true
NS.StartTour()
ok(not isOpen(), "Tour: Karte und Zähler sind zu sehen")
NS.char.discover = false

-- ---- Entdeckermodus ----
choose(HERE)
open()
ok(isOpen(), "offen vor dem Moduswechsel")
local status, studied = { [A] = "known", [B] = "found", [C] = "unknown" }, { [A] = true }
NS.BeastStatus = function(npc) return status[npc] or "unknown" end
NS.Studied = function(npc) return studied[npc] or false end
NS.char.discover = true
NS.ModeChanged()
ok(not isOpen(), "Moduswechsel schließt die Seite")
click(A)
ok(linked(), "Tier studiert: Link")
click(B)
ok(plain() and title():find("Betier", 1, true), "Tier gefunden: nur Text: " .. title())
open()
ok(not isOpen(), "ohne Link öffnet nichts")
status[B] = "track"
v:Render()
ok(plain(), "Fährte: nur Text")
studied[B] = true
v:Render()
ok(linked(), "Fährte, anderswo studiert: Link")
click(C)
ok(plain() and title() == de["hidden beast"], "verborgenes Tier: nur Text, kein Name")
studied[C] = true
v:Render()
ok(plain() and title() == de["hidden beast"], "hier verborgen, anderswo studiert: der Titel verrät nichts")
