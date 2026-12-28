-- Forever Hunter Pets · Trophäenwand, Logik (#291, Epic #185). Alle Tiere nach Familie und Skin geordnet, wie ein
-- Pokédex; im deutschen Client heißt ein Skin „Trophäe“. Die Ansicht steht in UI/Trophies.lua. Seit #294 nicht nur die
-- Tiere der Daten, sondern alle, die das Addon kennt (ns.TrophyBeasts).
-- ns.TrophyIndex() ordnet die Tiere und merkt sich das, bis ns.ResetTrophies es verwirft: beim Öffnen des Reiters und
-- bei jedem Neuzeichnen von außen (neue Sichtungen, Zellen und Zähmungen kommen so beim nächsten Öffnen dazu, #294),
-- bei neuen Skin-Nummern und beim Zusammenlegen. ns.TrophyView(fam) setzt beim Zeichnen den Stand des Spielers ein:
-- - Entdeckermodus: Eine Trophäe und ihre Tiere gehen nur über „Tier studiert“ auf (ns.Studied, gezähmt oder mit
--   Wildtierkunde betrachtet); ein studiertes Tier deckt alle seine Trophäen auf. Bewusst anders als im Reiter
--   „Gebiet“, wo der Name ab der Fährte erscheint: Eine Trophäe soll man sich verdienen (Maintainer, 19.12.2026).
-- - Komplettmodus: alles offen, ohne Status.
-- Reihenfolge: Kacheln erst aufgedeckte, dann verborgene, jeweils nach Skin-Nummer; „Trophäe unbekannt“ (Tiere ohne
-- erfasste Skin-Nummer, mit ihren Tieren, nur ohne Bild) am Ende. Tiere unter einer Kachel erst studierte, dann verborgene, jeweils nach Stufe: erst
-- die niedrigste, dann die höchste („30“ vor „30-31“, Maintainer, 19.12.2026), dann nach Name. Ein Tier mit mehreren Skins steht unter jeder seiner Trophäen. Tiere
-- ohne Familie fehlen. Eine Trophäe ist ein Aussehen, nicht eine Skin-Nummer: Nummern mit gleichem Aussehen stehen
-- unter der Haupt-Nummer (ns.SkinMain, Core/Index.lua), ihr Modell zeigt die Kachel.
local _, ns = ...
local D = ns.Data

local index

function ns.ResetTrophies() index = nil end

-- ---- Welche Tiere auf die Wand kommen (#294) ----
-- Belegt eine Zähmung das Tier? Eigenes Studieren (gezähmt oder Wildtierkunde) und eigene Zähmungen anderer Charaktere
-- sofort, damit keine verdiente Trophäe verschwindet, fremde Zähmungen ab der Schwelle
local function tameProof(npc)
  if ns.Studied(npc) then return true end
  local reps, n = {}, 0
  for _, o in ipairs(ns.ObservationsOf(npc)) do
    if o.own then return true end
    if o.rep and not reps[o.rep] then reps[o.rep] = true; n = n + 1 end
  end
  return ns.ForeignShown(ns.ForeignConf(reps, n))
end

-- Die der Daten und dazu die, die das Addon auch sonst zeigt, damit die Wand zwischen zwei Releases mitwächst
-- (Grundsatz „Läuft von allein“): Tiere mit Fundort-Zelle (eigene sofort, fremde ab der Schwelle; ns.CellMaps nennt
-- nur, was gilt), eigene Zähmungen (tameFams) und Tiere mit Sichtung (ns.TrustedSighting: eigene sofort, fremde ab
-- 3 Meldern, mit „Unsichere Angaben zeigen“ früher) oder Fährte (seenIn), wenn es dazu eine Zähmung gibt, die gilt
-- (tameProof). Nur gesichtet reicht nicht, sonst hingen Trophäen an der Wand, die niemand holen kann (Maintainer,
-- 22.12.2026, #305). Seit #323 gilt für fremde Zähmungen und Fundorte dieselbe Schwelle wie im Reiter „Gebiet“; vorher
-- reichte hier ein einziger Melder. Fundorte und Zähmungen werden nicht zusammengezählt, sonst stünde ein Tier auf der
-- Wand, aber in keinem Gebiet. Über Tiere unter der Schwelle entscheidet der Maintainer beim Import
-- (tools/build-data.mjs). Gesammelt wird weiter, ab der Schwelle steht das Tier von selbst da. Nur mit Familie
-- (ns.BeastFamily), wie bisher. Die Sperrliste gilt wie für Sichtungen (ns.BlockedSighting); Zellen auf gesperrten
-- Karten speichert das Addon gar nicht erst. { [npc] = true }
function ns.TrophyBeasts()
  local out = {}
  for npc in pairs(D.beasts) do out[npc] = true end
  local db = ns.db or {}
  local tamed, seenIn = db.tameFams or {}, db.seenIn or {}
  local cand = {}
  for _, t in ipairs({ db.loc or {}, db.locIn or {}, seenIn, tamed, ns.SightedBeasts and ns.SightedBeasts() or {} }) do
    for npc in pairs(t) do
      if type(npc) == "number" and not out[npc] then cand[npc] = true end
    end
  end
  for npc in pairs(cand) do
    local known = (ns.CellMaps and next(ns.CellMaps(npc)) ~= nil)
      or (not ns.BlockedSighting(npc) and (tamed[npc] or (seenIn[npc] or ns.TrustedSighting(npc)) and tameProof(npc)) and true)
    if known and ns.BeastFamily(npc) then out[npc] = true end
  end
  return out
end

-- Zonen eines Tiers auf der Wand: aus den kompletten Daten wie im Reiter „Gebiet“ (ns.BeastZonesAll); ein Tier ohne
-- jeden Fundort zählt dort, wo man seine Fährte hat (wie dort, #294)
local function zonesOf(npc)
  local zones = ns.BeastZonesAll(npc)
  if #zones > 0 then return zones end
  local list = ns.db and ns.db.seenIn and ns.db.seenIn[npc]
  if not list then return zones end
  local out = {}
  for x in list:gmatch("%d+") do out[#out + 1] = tonumber(x) end
  return out
end

-- { fams = { [fam] = { beasts = { npc … }, skins = { [Haupt-Nummer] = { npc … } }, skinList = { Haupt-Nummer … },
--     members = { [Haupt-Nummer] = { Nummer … } }, own = { [Haupt-Nummer] = { [npc] = eigene Nummer } },
--     noSkin = { npc … } } }, famList = { fam … }, all = { [npc] = true } }
function ns.TrophyIndex()
  if index then return index end
  index = { fams = {}, famList = {}, all = {} }
  for npc in pairs(ns.TrophyBeasts()) do
    local fam = ns.BeastFamily(npc)
    if fam then
      index.all[npc] = true
      local f = index.fams[fam]
      if not f then
        f = { beasts = {}, skins = {}, skinList = {}, members = {}, own = {}, noSkin = {} }
        index.fams[fam] = f
        index.famList[#index.famList + 1] = fam
      end
      f.beasts[#f.beasts + 1] = npc
      local skins = ns.BeastSkins(npc)
      if #skins == 0 then f.noSkin[#f.noSkin + 1] = npc end
      for _, d in ipairs(skins) do
        local main = ns.SkinMain(d)
        if not f.skins[main] then
          f.skins[main], f.members[main], f.own[main] = {}, {}, {}
          f.skinList[#f.skinList + 1] = main
        end
        local mem = f.members[main]
        local known = false
        for _, x in ipairs(mem) do if x == d then known = true end end
        if not known then mem[#mem + 1] = d end
        -- ein Tier mit zwei Nummern gleichen Aussehens steht nur einmal darunter, mit seiner ersten Nummer
        if not f.own[main][npc] then
          f.own[main][npc] = d
          table.insert(f.skins[main], npc)
        end
      end
    end
  end
  for _, f in pairs(index.fams) do
    table.sort(f.beasts)
    table.sort(f.skinList)
    table.sort(f.noSkin)
    for _, mem in pairs(f.members) do table.sort(mem) end
  end
  return index
end

-- ---- Gebiet (Change Request des Maintainers, 19.12.2026) ----
-- Die Auswahl oben links wie im Reiter „Gebiet“: „Aktuelles Gebiet“, „Alle Gebiete“, jede Zone. Ein Tier gehört zu den
-- Zonen aus den kompletten Daten (ns.BeastZonesAll, wie die Zähler im Reiter „Gebiet“), in jedem Modus; das verrät nicht
-- mehr als „Gebiet“, das die Tiere einer Zone anonym zeigt. ns.TrophyZoneSet(zone) liefert die Menge der Tiere einer
-- Zone (nil = alle Gebiete); sie wird je Zeichnen einmal gebaut, weil neue Fundorte sie zur Laufzeit ändern.
function ns.TrophyZoneSet(zone)
  if not zone then return nil end
  local set = {}
  for npc in pairs(ns.TrophyIndex().all) do
    for _, z in ipairs(zonesOf(npc)) do
      if z == zone then set[npc] = true break end
    end
  end
  return set
end

local function inSet(set, npc) return set == nil or set[npc] == true end

-- Stand je Gebiet für die Gebietsauswahl (Change Request des Maintainers, 19.12.2026), wie „Brachland 3/12“ im Reiter
-- „Gebiet“, aber mit Trophäen aller Familien zusammen: Eine Trophäe zählt in jeder Zone, in der eines ihrer Tiere lebt,
-- und ist dort offen, wenn eines dieser Tiere studiert ist (wie die Kachel in der Ansicht der Zone). Ein Durchgang über
-- alle Trophäen. Liefert { [Zone] = { open, total } } und die Summe über alle Gebiete { open, total }.
function ns.TrophyZoneTallies()
  local idx = ns.TrophyIndex()
  local per, sum = {}, { open = 0, total = 0 }
  for _, fam in ipairs(idx.famList) do
    local f = idx.fams[fam]
    for _, d in ipairs(f.skinList) do
      local has, opened, any = {}, {}, false
      for _, npc in ipairs(f.skins[d]) do
        local studied = ns.Studied(npc)
        if studied then any = true end
        for _, z in ipairs(zonesOf(npc)) do
          has[z] = true
          if studied then opened[z] = true end
        end
      end
      sum.total = sum.total + 1
      if any then sum.open = sum.open + 1 end
      for z in pairs(has) do
        local t = per[z]
        if not t then t = { open = 0, total = 0 } per[z] = t end
        t.total = t.total + 1
        if opened[z] then t.open = t.open + 1 end
      end
    end
  end
  return per, sum
end

-- Familien nach Namen in der Sprache des Clients; mit set nur die, die dort ein Tier haben
function ns.TrophyFamilies(set)
  local list = {}
  for _, fam in ipairs(ns.TrophyIndex().famList) do
    local has = set == nil
    if not has then
      for _, npc in ipairs(ns.TrophyIndex().fams[fam].beasts) do
        if set[npc] then has = true break end
      end
    end
    if has then list[#list + 1] = fam end
  end
  local key = {}
  for _, fam in ipairs(list) do key[fam] = ns.W and ns.W.SortKey(ns.FamilyName(fam)) or ns.FamilyName(fam) end
  table.sort(list, function(x, y)
    if key[x] ~= key[y] then return key[x] < key[y] end
    return x < y
  end)
  return list
end

-- Stand einer Familie: Zähler und Kacheln für die Ansicht
--   { total, studied, skins, skinsOpen, discover,
--     tiles = { { disp, members, open, beasts = { { npc, disp, open, name, min } … } } …, { unknown = true, n } } }
-- disp ist die Haupt-Nummer (das Modell der Kachel), members alle Nummern dieses Aussehens, e.disp die des Tiers.
-- Ein Tier ist „open“, wenn es im Entdeckermodus studiert ist, im Komplettmodus immer. Mit set (ns.TrophyZoneSet) zählt
-- und zeigt sie nur die Tiere dieses Gebiets; eine Kachel ohne Tier dort fällt weg.
function ns.TrophyView(fam, set)
  local f = ns.TrophyIndex().fams[fam]
  local discover = ns.Discovering()
  local view = { total = 0, studied = 0, skins = 0, skinsOpen = 0, discover = discover, tiles = {} }
  if not f then return view end
  local open, names, mins, maxs = {}, {}, {}, {}
  for _, npc in ipairs(f.beasts) do
    if inSet(set, npc) then
      open[npc] = not discover or ns.Studied(npc)
      if open[npc] then view.studied = view.studied + 1 end
      names[npc] = ns.BeastName(npc)
      local b = ns.BeastInfo(npc)
      mins[npc] = b and b.min or 999
      maxs[npc] = b and (b.max or b.min) or 999
      view.total = view.total + 1
    end
  end
  local key = {}
  for npc, n in pairs(names) do key[npc] = ns.W and ns.W.SortKey(n) or n end
  local function byOrder(x, y)
    if open[x] ~= open[y] then return open[x] end
    if mins[x] ~= mins[y] then return mins[x] < mins[y] end
    if maxs[x] ~= maxs[y] then return maxs[x] < maxs[y] end
    if key[x] ~= key[y] then return key[x] < key[y] end
    return x < y
  end
  local shown, hidden = {}, {}
  for _, d in ipairs(f.skinList) do
    local list = {}
    for _, npc in ipairs(f.skins[d]) do if inSet(set, npc) then list[#list + 1] = npc end end
    table.sort(list, byOrder)
    local tile = { disp = d, members = f.members[d], open = false, beasts = {} }
    for _, npc in ipairs(list) do
      if open[npc] then tile.open = true end
      tile.beasts[#tile.beasts + 1] = { npc = npc, disp = f.own[d][npc], open = open[npc], name = names[npc], min = mins[npc] }
    end
    if #tile.beasts > 0 then table.insert(tile.open and shown or hidden, tile) end
  end
  view.skins = #shown + #hidden
  view.skinsOpen = #shown
  for _, t in ipairs(shown) do view.tiles[#view.tiles + 1] = t end
  for _, t in ipairs(hidden) do view.tiles[#view.tiles + 1] = t end
  -- „Trophäe unbekannt“: Tiere ohne erfasste Skin-Nummer, darunter wie unter jeder Kachel, nur ohne Bild (#294)
  local list = {}
  for _, npc in ipairs(f.noSkin) do if inSet(set, npc) then list[#list + 1] = npc end end
  if #list > 0 then
    table.sort(list, byOrder)
    local tile = { unknown = true, n = #list, beasts = {} }
    for _, npc in ipairs(list) do
      tile.beasts[#tile.beasts + 1] = { npc = npc, open = open[npc], name = names[npc], min = mins[npc] }
    end
    view.tiles[#view.tiles + 1] = tile
  end
  return view
end

-- Stand einer Familie für die Familienliste, ohne Kacheln zu bauen: { total, studied, skins, skinsOpen } – Tiere,
-- studierte Tiere, Trophäen (Aussehen mit mindestens einem Tier) und aufgedeckte Trophäen (mit mindestens einem
-- studierten Tier, wie die Kachel), mit set nur im Gebiet
function ns.TrophyStats(fam, set)
  local f = ns.TrophyIndex().fams[fam]
  local st = { total = 0, studied = 0, skins = 0, skinsOpen = 0 }
  if not f then return st end
  for _, npc in ipairs(f.beasts) do
    if inSet(set, npc) then
      st.total = st.total + 1
      if ns.Studied(npc) then st.studied = st.studied + 1 end
    end
  end
  for _, d in ipairs(f.skinList) do
    local has, opened = false, false
    for _, npc in ipairs(f.skins[d]) do
      if inSet(set, npc) then
        has = true
        if ns.Studied(npc) then opened = true break end
      end
    end
    if has then st.skins = st.skins + 1 end
    if opened then st.skinsOpen = st.skinsOpen + 1 end
  end
  return st
end

-- Zähler der Familienliste: „4 / 6“, aufgedeckte von allen Trophäen, nicht Tiere: In diesem Reiter zählt die Trophäe,
-- die Tiere zählt der Reiter „Gebiet“ (Change Request des Maintainers, 19.12.2026). Im Komplettmodus nur die Zahl der
-- Trophäen; mit set nur das Gebiet.
function ns.TrophyCount(fam, set)
  if not ns.TrophyIndex().fams[fam] then return "" end
  local st = ns.TrophyStats(fam, set)
  if not ns.Discovering() then return tostring(st.skins) end
  return st.skinsOpen .. " / " .. st.skins
end

-- ---- Steckbrief der Familie: Spezialisierung und Ernährung (#292) ----
-- Beides steht nur im Tooltip nach Wildtierkunde, je eine Zeile „Spezialisierung: Standard“ und „Ernährung: Fleisch,
-- Fisch“ in der Sprache des Clients (C_TooltipInfo.GetUnit("target"), Zeilentyp 0, nur leftText; api-befunde.md) und
-- ist je Familie gleich (Maintainer, 19.12.2026). Gelesen wird gleich nach dem Studieren mit Wildtierkunde
-- (Core/Observe.lua), nur draußen und ohne Kampf, alles durch ns.clean. Die Nahrungsarten sind fest übersetzt:
-- Gespeichert wird der englische Name als Schlüssel (er ist zugleich der Schlüssel in L[]); ein unbekanntes Wort bleibt
-- als Text stehen und fällt beim Import auf. Die Spezialisierung bleibt Text je Sprache; sie ist vermutlich immer
-- „Standard“ und wird trotzdem gezeigt, bis sich das bestätigt (Maintainer, 19.12.2026).
-- Eigene Lesung: ForeverHunterPetsDB.famInfo[Familie] = { diet = "Meat,Fish", spec = { deDE = "Standard" }, t }.
-- Nicht geteilt (Kanal-Traffic); der Import bringt sie in die Stammdaten (D.families: diet, specDe, specEn).
local L = ns.L
local FOODS = {
  { "Meat", "Fleisch" }, { "Fish", "Fisch" }, { "Fruit", "Obst", "Früchte", "Frucht" }, { "Fungus", "Pilze", "Pilz" },
  { "Bread", "Brot" }, { "Cheese", "Käse" }, { "Raw Meat", "Rohes Fleisch" }, { "Raw Fish", "Roher Fisch" },
}
local foodKey = {}
for _, f in ipairs(FOODS) do
  for _, word in ipairs(f) do foodKey[word:lower()] = f[1] end
end
local DIET_LABEL = { ["ernährung"] = true, ["diet"] = true }
local SPEC_LABEL = { ["spezialisierung"] = true, ["specialization"] = true }

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- Farb- und Bildcodes aus einer Tooltip-Zeile entfernen: Das Spiel färbt „Spezialisierung:“ und „Ernährung:“ gelb
-- (|cffffd100…|r), dann passte das Muster nicht, und es wurde nie etwas gespeichert (Befund des Maintainers,
-- 20.12.2026). Andere Zeilen (Quests, andere Addons) stören nicht: Gelesen werden nur die zwei Zeilen mit Bezeichnung.
local function plain(s)
  return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
    :gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("\194\160", " "))
end
function ns.PlainTooltip(s) return trim(plain(s)) end   -- auch für Core/Tameable.lua (#306)

-- „Fleisch, Fisch und Obst“ → { "Meat", "Fish", "Fruit" }; unbekannte Wörter bleiben, wie sie sind
function ns.ParseDiet(text)
  local out = {}
  text = text:gsub("%s+und%s+", ","):gsub("%s+and%s+", ",")
  for part in text:gmatch("[^,]+") do
    local w = trim(part)
    if w ~= "" and not w:find("[;|]") then out[#out + 1] = foodKey[w:lower()] or w end
  end
  return out
end

-- Zeilen des Tooltips der Einheit lesen; liefert true, wenn eine Ernährung dabei war
function ns.NoteFamilyLore(unit, fam)
  if not (ns.db and fam and C_TooltipInfo and C_TooltipInfo.GetUnit) or ns.Quiet() then return false end
  local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
  data = ok and ns.clean(data)
  if type(data) ~= "table" or type(data.lines) ~= "table" then return false end
  local diet, spec
  for _, line in ipairs(data.lines) do
    local text = type(line) == "table" and ns.clean(line.leftText)
    if type(text) == "string" then
      text = plain(text)
      local label, value = text:match("^%s*(.-)%s*:%s*(.-)%s*$")
      if label and value ~= "" and #value <= 120 then
        label = label:lower()
        if DIET_LABEL[label] then diet = ns.ParseDiet(value)
        elseif SPEC_LABEL[label] and not value:find("[;|]") then spec = value end
      end
    end
  end
  if not (diet and #diet > 0) and not spec then return false end
  ns.db.famInfo = ns.db.famInfo or {}
  local e = ns.db.famInfo[fam] or {}
  ns.db.famInfo[fam] = e
  if diet and #diet > 0 then e.diet = table.concat(diet, ",") end
  if spec then
    e.spec = type(e.spec) == "table" and e.spec or {}
    e.spec[GetLocale and GetLocale() or "enUS"] = spec
  end
  e.t = time and time() or 0
  return diet ~= nil and #diet > 0
end

-- { spec = Text, diet = „Fleisch, Fisch“ } zum Anzeigen, fehlende Felder nil („unbekannt“ setzt die Ansicht):
-- erst die Stammdaten, dann die eigene Lesung (Stammdaten dominieren, #124)
function ns.FamilyInfo(fam)
  if not fam then return {} end
  local f = D.families[fam] or {}
  local own = ns.db and type(ns.db.famInfo) == "table" and ns.db.famInfo[fam] or nil
  local diet = f.diet
  if not diet and own and type(own.diet) == "string" then
    diet = {}
    for w in own.diet:gmatch("[^,]+") do diet[#diet + 1] = w end
  end
  local text
  if diet and #diet > 0 then
    local names = {}
    for i, k in ipairs(diet) do names[i] = L[k] end
    text = table.concat(names, ", ")
  end
  local locale = GetLocale and GetLocale() or "enUS"
  local ownSpec = own and type(own.spec) == "table" and own.spec or {}
  local spec = (ns.lang == "de" and f.specDe or f.specEn) or ownSpec[locale] or f.specDe or f.specEn
  if not spec then for _, s in pairs(ownSpec) do spec = s break end end
  return { spec = spec, diet = text }
end

-- ---- Gleiches Aussehen gruppieren (Entwicklerbefehle /fhp skins edit, custom, standard, #185) ----
-- Der Standard kommt aus den Stammdaten und ist unveränderlich. Eine eigene Gruppierung (ForeverHunterPetsDB.skinSame)
-- ersetzt ihn ganz (ns.SkinMain); die des Maintainers wird mit dem Import zum neuen Standard. Niemand wird darauf
-- hingewiesen (nur technische Doku), damit sich spätere Erfolge am Standard orientieren können.
-- /fhp skins edit schaltet das Zusammenlegen im Reiter „Trophäen“ an und aus (am besten im Komplettmodus, dann sind alle
-- Modelle zu sehen): zuerst die Trophäe anklicken, die bleibt, dann jede, die gleich aussieht; alle Nummern der zweiten
-- Kachel zeigen dann auf die Haupt-Nummer der ersten. Ein zweiter Klick auf die erste hebt die Wahl auf, Umschalt-Klick
-- trennt eine Kachel wieder in ihre Nummern. Ohne eigene Gruppierung wird zuerst der Standard als Vorlage kopiert.
-- /fhp skins edit reset löst alle Gruppen auf (eigene Gruppierung leer, jede Nummer einzeln), /fhp skins standard
-- löscht die eigene Gruppierung. Vor jedem davon fragt eine Sicherheitsabfrage nach: beim Verlassen des Standards, beim
-- Auflösen und beim Zurück zum Standard (Maintainer, 19.12.2026).
-- Meldungen deutsch wie bei allen Entwicklerbefehlen.
ns.skinMerge = { on = false }

local function say(msg) ns.Print("Skins: " .. msg) end

local function custom() return type(ns.db.skinSame) == "table" and ns.db.skinSame or nil end

local function changed()
  ns.ResetTrophies()
  if ns.TrophiesChanged then ns.TrophiesChanged() end
end

local function setOn(on)
  local m = ns.skinMerge
  m.on, m.first = on, nil
  if on then
    say("Zusammenlegen an. Im Reiter „Trophäen“ erst die Trophäe anklicken, die bleibt, dann jede gleich aussehende."
      .. " Umschalt-Klick trennt eine Trophäe wieder. /fhp skins edit schaltet aus.")
  else
    say("Zusammenlegen aus. Nach /reload steht die eigene Gruppierung in den SavedVariables (skinSame).")
  end
  changed()
end

-- Sicherheitsabfrage; fn bei „Ja“, back: den Weg zurück zum Standard nennen
local function confirm(text, fn, back)
  StaticPopupDialogs.FOREVERHUNTERPETS_SKIN_GROUPS = StaticPopupDialogs.FOREVERHUNTERPETS_SKIN_GROUPS or {
    button1 = YES or "Ja",
    button2 = NO or "Nein",
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
  }
  local dlg = StaticPopupDialogs.FOREVERHUNTERPETS_SKIN_GROUPS
  dlg.text = back and (text .. "\n\n/fhp skins standard stellt den Standard jederzeit wieder her.") or text
  dlg.OnAccept = function() ns.SafeCall("skins", fn) end
  StaticPopup_Show("FOREVERHUNTERPETS_SKIN_GROUPS")
end

-- /fhp skins edit
function ns.SkinMergeToggle()
  if ns.skinMerge.on then setOn(false) return end
  if custom() then setOn(true) return end
  confirm("Den Standard verlassen und eine eigene Gruppierung anlegen? Sie beginnt als Kopie des Standards.", function()
    local copy = {}
    for d, main in pairs(D.sameSkin or {}) do
      if type(d) == "number" and type(main) == "number" and d ~= main then copy[d] = main end
    end
    ns.db.skinSame = copy
    say("eigene Gruppierung angelegt (Kopie des Standards).")
    setOn(true)
  end, true)
end

-- /fhp skins edit reset
function ns.SkinReset()
  local text = custom() and "Alle Gruppen der eigenen Gruppierung auflösen und von vorne beginnen? Jede Skin-Nummer steht dann einzeln."
    or "Den Standard verlassen und alle Gruppen auflösen? Jede Skin-Nummer steht dann einzeln, die eigene Gruppierung beginnt von vorne."
  confirm(text, function()
    ns.db.skinSame = {}
    say("alle Gruppen aufgelöst, jede Skin-Nummer einzeln.")
    setOn(true)
  end, true)
end

-- /fhp skins standard
function ns.SkinStandard()
  if not custom() then say("es gilt schon der Standard.") return end
  confirm("Die eigene Gruppierung löschen und zum Standard zurückkehren? Sie lässt sich danach nicht wiederherstellen.",
    function()
      ns.db.skinSame = nil
      ns.skinMerge.on, ns.skinMerge.first = false, nil
      say("eigene Gruppierung gelöscht, es gilt wieder der Standard.")
      changed()
    end)
end

-- Klick auf eine Kachel (tile aus ns.TrophyView); split: Umschalt-Klick
function ns.SkinMergeClick(tile, split)
  local m = ns.skinMerge
  if not (m.on and ns.db and type(tile) == "table" and type(tile.disp) == "number") then return end
  local same = custom()
  if not same then return end   -- an ist das Zusammenlegen nur mit eigener Gruppierung
  local main = tile.disp
  if split then
    local n = {}
    for _, d in ipairs(tile.members or {}) do
      if d ~= main then
        same[d] = nil
        n[#n + 1] = d
      end
    end
    if m.first == main then m.first = nil end   -- eine andere gewählte Kachel bleibt gewählt
    if #n > 0 then say(("%s von %d getrennt."):format(table.concat(n, ", "), main)) end
    changed()
    return
  end
  if not m.first then
    m.first = main
  elseif m.first == main then
    m.first = nil
  else
    local moved = {}
    for _, d in ipairs(tile.members or { main }) do
      if d ~= m.first then
        same[d] = m.first
        moved[#moved + 1] = d
      end
    end
    say(("%s → %d zusammengelegt."):format(table.concat(moved, ", "), m.first))
  end
  changed()
end

-- ---- Kameraabstand der Kacheln (Editiermodus /fhp skins edit, #298) ----
-- Abstand des ruhenden Modells (SetCamDistanceScale; kleiner = näher, das Tier wirkt größer). Vorrang: eigener Wert
-- der Kachel, Standard der Kachel, eigener Wert der Familie, Standard der Familie, CAM_DEFAULT. Die Werte einer Kachel
-- hängen an ihrer Haupt-Nummer und bleiben bei dieser Nummer, auch wenn sie zusammengelegt oder getrennt wird: Beim
-- Zusammenlegen gilt der Wert der bleibenden Kachel, der andere ruht und gilt nach dem Trennen wieder (Maintainer,
-- 20.12.2026). Standard: D.camFam und D.camSkin aus tools/eigene/kamera.json. Eigene Werte (ForeverHunterPetsDB.camFam,
-- camSkin) ergänzen den Standard Eintrag für Eintrag und ersetzen ihn nicht, anders als die Gruppierung; „Standard“
-- löscht nur den eigenen Eintrag. Der Import nimmt sie nach kamera.json.
ns.CAM_DEFAULT, ns.CAM_MIN, ns.CAM_MAX, ns.CAM_STEP = 1.6, 0.3, 3.0, 0.1

local function own(kind)
  local t = ns.db and ns.db[kind]
  return type(t) == "table" and t or nil
end
local function num(t, k) return t and type(t[k]) == "number" and t[k] or nil end

-- Abstand der Familie und woher er kommt: "eigen" oder "Standard"
function ns.FamCamDist(fam)
  local v = num(own("camFam"), fam)
  if v then return v, "eigen" end
  return num(D.camFam, fam) or ns.CAM_DEFAULT, "Standard"
end

-- Abstand einer Kachel (Haupt-Nummer main) und woher er kommt: "eigen", "Standard" (Wert der Kachel) oder "Familie"
function ns.SkinCamDist(fam, main)
  local v = num(own("camSkin"), main)
  if v then return v, "eigen" end
  v = num(D.camSkin, main)
  if v then return v, "Standard" end
  return (ns.FamCamDist(fam)), "Familie"
end

local function clamp(v)
  v = math.floor(v * 10 + 0.5) / 10
  return math.max(ns.CAM_MIN, math.min(ns.CAM_MAX, v))
end

-- Ein Schritt: kind "fam" (key = Familie) oder "skin" (key = Haupt-Nummer, fam für den Wert, von dem aus es losgeht);
-- delta < 0 holt näher. Nur im Editiermodus.
function ns.CamStep(kind, key, delta, fam)
  if not (ns.skinMerge.on and ns.db and type(key) == "number") then return end
  local cur = kind == "fam" and ns.FamCamDist(key) or ns.SkinCamDist(fam, key)
  local field = kind == "fam" and "camFam" or "camSkin"
  ns.db[field] = own(field) or {}
  ns.db[field][key] = clamp(cur + delta)
  if ns.TrophiesRedraw then ns.TrophiesRedraw() end
end

-- „Standard“: den eigenen Wert löschen, es gilt wieder der nächste in der Reihe
function ns.CamReset(kind, key)
  if not (ns.skinMerge.on and ns.db) then return end
  local t = own(kind == "fam" and "camFam" or "camSkin")
  if t then t[key] = nil end
  if ns.TrophiesRedraw then ns.TrophiesRedraw() end
end

-- ---- Eine Nummer aus einer Gruppe lösen (Gruppenansicht, #298) ----
-- d aus der Kachel mit der Haupt-Nummer main. Ist d die Haupt-Nummer, wird die kleinste übrige Nummer der Kachel die
-- neue; alle Einträge der eigenen Gruppierung, die zu main führten (auch Nummern ohne Tier in dieser Familie), zeigen
-- danach direkt auf sie, Ketten lösen sich dabei auf. Liefert die Haupt-Nummer der Gruppe danach (nil: nichts gelöst).
function ns.SkinRelease(main, d, members)
  local same = custom()
  if not (ns.skinMerge.on and same and type(main) == "number" and type(d) == "number") then return nil end
  local group = {}   -- alle Nummern, die heute unter main stehen
  for x in pairs(same) do
    if type(x) == "number" and ns.SkinMain(x) == main then group[#group + 1] = x end
  end
  local new = main
  if d == main then
    new = nil
    for _, x in ipairs(members or {}) do
      if x ~= main and (not new or x < new) then new = x end
    end
    if not new then return nil end   -- allein: nichts zu lösen
  end
  for _, x in ipairs(group) do same[x] = new end
  same[new], same[d] = nil, nil
  local m = ns.skinMerge
  if m.first == main and d == main then m.first = new end
  if d == main then
    say(("%d gelöst, neue Haupt-Nummer %d."):format(d, new))
  else
    say(("%d aus %d gelöst."):format(d, main))
  end
  changed()
  return new
end
