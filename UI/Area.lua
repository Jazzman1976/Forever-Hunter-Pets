-- Forever Hunter Pets · Reiter „Gebiet“: Fortschrittsbuch je Zone (Meilenstein M2, Inkremente E4 und E5).
-- Aufbau (Wunsch des Nutzers): oben die Zonenauswahl, vorn „Aktuelle Zone“ (#22). Links die Tiere der Zone, anklickbar, je mit dem Kästchen
-- aus „Fähigkeiten“ (Haken = Tier studiert) und dem Icon der Familie. Rechts oben die Karte, darunter die
-- Zähler „X von Y“. Punkte zeigt die Karte nur für das gewählte Tier (ns.Coords), ohne Auswahl nie. Im
-- Entdeckermodus sagen Tooltip der Zeile und Karte, was als Nächstes zu tun ist (#175). Der Name über der Karte öffnet
-- die Tierseite aus „Fähigkeiten“ und „Trophäen“ (#337).
-- Die Modi (Nutzer, 17.10.2026): Im Komplettmodus steht alles, was bekannt ist, vollständig da – jedes Tier mit
-- Namen, ohne Status. Im Entdeckermodus zählt nur, was man selbst gefunden hat: Tiere bleiben anonym
-- („verborgenes Tier“), bis man eine Fährte hat, ab da mit Namen und Status-Tag.
-- Zähler aus Core/Discover.lua (ns.ZoneProgress), X je Modus, immer „X von Y“ (#19).
-- Gleiches sieht im ganzen Addon gleich aus. Gezählt und gezeichnet wird beim Öffnen, beim Zonenwechsel und bei
-- einer Auswahl, nichts im Hintergrund. Zahl und Wort sind maßgeblich, Balken und Symbole nur zusätzlich.
local _, ns = ...
local L = ns.L
local W = ns.W
local D = ns.Data

local LEFT_W, GAP, FILTER_H, COUNT_H = 400, 12, 32, 18   -- wie die Liste in „Fähigkeiten“
local ROW_H, BAR_H = 40, 8
-- Einzug der zweiten Spalte unter der Karte (#331). 82 ist der größte Wert, mit dem 12 Lehrtiere in eine Reihe passen:
-- Die 12. Kachel endet genau am Rand der Karte. Die Titel links dürfen höchstens gut 75 breit sein, in jeder Sprache
local LABEL_W = 82
-- Kacheln unter „Fähigkeiten“ (#19): Platz mit Rand 25, Bild 22 (#300); TILE_LINES gilt auch für die Lehrtiere
local TILE, TILE_ICON, TILE_GAP, TILE_LINES = 25, 22, 3, 2
-- Lehrtiere als runde Icons (#300): Bild 22 (zuerst 20, größer mit dem dünneren Ring), Platz mit Ring 30, Abstand
-- der Mitten 32. Zwei Reihen mit je 12 (#331); mehr Höhe ist unter der Karte nicht frei
local BEAST_TILE, BEAST_ROOM, BEAST_STEP = 22, 30, 32
local LIST_ICON = 26
local MAX_PINS = 150
local ICON_UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark"
local ICON_DONE = "Interface\\RAIDFRAME\\ReadyCheck-Ready"   -- Zone, in der alles gefunden ist (#180)
local HEAD_H = 24   -- Überschrift einer Gruppe in der Liste (#300)
local STATUS = { known = { order = 1 }, found = { order = 2 }, track = { order = 3 } }   -- Entdeckermodus

local CURRENT = "current"   -- Wert der Auswahl „Aktuelle Zone“ (#22), wie in „Fähigkeiten“

-- Familie und Stufe eines Tiers: aus den Daten, sonst aus der Sichtung (eigene sofort, fremde ab der Schwelle)
local function famAndLevel(npc)
  local b = D.beasts[npc]
  local seen = ns.TrustedSighting and ns.TrustedSighting(npc)   -- fremde erst ab der Schwelle (#103)
  local fam = ns.BeastFamily(npc)
  local level
  if b and b.min then level = ns.LevelText(b)
  elseif seen then level = ns.LevelText(seen) end   -- mit „?“, wenn unsicher (#136)
  return fam, level
end

local function classMark(npc) return ns.ClassMark((ns.BeastInfo(npc) or {}).cls) end

-- Tooltip einer Zeile: Name, dann je Fähigkeit Icon, Name und Rang – oder „Keine Daten“ bzw. „lehrt nichts“.
-- Nicht Belegtes mit „?“ bzw. „!“ hinter dem Rang, wie im Tooltip des Tiers (#40); dahinter „– fehlt dir“ (grün) oder
-- „– hast du“ (grau), ebenfalls wie dort (#314), beim Angriffstempo nichts.
-- Entdeckermodus, noch nicht studiert (#173): bei „Tier gefunden“ nur, ob es etwas lehrt (ns.TeachSummary), bei der
-- Fährte nichts. st: Status in der Zone (nil bei den Kacheln, dort stehen nur studierte Tiere).
-- Darunter in Gold der Hinweis, was als Nächstes zu tun ist (#175, ns.StatusHint). Ein verborgenes Tier (Noch nie
-- gesehen) trägt als Titel „verborgenes Tier“ und nur den Hinweis: Name und Lehre verrieten, was die Liste verbirgt.
-- Die Einstufung („Rar“) steht auch beim verborgenen Tier, dazu bei besonderen, warum sie schwer zu finden sind (why,
-- #300; Maintainer, 22.12.2026: Dass ein Tier rar ist, darf man vorher wissen).
local function teachTooltip(owner, npc, st, zone, why)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  local hidden = st == "unknown"
  GameTooltip:SetText((hidden and L["hidden beast"] or ns.BeastName(npc)) .. classMark(npc))
  local special = hidden and ns.SpecialHint(why, zone)
  if special then GameTooltip:AddLine(special, 0.8, 0.8, 0.8, true) end
  local info = not hidden and ns.TeachInfo(npc, ns.Discovering())
  if hidden then   -- nur der Hinweis unten
  elseif ns.Discovering() and not ns.Studied(npc) then
    if st == "found" then GameTooltip:AddLine((ns.TeachSummary(npc)), 0.8, 0.8, 0.8) end
  elseif not info then
    GameTooltip:AddLine(ns.NoData(), 0.8, 0.8, 0.8)
  elseif #info == 0 then
    GameTooltip:AddLine(L["teaches nothing"] .. ns.ConfMark(info.conf), 0.8, 0.8, 0.8)
  else
    for _, e in ipairs(info) do
      local rank = ns.RankLabel(e.a, e.r)
      local state, red, green, blue = ns.KnownState(e.a, e.r)
      -- „! hat dein Pet“ wie in der Liste „Fähigkeiten“ (#278)
      GameTooltip:AddLine(("|T%s:16:16|t %s"):format(ns.AbilityIcon(e.a), ns.AbilityName(e.a))
        .. (rank ~= "" and (" · " .. rank) or "") .. ns.TeachMark(e.a, e.r, e.conf)
        .. (state and (" – " .. (state == "known" and L["you have it"] or L["you lack it"])) or "")
        .. (e.r and ns.PetAhead(e.a, e.r) and ("  " .. ns.PetAheadMark(L["your pet has it"])) or ""),
        red or 1, green or 1, blue or 1)
    end
  end
  local hint = st and ns.StatusHint(st, zone, npc)
  if hint then GameTooltip:AddLine(hint, 1, 0.82, 0, true) end   -- gold wie die Hinweise im Tier-Tooltip (#23)
  GameTooltip:AddLine(L["Click: show on the map"], 0.4, 0.8, 1)
  GameTooltip:Show()
end

function ns.BuildArea(parent)
  local v = {}
  local zones = ns.DiscoverZones()
  local RIGHT_W = ns.CONTENT_W - LEFT_W - GAP
  local H = ns.CONTENT_H - FILTER_H

  local empty = W.Text(parent, "GameFontDisable", true)
  empty:SetPoint("TOPLEFT", 4, -8)
  empty:SetWidth(ns.CONTENT_W - 8)
  empty:SetText(L["No zone with beasts known yet."])
  empty:SetShown(#zones == 0)
  if #zones == 0 then
    function v:Render() end
    return v
  end

  -- „Aktuelle Zone“ steht vorn und ist vorgewählt (Wunsch des Nutzers, #22): sie folgt dem Spieler, auch in eine
  -- Zone ohne bekannte Tiere – dort steht ein Hinweis, statt still in eine andere Zone zu springen. Eine feste
  -- Zone bleibt, bis man wieder „Aktuelle Zone“ wählt. Gemerkt wird nichts über die Sitzung hinaus.
  local zone, selected, follow = nil, nil, true
  local dd
  -- „Wo lohnt sich die Jagd?“ (#180): Im Entdeckermodus trägt jede Zone ihren eigenen Stand, „Brachland 3/12“
  -- (gefundene von allen Tieren, wie der Zähler „Tiere“), eine Zone mit allem gefunden zusätzlich einen Haken, damit
  -- „fertig“ nicht nur an der Zahl hängt. Ganz oben eine Zeile ohne Wahl mit der Summe über alle Gebiete
  -- (Gesamtfortschritt, #53). Sortiert bleibt alphabetisch (ns.DiscoverZones). Im Komplettmodus kein Stand: „3/12“
  -- hieße dort „bei 3 von 12 ist die Lehre bekannt“, ein Stand des Datensammelns, kein eigener.
  local tallies, sum = {}, nil
  local function zoneLabel(z)
    local t = tallies[z]
    if not t then return ns.ZoneName(z) end
    local done = t.beasts > 0 and t.found >= t.beasts
    return (done and ("|T%s:14:14|t "):format(ICON_DONE) or "") .. ("%s %d/%d"):format(ns.ZoneName(z), t.found, t.beasts)
  end
  local function zoneOptions()
    local options = {}
    if sum then
      options[1] = { header = (L["All zones: %d of %d beasts found"]):format(sum.found, sum.beasts) }
    end
    options[#options + 1] = { value = CURRENT, label = L["Current zone"] }
    for _, z in ipairs(zones) do options[#options + 1] = { value = z, label = zoneLabel(z) } end
    return options
  end
  -- Zonenliste neu lesen (eine frisch entdeckte Zone erscheint ohne /reload), neu zählen und der aktuellen Zone folgen
  local function followZone()
    zones = ns.DiscoverZones()
    if ns.Discovering() then
      tallies, sum = ns.ZoneTallies(zones)
    else
      tallies, sum = {}, nil
    end
    dd:SetOptions(zoneOptions())
    if not follow then return end
    local here = ns.HereZone()
    if here ~= zone then selected = nil end
    zone = here or zone or zones[1]   -- ohne Karte (etwa in mancher Instanz) bleibt die letzte Zone
    dd.label:SetText(L["Current zone"] .. (zone and (": " .. zoneLabel(zone)) or ""))
  end
  dd = W.Dropdown(parent, LEFT_W, zoneOptions(), function(value)
    follow = value == CURRENT
    if not follow then zone, selected = value, nil end
    v.closePage()
    v:Render()
  end)
  dd:SetPoint("TOPLEFT", 0, 0)
  dd:SetValue(CURRENT)

  -- ---- links: die Tiere der Zone ----
  local list = W.Scroll(parent, LEFT_W, H - COUNT_H)
  list:SetPoint("TOPLEFT", 0, -FILTER_H)
  -- Fußnote unten links wie in „Fähigkeiten“ und „Ausbildung“: die Fundorte der Zone (#19)
  local foot = W.Text(parent, "GameFontDisableSmall")
  foot:SetPoint("BOTTOMLEFT", 2, 0)
  -- „Aktuelle Zone“ kann eine Zone ohne bekannte Tiere sein, etwa eine Hauptstadt (#22)
  local none = W.Text(list.content, "GameFontDisable", true)
  none:SetPoint("TOPLEFT", 4, -8)
  none:SetWidth(list.contentWidth - 8)
  none:SetText(L["No beasts known in this zone yet."])
  -- „Neu in dieser Zone“ (#66) steht über den Tieren; unter den Zählern ist kein Platz mehr
  local news = W.Text(list.content, "GameFontHighlightSmall", true)
  news:SetPoint("TOPLEFT", 8, -6)
  news:SetWidth(list.contentWidth - 16)
  news:SetTextColor(0.62, 0.83, 0.37)
  news:Hide()
  local LW = list.contentWidth
  local rows = W.Pool(function()
    local b = CreateFrame("Button", nil, list.content)
    b:SetSize(LW, ROW_H)
    b.sel = W.Selection(b)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.06)
    -- das Kästchen aus „Fähigkeiten“, hier nur zur Anzeige
    b.box = W.CheckBox(b)
    b.box:SetPoint("LEFT", 6, 0)
    b.box:EnableMouse(false)
    b.icon = W.BeastIcon(b, LIST_ICON)
    b.icon:SetPoint("CENTER", b, "LEFT", 46, 0)
    b.name = W.Text(b, "GameFontHighlight")
    b.name:SetPoint("TOPLEFT", 76, -4)   -- rechts vom Flügel des silbernen Drachen
    b.name:SetPoint("TOPRIGHT", -4, -4)
    b.sub = W.Text(b, "GameFontHighlightSmall")
    b.sub:SetPoint("TOPLEFT", 76, -22)
    b.sub:SetPoint("TOPRIGHT", -4, -22)
    b:SetScript("OnEnter", function(self)
      if self.npc then teachTooltip(self, self.npc, self.st, self.zone, self.why) end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
      if not self.npc then return end
      selected = self.npc   -- keine Abwahl: ohne Auswahl stünden alle Fundorte der Zone auf der Karte
      v.closePage()         -- „Klick: Karte zeigen“ gilt auch für das Tier, dessen Tierseite offen ist (#337)
      v:Render()
    end)
    return b
  end)

  -- Überschrift einer Gruppe (#300): Name und Zahl, darunter ein Strich
  local heads = W.Pool(function()
    local h = CreateFrame("Frame", nil, list.content)
    h:SetSize(LW, HEAD_H)
    h.name = W.Text(h, "GameFontNormal")
    h.name:SetPoint("BOTTOMLEFT", 6, 5)
    h.count = W.Text(h, "GameFontNormal")
    h.count:SetPoint("BOTTOMRIGHT", -8, 5)
    local line = h:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.25)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", 0, 1)
    line:SetPoint("BOTTOMRIGHT", 0, 1)
    return h
  end)

  -- ---- rechts: oben die Karte, darunter die Zähler ----
  local right = CreateFrame("Frame", nil, parent)
  right:SetPoint("TOPLEFT", LEFT_W + GAP, -FILTER_H)
  right:SetSize(RIGHT_W, H)
  -- Titel in der Kopfzeile neben der Zonenauswahl, die Karte bündig mit der Liste (wie in „Ausbildung“)
  local head = CreateFrame("Frame", nil, parent)
  head:SetPoint("TOPLEFT", LEFT_W + GAP, 0)
  head:SetSize(RIGHT_W, 24)
  local mapTitle = W.Text(head, "GameFontNormal")
  mapTitle:SetPoint("LEFT")
  mapTitle:SetWidth(RIGHT_W)

  -- ---- Tierseite (#337) ----
  -- Der Titel ist ein Link auf die Tierseite, die auch „Fähigkeiten“ und „Trophäen“ zeigen, mit „>“ als Gegenstück zu
  -- „< Zurück“, sonst sähe er aus wie eine Überschrift. Im Entdeckermodus erst ab „Tier studiert“, wie in „Trophäen“:
  -- Die Seite zeigt das Aussehen, das man sich dort verdient. Ein hier verborgenes Tier hat nie einen Link.
  -- Die Seite entsteht beim ersten Klick, vorher kostet sie nichts. Sie steht an der Stelle von Titel, Karte und Zählern.
  local page
  v.closePage = function()
    if not (page and page:IsShown()) then return end
    page:Hide()
    head:Show()
    right:Show()
  end
  local function hasPage(npc)
    if not npc then return false end
    return not ns.Discovering() or (ns.BeastStatus(npc, zone) ~= "unknown" and ns.Studied(npc))
  end
  local link = CreateFrame("Button", nil, head)
  link:SetPoint("LEFT", -4, 0)
  link:SetHeight(22)
  link.hl = link:CreateTexture(nil, "HIGHLIGHT")
  link.hl:SetAllPoints()
  link.hl:SetColorTexture(1, 1, 1, 0.06)
  link:SetScript("OnEnter", function(self)
    if not selected then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(ns.BeastName(selected))
    GameTooltip:AddLine(ns.BeastHeadLine(selected), 1, 1, 1)
    GameTooltip:AddLine(L["Click: open the beast page"], 0.4, 0.8, 1)
    GameTooltip:Show()
  end)
  link:SetScript("OnLeave", function() GameTooltip:Hide() end)
  link:SetScript("OnClick", function()
    if not hasPage(selected) then return end
    GameTooltip:Hide()
    if not page then
      page = ns.BuildBeastPage(parent, RIGHT_W, ns.CONTENT_H)
      page:SetPoint("TOPLEFT", LEFT_W + GAP, 0)
      page.onBack = v.closePage
      v.page = page   -- für die Prüfung ohne Spiel (t337)
    end
    head:Hide()
    right:Hide()
    page.from = zone
    page:Open(selected, { zone = zone })
  end)
  v.link, v.title, v.head, v.right = link, mapTitle, head, right   -- für die Prüfung ohne Spiel (t337)
  local mapH = math.floor(RIGHT_W * 668 / 1002)
  local canvas = ns.CreateMapCanvas(right, RIGHT_W, mapH)
  canvas:SetPoint("TOPLEFT", 0, 0)
  local mapInfo = W.Text(right, "GameFontHighlightSmall", true)
  mapInfo:SetPoint("TOPLEFT", canvas, "BOTTOMLEFT", 0, -6)
  mapInfo:SetWidth(RIGHT_W)

  local barW = RIGHT_W - LABEL_W - 8
  local yBeasts = -(mapH + 30)
  -- Titel links kurz, daneben der Wert als ganzer Satz (#176), der umbrechen darf; Lage setzt layoutCounters
  local function row(label, withBar)
    local r = {}
    r.label = W.Text(right, "GameFontNormal")
    r.label:SetWidth(LABEL_W)
    r.label:SetText(label)
    r.value = W.Text(right, "GameFontHighlight", true)
    r.value:SetWidth(RIGHT_W - LABEL_W)
    if withBar then
      r.bar = CreateFrame("Frame", nil, right)
      r.bar:SetSize(barW, BAR_H)
      r.bar:SetPoint("TOPLEFT", r.value, "BOTTOMLEFT", 0, -5)
      W.Fill(r.bar, 1, 1, 1, 0.1)
      r.fill = r.bar:CreateTexture(nil, "ARTWORK")
      r.fill:SetPoint("TOPLEFT")
      r.fill:SetPoint("BOTTOMLEFT")
      r.fill:SetColorTexture(0.62, 0.83, 0.37, 0.9)
    end
    return r
  end
  local function setBar(r, x, total)
    if not r.bar then return end
    local share = total > 0 and math.min(1, x / total) or 0
    r.fill:SetWidth(math.max(0.001, barW * share))
    r.fill:SetShown(share > 0)
  end
  -- Immer „X von Y …“, auch wenn alles bekannt ist (#19): eine nackte Zahl wirkte über den Kacheln wie ein
  -- kaputter Umbruch, und alle drei Zähler sollen gleich aussehen (Wunsch des Nutzers). Der Balken bleibt, dann voll.
  -- Seit #176 ganze Sätze, je Modus eigene: „Du hast 5 von 22 Tieren gefunden“ bzw. „Bei 15 von 22 Tieren ist
  -- bekannt, was sie lehren“.
  local function showCount(r, x, total, fmt)
    r.value:SetText((L[fmt]):format(x, total))
    setBar(r, x, total)
  end
  local beasts = row(L["Beasts"], true)
  -- Was die Status bedeuten, beim Überfahren des Zählers (Wunsch des Nutzers: nicht selbsterklärend); die Höhe
  -- folgt dem Satz (layoutCounters)
  local beastsHover = CreateFrame("Frame", nil, right)
  beastsHover:SetPoint("TOPLEFT", 0, yBeasts)
  beastsHover:SetSize(RIGHT_W, 34)
  beastsHover:EnableMouse(true)
  beastsHover:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["Beasts"], 1, 1, 1)
    if ns.Discovering() then
      -- je Status mit seinem Kästchen (#174), denn hier werden die Status erklärt
      local function line(st, box, text)
        GameTooltip:AddLine(ns.StatusWord(st) .. " (" .. L[box] .. "): " .. L[text], 0.8, 0.8, 0.8, true)
      end
      line("unknown", "no box", "You have never seen it in this zone, so it is listed as a hidden beast.")
      line("track", "empty box", "You saw it in this zone, but were never close to it. It is not on your map yet.")
      line("found", "dot", "You were close to it in this zone, so its spawn point is on your map.")
      line("known", "tick", "Found, and you have tamed it, so you know what it teaches.")
      -- seit #176 wächst der Zähler „Tiere“ schon mit dem Fund
      GameTooltip:AddLine((L["The “%s” counter grows from “%s”, teaching beasts and ranks with “%s”."]):format(
        L["Beasts"], ns.StatusWord("found"), ns.StatusWord("known")), 0.8, 0.8, 0.8, true)
    else
      GameTooltip:AddLine(L["Known: the data or a taming shows what it teaches."], 0.8, 0.8, 0.8, true)
    end
    GameTooltip:AddLine(L["Special beasts are rare or elite, or have been seen in only a few places in this zone. Many of them are hard to find."],
      0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  beastsHover:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local teachers = row(L["Teachers"], false)   -- englisch kurz, sonst schneidet der Client den Titel ab (#331)
  local ranks = row(L["Abilities"], false)

  -- ---- Kacheln (#19): je Lehrtier und je Rang eine, noch verborgen mit dem Fragezeichen der Liste ----
  -- „Ich muss diese Kachel noch aufdecken“ (Wunsch des Nutzers). Der Tooltip unterscheidet doppelte Icons.
  -- Lehrtiere rund mit Rahmen (beast, #300), Ränge eckig mit demselben Rand
  local function tilePool(beast)
    local room = beast and BEAST_ROOM or TILE
    return W.Pool(function()
      local b = CreateFrame("Button", nil, right)
      b:SetSize(room, room)
      b.bg = W.Fill(b, 1, 1, 1, 0.1)
      if beast then
        b.icon = W.BeastIcon(b, BEAST_TILE)
        b.icon:SetPoint("CENTER")
      else
        b.icon = W.AbilityIcon(b, TILE_ICON)
        b.icon:SetPoint("CENTER")
        b.lack = W.LackMark(b)   -- Rang fehlt dem Jäger (#314)
      end
      b.more = W.Text(b, "GameFontHighlightSmall")
      b.more:SetPoint("CENTER")
      local hl = b:CreateTexture(nil, "HIGHLIGHT")
      hl:SetAllPoints()
      if beast then
        hl:SetTexture(W.DISK)
        hl:SetVertexColor(1, 1, 1, 0.15)
      else
        hl:SetColorTexture(1, 1, 1, 0.15)
      end
      b:SetScript("OnEnter", function(self) if self.tip then self.tip(self) end end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      b:SetScript("OnClick", function(self) if self.click then self.click() end end)
      return b
    end)
  end
  local teacherTiles, rankTiles = tilePool(true), tilePool()
  -- Platz einer Kachel und Abstand von einer zur nächsten, in beide Richtungen
  local ROUND, SQUARE = { room = BEAST_ROOM, step = BEAST_STEP }, { room = TILE, step = TILE + TILE_GAP }
  for _, g in ipairs({ ROUND, SQUARE }) do
    g.perLine = math.max(1, math.floor((RIGHT_W - LABEL_W + g.step - g.room) / g.step))
  end

  local function simpleTip(text)
    return function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(text, 1, 1, 1)
      GameTooltip:Show()
    end
  end

  -- grid: ROUND oder SQUARE. Kacheln ab (LABEL_W, top), höchstens TILE_LINES Zeilen; was nicht passt, fasst „+n“ zusammen.
  -- Liefert die Zahl der belegten Zeilen.
  local function drawTiles(pool, items, top, fill, grid)
    pool:Reset()
    local perLine = grid.perLine
    -- Kacheln werden wiederverwendet: das x (#314) jedes Mal zuerst aus, auch bei „+n“
    local function take()
      local b = pool:Get()
      if b.lack then b.lack:SetShown(false) end
      return b
    end
    local max = perLine * TILE_LINES
    local shown = #items > max and max - 1 or #items
    local function place(b, i)
      local col, line = (i - 1) % perLine, math.floor((i - 1) / perLine)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", right, "TOPLEFT", LABEL_W + col * grid.step, top - line * grid.step)
    end
    for i = 1, shown do
      local b = take()
      b.bg:Hide()
      b.icon:Show()
      if b.icon.rim then b.icon.rim:Show() end
      b.more:SetText("")
      b.click = nil
      fill(b, items[i])
      place(b, i)
    end
    if shown < #items then
      local b = take()
      b.bg:Show()
      b.icon:Hide()
      if b.icon.SetClass then b.icon:SetClass(false) end
      if b.icon.rim then b.icon.rim:Hide() end
      b.more:SetText("+" .. (#items - shown))
      b.click = nil
      b.tip = simpleTip((L["%d more"]):format(#items - shown))
      place(b, shown + 1)
    end
    local n = math.min(#items, max)
    return n == 0 and 0 or math.ceil(n / perLine)
  end

  local function fillTeacher(b, item)
    local cls = (ns.BeastInfo(item.npc) or {}).cls
    b.icon:SetClass(cls)
    -- der Drache ragt über seine Kachel hinaus und liegt vor den Nachbarn
    b:SetFrameLevel(right:GetFrameLevel() + (ns.ClassWord(cls) and 3 or 2))
    if item.known then
      b.icon:SetFace((ns.FamilyIcon(ns.BeastFamily(item.npc))))
      b.tip = function(self) teachTooltip(self, item.npc) end
      b.click = function()
        selected = item.npc
        v:Render()
      end
    else
      b.icon:SetFace(nil)
      b.tip = simpleTip(L["teaching beast not studied yet"] .. classMark(item.npc))
    end
  end

  -- Das leichteste Lehrtier dieser Zone für einen Rang, nach der Bewertung aus „Fähigkeiten“ (ns.Teachers:
  -- belegte zuerst, dann der geringste Aufwand; im Entdeckermodus nur selbst identifizierte). Blenden die
  -- Einstellungen alle aus (etwa unsichere Belegung), das erste erkannte Lehrtier der Zone (item.npcs).
  local function easiestHere(item)
    local here = ns.BeastsIn(zone)
    for _, t in ipairs(ns.Teachers(item.a, item.r)) do
      if here[t.id] then return t.id end
    end
    return item.npcs and item.npcs[1]
  end

  -- Entdeckter Rang: fehlt er dem Jäger, ein kleines rotes x, dazu das Wort im Tooltip (#314). Markiert ist das
  -- Fehlende, nicht das Gelernte: Hat man alles, ist die Ansicht wieder ruhig. Nicht entdeckt: weder x noch Wort, auch
  -- wenn man den Rang anderswo gelernt hat, sonst verriete die Kachel, was dahintersteckt.
  local function fillRank(b, item)
    if item.found and item.a then
      b.lack:SetShown(ns.KnownState(item.a, item.r) == "lacking")
      b.icon:SetTexture(ns.AbilityIcon(item.a))
      local rank = ns.RankLabel(item.a, item.r)
      local npc = easiestHere(item)
      b.tip = function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        -- „?“ bzw. „!“, wenn kein gezeigtes Lehrtier der Zone den Rang belegt lehrt (#40)
        GameTooltip:SetText(ns.AbilityName(item.a) .. (rank ~= "" and (" · " .. rank) or "")
          .. ns.TeachMark(item.a, item.r, item.conf), 1, 1, 1)
        local state, red, green, blue = ns.KnownState(item.a, item.r)
        if state then
          GameTooltip:AddLine(state == "known" and L["You have it"] or L["You lack it"], red, green, blue)
        end
        -- das Pet kann den Rang, du noch nicht: wie in der Liste „Fähigkeiten“ (#278)
        if item.r and ns.PetAhead(item.a, item.r) then GameTooltip:AddLine(ns.PetAheadMark(L["your pet has it"])) end
        if npc then
          GameTooltip:AddLine(ns.BeastName(npc), 0.8, 0.8, 0.8)
          GameTooltip:AddLine(L["Click: show on the map"], 0.4, 0.8, 1)
        end
        GameTooltip:Show()
      end
      if npc then
        b.click = function()
          selected = npc
          v:Render()
        end
      end
    else
      b.icon:SetTexture(ICON_UNKNOWN)
      b.tip = simpleTip(L["rank not discovered yet"])
    end
  end

  -- Die Zähler unter der Karte stehen untereinander; Sätze, die umbrechen, und die Kacheln schieben die folgenden
  -- nach unten (#176: um die tatsächliche Höhe, vorher feste 22 px je Zeile)
  local function anchor(r, top)
    r.label:ClearAllPoints()
    r.label:SetPoint("TOPLEFT", 0, top)
    r.value:ClearAllPoints()
    r.value:SetPoint("TOPLEFT", LABEL_W, top)
  end
  local function textH(r) return math.max(14, math.ceil(r.value:GetStringHeight())) end
  local function layoutCounters(p)
    local top = yBeasts
    anchor(beasts, top)
    local h = textH(beasts) + 5 + BAR_H + 7   -- Satz, Abstand, Balken, Luft (bei einer Zeile wie bisher 34)
    beastsHover:SetHeight(h)
    top = top - h
    anchor(teachers, top)
    local below = textH(teachers) + 8
    local lines = drawTiles(teacherTiles, p.teacherList, top - below, fillTeacher, ROUND)
    top = top - below - lines * BEAST_STEP - (lines > 0 and 8 or 2)
    anchor(ranks, top)
    drawTiles(rankTiles, p.rankList, top - (textH(ranks) + 8), fillRank, SQUARE)
  end

  -- ---- Neu in dieser Zone (#66) ----
  -- Wächst eine Zone, weil andere Jäger dort ein Tier entdeckt haben (fremde Zellen und Zähmungen, im Spiel geteilt,
  -- oder neue Stammdaten), soll das wie eine gute Nachricht wirken, nicht wie ein Rückschritt von „8 von 8“ auf
  -- „8 von 9“. Gemerkt werden je Charakter die Tiere, die man zuletzt in der Zone sah:
  -- ForeverHunterPetsCharDB.zoneSeen[uiMapID] = "npc,npc,…". Neu durch andere ist, was jetzt dasteht, beim letzten
  -- Mal nicht, und was man selbst nicht gefunden hat (Status „unknown“). Nur Entdeckermodus; beim ersten Besuch
  -- einer Zone wird nur gemerkt. Die Zeile bleibt, bis man eine andere Zone wählt oder das Fenster schließt.
  local newsFor, newsN = nil, 0
  local function checkNews()
    if newsFor == zone then return end
    newsFor, newsN = zone, 0
    if not ns.Discovering() then return end
    ns.char.zoneSeen = ns.char.zoneSeen or {}
    local before = ns.char.zoneSeen[zone]
    local ids = {}
    for npc in pairs(ns.BeastsIn(zone)) do ids[#ids + 1] = tostring(npc) end
    table.sort(ids)
    ns.char.zoneSeen[zone] = table.concat(ids, ",")
    if not before then return end
    local old = {}
    for id in before:gmatch("%d+") do old[id] = true end
    for _, id in ipairs(ids) do
      if not old[id] and ns.BeastStatus(tonumber(id), zone) == "unknown" then newsN = newsN + 1 end
    end
  end
  -- am Inhaltsbereich des Fensters, nicht am Reiter: ein Wechsel des Reiters lässt die Zeile stehen
  parent:GetParent():HookScript("OnHide", function() newsFor = nil end)
  ns.OnModeChanged(function() newsFor = nil end)

  -- ---- Zeichnen ----
  -- p: ns.ZoneProgress der Zone
  local function drawList(p)
    rows:Reset()
    heads:Reset()
    local discover = ns.Discovering()
    -- Einträge: Entdeckermodus nach Status (studiert, gefunden, Fährte, noch nie gesehen), noch nie gesehene anonym,
    -- aber anklickbar (#175: Tooltip und Karte sagen, was zu tun ist); Komplettmodus jedes Tier mit Namen, die mit
    -- bekannter Lehre zuerst. Zwei Gruppen (#300): erst die allgemeinen Tiere, dann die besonderen
    local entries = {}
    for npc, here in pairs(ns.BeastsIn(zone)) do
      local e = { npc = npc, unsure = here == ns.CONF_UNSURE, why = p.specialOf[npc] }
      if discover then
        e.st = ns.BeastStatus(npc, zone)
        e.hidden = STATUS[e.st] == nil
        e.order = e.hidden and 9 or STATUS[e.st].order
      else
        e.st = ns.TeachInfo(npc, false) and "known" or "open"
        e.order = e.st == "known" and 1 or 2
      end
      if not e.hidden then
        e.name = ns.BeastName(npc)
        e.key = W.SortKey(e.name)   -- „König“ vor „Kurzens“, wie in den anderen Reitern
        -- nur durch unsichere fremde Fundorte in dieser Zone (#136): „?“ hinter dem Namen, einmal
        if e.unsure and e.name:sub(-1) ~= "?" then e.name = e.name .. ns.ConfMark(ns.CONF_UNSURE) end
      end
      entries[#entries + 1] = e
    end
    table.sort(entries, function(a, b)
      if (a.why == nil) ~= (b.why == nil) then return a.why == nil end
      if a.order ~= b.order then return a.order < b.order end
      if a.key and b.key and a.key ~= b.key then return a.key < b.key end
      return a.npc < b.npc
    end)
    -- Sobald es in der Zone etwas anzuklicken gibt, ist immer ein Tier gewählt (Wunsch des Nutzers: sonst
    -- stehen hunderte Punkte auf der Karte). Fehlt die Auswahl in der Liste, nimmt sie das erste Tier – erst die mit
    -- Status, auch wenn es unter den besonderen steht (#300), dann die verborgenen (#175).
    local keep, first
    for _, e in ipairs(entries) do
      if e.npc == selected then keep = true break end
      if not first and not e.hidden then first = e end
    end
    first = first or entries[1]
    if not keep then selected = first and first.npc or nil end
    none:SetShown(#entries == 0)
    local ry = 0
    news:SetShown(newsN > 0)
    if newsN > 0 then
      news:SetText(newsN == 1 and L["+ Since you last looked here, other hunters have discovered 1 new beast – the hunt goes on."]
        or (L["+ Since you last looked here, other hunters have discovered %d new beasts – the hunt goes on."]):format(newsN))
      ry = news:GetStringHeight() + 12
    end
    -- Zahl an der Überschrift: im Entdeckermodus „gefunden/alle“, im Komplettmodus alle
    local function heading(name, x, total)
      local h = heads:Get()
      h:ClearAllPoints()
      h:SetPoint("TOPLEFT", 0, -ry)
      h.name:SetText(name)
      h.count:SetText(discover and (x .. "/" .. total) or tostring(total))
      ry = ry + HEAD_H
    end
    local group
    for _, e in ipairs(entries) do
      local now = e.why and "special" or "common"
      if now ~= group then
        group = now
        if e.why then
          heading(L["Special beasts"], p.specialKnown, p.special)
        else
          heading(L["Common beasts"], p.beastsKnown - p.specialKnown, p.beasts - p.special)
        end
      end
      local r = rows:Get()
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, -ry)
      local fam, level = famAndLevel(e.npc)
      local where = {}
      if fam then where[#where + 1] = ns.BeastFamilyText(e.npc) end
      if level then where[#where + 1] = (L["Level %s"]):format(level) end
      -- Entdeckermodus (#174): jede Stufe in eigener Form – kein Kästchen (noch nie gesehen), leer (Fährte),
      -- Punkt (Tier gefunden), Haken (Tier studiert); bis #174 erst ab „Tier gefunden“ (leer).
      -- Komplettmodus: leeres Kästchen = noch unklar, was es lehrt, Haken = bekannt
      r.box:SetShown(not discover or e.st ~= "unknown")
      r.box.dot:SetShown(e.st == "found")
      r.box.check:SetShown(e.st == "known")
      r.npc, r.st, r.zone, r.why = e.npc, discover and e.st or nil, zone, e.why
      r.icon:SetClass((ns.BeastInfo(e.npc) or {}).cls)   -- auch beim verborgenen Tier (#300)
      if not e.hidden then
        r.icon:SetFace((ns.FamilyIcon(fam)))
        r.name:SetText(e.name .. classMark(e.npc))
        if discover then table.insert(where, 1, ns.StatusWord(e.st)) end   -- Status-Tag nur im Entdeckermodus
        local teach = ns.TeachText(e.npc, r.st)   -- Entdeckermodus: bei der Fährte nichts (#173)
        if teach then where[#where + 1] = teach end
        r.sub:SetText(table.concat(where, " · "))
      else
        -- noch nie gesehen (nur Entdeckermodus): anonym, bis man eine Fährte hat, aber anklickbar (#175)
        r.icon:SetFace(nil)
        r.name:SetText(L["hidden beast"] .. classMark(e.npc))
        -- sonst wirkt es wie eine Lücke in den Daten (#19): man kennt es, muss es aber selbst finden
        -- besondere Tiere (#300): ehrlich sagen, dass die Suche dauern kann
        r.sub:SetText(ns.SpecialHint(e.why, zone) or L["Go on the prowl and find it."])
      end
      r.sel:SetShown(e.npc == selected)
      ry = ry + ROW_H
    end
    list:SetContentHeight(ry)
  end

  local function drawMap(p)
    local pts, hint = {}, nil
    if selected then
      pts = ns.Coords(selected, zone)
      local st = ns.Discovering() and ns.BeastStatus(selected, zone)
      -- ein verborgenes Tier ohne Namen, sonst verriete der Titel, was die Liste verbirgt (#175)
      mapTitle:SetText((st == "unknown" and L["hidden beast"] or ns.BeastName(selected)) .. classMark(selected)
        .. (hasPage(selected) and " >" or ""))
      -- ohne Fundort sagt die Karte im Entdeckermodus, wie es weitergeht (#175)
      if st and #pts == 0 then hint = ns.MapHint(st, selected, p.specialOf[selected]) end
    else
      -- nichts anklickbar: leere Karte, in beiden Modi gleich
      mapTitle:SetText(L["No beast found yet"])
    end
    link:SetShown(hasPage(selected))
    link:SetWidth(math.min(RIGHT_W, mapTitle:GetStringWidth()) + 8)
    -- Instanz (#231): Das Spiel hat keine Karte und das Addon keine Fundorte darin. Wie das Spiel drinnen zeigt die
    -- Karte die Welt (Azeroth), ohne Pins, mit dem Namen der Instanz und einem kurzen Satz darauf.
    if ns.IsInstanceZone(zone) then
      canvas:ShowInstance(zone)
      mapInfo:SetText("")
      return
    end
    local shown = ns.Sample(pts, MAX_PINS)
    local ok = canvas:Show_(ns.MapForZone(zone), shown, false)
    -- ohne Kartenbild steht dort schon „keine Karte“; der Hinweis rückt dann in die Zeile darunter
    canvas:SetHint(ok and hint or nil)
    local text
    if not selected then
      text = ""
    elseif hint then
      text = ok and "" or hint
    elseif #pts == 0 then
      text = L["Spawn point unknown"]
    else
      text = #pts == 1 and L["1 spawn point on the map"] or (L["%d spawn points on the map"]):format(#pts)
      if ok and #shown < #pts then text = text .. " · " .. (L["%d of them drawn"]):format(#shown) end
    end
    mapInfo:SetText(text)
  end

  function v:Render()
    followZone()
    if not zone then return end
    checkNews()
    local p = ns.ZoneProgress(zone)
    drawList(p)
    -- anderes Tier oder Gebiet, etwa weil „Aktuelles Gebiet“ dem Spieler folgt; beim bloßen Neuzeichnen bleibt sie offen
    if page and (page.npc ~= selected or page.from ~= zone) then v.closePage() end
    drawMap(p)
    local discover = ns.Discovering()
    showCount(beasts, p.beastsKnown, p.beasts,
      discover and "You have found %d of %d beasts" or "For %d of %d beasts it is known what they teach")
    -- „…, darunter Z besondere“ (Maintainer, 22.12.2026, #300): die gefundenen; wie viele es gibt, sagt die Überschrift
    -- in der Liste. Nur im Entdeckermodus, der Satz des Komplettmodus würde damit umbrechen, und der Platz unter der
    -- Karte reicht nur für eine Zeile.
    if discover and p.special > 0 then
      beasts.value:SetText(p.specialKnown == 1
        and (L["You have found %d of %d beasts, one of them special"]):format(p.beastsKnown, p.beasts)
        or (L["You have found %d of %d beasts, %d of them special"]):format(p.beastsKnown, p.beasts, p.specialKnown))
    end
    showCount(teachers, p.teachersKnown, p.teachers,
      discover and "You have studied %d of %d teaching beasts" or "%d of %d teaching beasts are known")
    showCount(ranks, p.ranksFound, p.ranks,
      discover and "Doing so, you have discovered %d of %d ranks" or "%d of %d ranks are known")
    layoutCounters(p)
    -- Fundorte als Fußnote: so viele, wie die Karte über alle Tiere zeigt – im Entdeckermodus eigene Zellen und bei
    -- studierten Tieren alle Fundorte (#170), im Komplettmodus alle Fundorte der Zone
    local n = ns.Discovering() and p.shown or p.points
    foot:SetText((L["Spawn points: %s"]):format(n == 1 and L["1 spawn point"] or (L["%d spawn points"]):format(n)))
  end

  -- Moduswechsel und Zonenwechsel: neu zeichnen, wenn der Reiter gerade zu sehen ist (sonst beim Öffnen)
  local function refresh() if parent:IsVisible() then v:Render() end end
  ns.OnModeChanged(function()
    v.closePage()   -- die Seite zeigte sonst ein Tier, das der Entdeckermodus noch nicht kennt (wie in „Trophäen“)
    refresh()
  end)
  ns.OnKnownChanged(refresh)   -- Rang gelernt oder Haken von Hand geändert: das x an den Kacheln (#314)
  ns.On("ZONE_CHANGED_NEW_AREA", refresh)
  ns.On("PLAYER_ENTERING_WORLD", refresh)

  -- Ziele der Tour (UI/Tour.lua, #178): Liste, Spalte der Kästchen, Karte, Zähler; unsichtbar, ohne Maus
  local boxCol = CreateFrame("Frame", nil, parent)
  boxCol:SetPoint("TOPLEFT", list, "TOPLEFT", 0, 0)
  boxCol:SetSize(30, H - COUNT_H)
  local counters = CreateFrame("Frame", nil, right)
  counters:SetPoint("TOPLEFT", 0, yBeasts + 4)
  counters:SetPoint("BOTTOMRIGHT")
  v.tour = { list = list, box = boxCol, map = canvas, counters = counters }
  return v
end
