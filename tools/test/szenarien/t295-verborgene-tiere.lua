-- #295: Alle verborgenen Tiere stehen in „Fähigkeiten“ und „Trophäen“ in einer einzigen Zeile, „verborgenes Tier“ oder
-- „n verborgene Tiere“. „Fähigkeiten“: Schrift wie der Name eines bekannten Tiers, Linie darüber nur mit bekannten Tieren.
-- lädt: UI/Widgets.lua UI/MapCanvas.lua UI/Abilities.lua UI/Trophies.lua
Login()
NS.CONTENT_W, NS.CONTENT_H = 876, 576
local W, D = NS.W, NS.Data

-- Text
local de = NS.Locales.deDE
ok(de["and %d more hidden beasts"] == nil and de["%d hidden beasts"], "alter Schlüssel weg, neuer da")
ok(W.HiddenBeasts(1) == "verborgenes Tier", "eins: " .. W.HiddenBeasts(1))
ok(W.HiddenBeasts(2) == "2 verborgene Tiere", "zwei: " .. W.HiddenBeasts(2))
ok(W.HiddenBeasts(12) == "12 verborgene Tiere", "zwölf: " .. W.HiddenBeasts(12))

-- Texte und Pools mitschreiben
local texts, pools = {}, {}
local plainText, plainPool = W.Text, W.Pool
W.Text = function(parent, font, wrap)
  local t = plainText(parent, font, wrap)
  t.font = font
  texts[#texts + 1] = t
  return t
end
W.Pool = function(create) local p = plainPool(create); pools[#pools + 1] = p; return p end
local tip = {}
GameTooltip = CreateFrame()
GameTooltip.SetText = function(_, t) tip = { t } end
GameTooltip.AddLine = function(_, t) tip[#tip + 1] = t end
local function hiddenLines()
  local out = {}
  for _, t in ipairs(texts) do
    if t.shown ~= false and (t.text or ""):find("verborgene[s]? Tier") then out[#out + 1] = t end
  end
  return out
end

-- ---- „Fähigkeiten“ ----
NS.char.modeChosen, NS.char.discover = true, true
local v = NS.BuildAbilities(CreateFrame())
local duck
for _, a in ipairs(D.abilities) do if a.source == "tame" and a.ranks[1] then duck = a; break end end
local function known(npc) return { id = npc, conf = NS.CONF_SURE, beast = { min = 5, cls = 0 }, from = 5, effort = { level = "easy", why = {} } } end
local known1
for id in pairs(D.beasts) do known1 = id; break end
local function render(n, open)
  local teachers = { undiscovered = open }
  for i = 1, n do teachers[i] = known(known1) end
  v.selected = { a = duck, r = duck.ranks[1], name = "Test", teachers = teachers }
  v:RenderDetail()
  return hiddenLines()
end
-- der Pool der Linien: der einzige, dessen Stücke weder Text noch Skripte haben
local rulesPool
render(1, 1)
for _, p in ipairs(pools) do
  local it = p.items[1]
  if p.used == 1 and it and not it.text and not it.scripts.OnClick then rulesPool = p end
end
ok(rulesPool, "Linie über der Zeile, wenn ein bekanntes Tier darüber steht")
local l = render(0, 1)
ok(#l == 1 and l[1].text == "verborgenes Tier", "eins verborgen: eine Zeile")
ok(rulesPool.used == 0, "ohne bekannte Tiere keine Linie")
l = render(2, 12)
ok(#l == 1 and l[1].text == "12 verborgene Tiere", "zwölf verborgen: eine Zeile")
ok(l[1].font == "GameFontHighlight", "Schrift wie die Namen der bekannten Tiere")
ok(rulesPool.used == 1, "eine Linie")
ok(#render(2, 0) == 0, "nichts verborgen: die Zeile verschwindet")
ok(rulesPool.used == 0, "und die Linie mit ihr")

-- ---- „Trophäen“ ----
for k in pairs(D.beasts) do D.beasts[k] = nil end
local function beast(id, disp) D.beasts[id] = { fam = 4, de = "Bär " .. id, min = 7, max = 8, cls = 0, disp = disp } end
for id = 201, 204 do beast(id, 820) end   -- eins studiert, drei verborgen
beast(205, 830)                           -- verborgene Trophäe mit einem Tier
beast(206, nil) beast(207, nil)           -- „Trophäe unbekannt“ mit zwei
NS.Studied = function(npc) return npc == 201 end
NS.ResetTrophies()
texts, pools = {}, {}
local view = NS.BuildTrophies(CreateFrame())
view:Render()
local rows
for _, p in ipairs(pools) do
  if p.used > 0 and rawget(p.items[1], "level") and rawget(p.items[1], "text") then rows = p end
end
ok(rows and rows.used == 4, "vier Zeilen: ein Tier offen, je Kachel eine für die verborgenen")
local got = {}
for i = 1, rows.used do got[i] = rows.items[i].text.text:gsub("|T.-|t ", "") end
ok(table.concat(got, ", ") == "Bär 201, 3 verborgene Tiere, verborgenes Tier, 2 verborgene Tiere", table.concat(got, ", "))
rows.items[2].scripts.OnEnter(rows.items[2])
ok(tip[1] == "3 verborgene Tiere" and tip[2]:find("eines dieser Tiere", 1, true), "Tooltip für mehrere: " .. tostring(tip[2]))
rows.items[3].scripts.OnEnter(rows.items[3])
ok(tip[1] == "verborgenes Tier" and tip[2]:find("dieses Tier", 1, true), "Tooltip für eins: " .. tostring(tip[2]))
rows.items[1].scripts.OnEnter(rows.items[1])
ok(tip[1] == "Bär 201", "Tooltip des offenen Tiers unverändert")

-- Komplettmodus: nichts verborgen
NS.char.discover = false
view:Render()
for i = 1, rows.used do ok(rows.items[i].open, "Komplettmodus: Zeile " .. i .. " offen") end
