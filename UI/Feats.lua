-- Forever Hunter Pets · Reiter „Jagderfolge“ (#184): links Übersicht und fünf Gruppen mit Zähler und Jagdpunkten,
-- rechts die Jagderfolge der gewählten Gruppe. Die Übersicht beginnt mit dem Jägerrang als Einleitung, davor groß die
-- Jagdpunkte, aus denen er folgt (Maintainer, 26.12.2026; vorher stand er in der Titelzeile, #181), danach der Stand, „Zuletzt geschafft“ und „Bald
-- geschafft“. In „Gebiete“ hat jedes Gebiet eine Karte mit einer Zeile je Jagderfolg; ein Klick öffnet es im Reiter „Gebiet“.
-- Über der Liste die Mehrfachauswahl „Anzeigen“ (offen, geschafft), für alle Gruppen und die Übersicht; über der
-- rechten Spalte die Gebietsauswahl, nur in der Gruppe „Gebiete“, denn anderswo täte sie nichts (#321). Die Zähler
-- links und die Summe einer Gruppe bleiben ungefiltert, denn sie zeigen den Fortschritt.
-- Der Reiter ist nur im Entdeckermodus und mit der Einstellung „Jagderfolge“ zu sehen (UI/Main.lua). Liste, Zählen und
-- Merken stehen in Core/Feats.lua. Gezählt und gezeichnet wird nur, solange der Reiter offen ist.
-- Geschafft erkennt man am Haken und am Wort, nicht nur an der Farbe. Ein Datum steht nur bei dem, was seitdem wirklich
-- geschafft wurde; Nachgetragenes trägt bis zum ersten Ansehen „neu“.
local _, ns = ...
local L = ns.L
local W = ns.W

local LEFT_W, GAP, ROW_H = 400, 12, 40        -- wie in „Trophäen“
local FILTER_H = 32                           -- links die Auswahl, rechts der Name der Gruppe, wie in den anderen Reitern
local CARD_H, CARD_GAP, BAR_H = 48, 6, 6
local ZONE_HEAD, ZONE_ROW, ZONE_FOOT = 22, 34, 6   -- Karte eines Gebiets: Name, eine Zeile je Jagderfolg, Rand unten
local SHIELD, SHIELD_RANK = 32, 88            -- überall gleich groß (Maintainer, 26.12.2026), nur beim Jägerrang größer
local OVERVIEW, ZONES = "overview", "zones"
local CURRENT, ALL = "current", "all"         -- Werte der Gebietsauswahl, wie in „Trophäen“
local DD_GAP = 8                              -- wie in „Fähigkeiten“
local ICON_DONE = "Interface\\RAIDFRAME\\ReadyCheck-Ready"   -- Gebiet, in dem alles geschafft ist, wie in „Trophäen“
local RECENT, CARDS = 3, 6                    -- „Zuletzt“ höchstens drei, mit „Bald geschafft“ zusammen sechs
local SHIELD_ATLAS = "ui-achievement-shield-2" -- dasselbe Wappen wie im Banner
local GREEN = "|cff5fd35f"

-- Wappen mit den Jagdpunkten; offen: grau
local function shield(parent, size)
  size = size or SHIELD
  local s = CreateFrame("Frame", nil, parent)
  s:SetSize(size, size)
  local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(SHIELD_ATLAS)
  if info then
    s.icon = s:CreateTexture(nil, "ARTWORK")
    s.icon:SetAtlas(SHIELD_ATLAS)
    local w, h = tonumber(info.width) or 1, tonumber(info.height) or 1
    if w > 0 and h > 0 then s.icon:SetSize(size * w / math.max(w, h), size * h / math.max(w, h)) else s.icon:SetSize(size, size) end
    s.icon:SetPoint("CENTER")
  end
  s.points = s:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  -- Die dunkle Fläche liegt nicht in der Mitte des Wappens, sondern etwas rechts und tiefer (am Bildschirmfoto gemessen)
  s.points:SetPoint("CENTER", size / 32, -1.5 * size / 32)
  function s:Set(points, done)
    self.points:SetText(points)
    self.points:SetAlpha(done and 1 or 0.7)
    if self.icon then
      self.icon:SetDesaturated(not done)
      self.icon:SetAlpha(done and 1 or 0.5)
    end
  end
  return s
end

local function bar(parent)
  local b = CreateFrame("Frame", nil, parent)
  b:SetHeight(BAR_H)
  W.Fill(b, 1, 1, 1, 0.1)
  b.fill = b:CreateTexture(nil, "ARTWORK")
  b.fill:SetPoint("TOPLEFT")
  b.fill:SetPoint("BOTTOMLEFT")
  b.fill:SetColorTexture(0.62, 0.83, 0.37, 0.9)
  function b:Set(width, x, total)
    local share = total > 0 and math.min(1, x / total) or 0
    self:SetWidth(width)
    self.fill:SetWidth(math.max(0.001, width * share))
    self.fill:SetShown(share > 0)
  end
  return b
end

function ns.BuildFeats(parent)
  local v = { show = { open = true, done = true } }
  local RIGHT_W, H = ns.CONTENT_W - LEFT_W - GAP, ns.CONTENT_H
  local sel = OVERVIEW
  local viewed = {}   -- Nachgetragenes, das gerade zu sehen war: verliert „neu“ beim Wechsel oder Schließen

  -- ---- oben links: „Anzeigen“ (#321) ----
  -- Abgewähltes steht je Charakter in den gespeicherten Daten, wie in „Ausbildung“. Ob es die Sitzung überdauert, hat
  -- die Ansicht „Fähigkeiten“ beim Aufbau schon entschieden (Einstellung „Filter merken“).
  ns.char.filters.feats = ns.char.filters.feats or {}
  local saved = ns.char.filters.feats
  local FILTERS = {
    { key = "open", label = L["open"], tip = L["Hunting feats you still have ahead of you."] },
    { key = "done", label = L["achieved"], tip = L["Hunting feats you have achieved."] },
  }
  local filterDD = W.MultiDropdown(parent, nil, L["Show"], FILTERS, function(key, on) v:SetShow(key, on) end)
  filterDD:SetPoint("TOPLEFT")
  for _, o in ipairs(FILTERS) do
    if saved[o.key] == false then
      v.show[o.key] = false
      filterDD:SetChecked(o.key, false)
    end
  end

  -- ---- links: Übersicht und Gruppen ----
  local listFrame = CreateFrame("Frame", nil, parent)
  listFrame:SetPoint("TOPLEFT", 0, -FILTER_H)
  listFrame:SetSize(LEFT_W, H - FILTER_H)
  W.Fill(listFrame, 0, 0, 0, 0.25)
  local rows = {}
  local entries = { { key = OVERVIEW, name = "Overview", icon = ns.FEATS_ICON } }
  for _, g in ipairs(ns.FEAT_GROUPS) do entries[#entries + 1] = g end
  for i, g in ipairs(entries) do
    local b = CreateFrame("Button", nil, listFrame)
    b:SetSize(LEFT_W, ROW_H)
    b:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    b.sel = W.Selection(b)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.06)
    b.icon = W.AbilityIcon(b, 28)
    b.icon:SetPoint("CENTER", b, "LEFT", 24, 0)
    b.icon:SetTexture(g.icon)
    b.count = W.Text(b, "GameFontHighlightSmall")
    b.count:SetPoint("TOPRIGHT", -6, -5)
    b.name = W.Text(b, "GameFontHighlight")
    b.name:SetPoint("TOPLEFT", 48, -4)
    b.name:SetPoint("TOPRIGHT", b.count, "TOPLEFT", -6, 1)
    b.name:SetText(L[g.name])
    b.sub = W.Text(b, "GameFontHighlightSmall")
    b.sub:SetPoint("TOPLEFT", 48, -22)
    b.sub:SetPoint("TOPRIGHT", -6, -22)
    b.key = g.key
    b:SetScript("OnClick", function() v:Select(g.key) end)
    rows[i] = b
  end

  -- ---- rechts ----
  local wall = W.Scroll(parent, RIGHT_W, H)
  wall:SetPoint("TOPLEFT", LEFT_W + GAP, 0)
  local wc, WW = wall.content, wall.contentWidth
  -- Name der Gruppe: steht fest und rollt nicht mit, Schrift und Abstände wie in „Trophäen“ und „Gebiet“ (Maintainer,
  -- 26.12.2026). Die Übersicht hat keinen, sie beginnt mit dem Jägerrang; in „Gebiete“ steht dort die Auswahl
  local title = W.Text(parent, "GameFontNormal")
  title:SetPoint("LEFT", parent, "TOPLEFT", LEFT_W + GAP, -12)
  -- Das Gebiet, an der Stelle des Namens, der dann entfällt: Links ist die Gruppe ja markiert (Maintainer, 27.12.2026,
  -- #321). Vorgewählt ist „Alle Gebiete“, anders als in „Gebiet“ und „Trophäen“:
  -- Nur ein Teil der Gebiete hat Jagderfolge, „Aktuelles Gebiet“ wäre oft leer. Gemerkt wird nichts über die Sitzung
  -- hinaus. zone: uiMapID oder nil für alle; tallies: je Gebiet { geschafft, alle }
  local follow, zone, tallies = false, nil, {}
  local zoneDD = W.Dropdown(parent, (RIGHT_W - DD_GAP) / 2, { { value = ALL, label = L["All zones"] } }, function(value)
    follow = value == CURRENT
    if not follow then zone = value ~= ALL and value or nil end
    wall:ScrollTo(0)
    v:Render()
  end)
  zoneDD:SetPoint("TOPLEFT", LEFT_W + GAP, 0)
  zoneDD:SetValue(ALL)
  local sum = W.Text(wc, "GameFontHighlight")   -- wie „6 von 13 Trophäen aufgedeckt“
  sum:SetPoint("TOPLEFT", 0, 0)
  sum:SetWidth(WW)

  -- Klick auf ein Gebiet: im Reiter „Gebiet“ öffnen
  local function linkZone(b)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.06)
    b:SetScript("OnClick", function(self)
      if self.map and ns.ShowZone then GameTooltip:Hide(); ns.ShowZone(self.map) end
    end)
    b:SetScript("OnEnter", function(self)
      if not self.map then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(ns.ZoneName(self.map), 1, 1, 1)
      GameTooltip:AddLine(L["Click: show this zone"], 0.4, 0.8, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end

  local function box(b, x)
    local c = W.CheckBox(b)
    c:EnableMouse(false)
    if x then c:SetPoint("LEFT", x, 0) end
    return c
  end

  local cards = W.Pool(function()
    local b = CreateFrame("Button", nil, wc)
    b:SetSize(WW, CARD_H)
    W.Fill(b, 1, 1, 1, 0.04)
    linkZone(b)
    b.box = box(b, 10)
    b.shield = shield(b)
    b.shield:SetPoint("RIGHT", -10, 0)
    b.name = W.Text(b, "GameFontHighlight")
    b.name:SetPoint("TOPLEFT", 40, -5)
    b.name:SetPoint("TOPRIGHT", -52, -5)
    b.sub = W.Text(b, "GameFontHighlightSmall")
    b.sub:SetPoint("TOPLEFT", 40, -21)
    b.sub:SetPoint("TOPRIGHT", -52, -21)
    b.bar = bar(b)
    b.bar:SetPoint("TOPLEFT", 40, -37)
    return b
  end)
  local zoneCards = W.Pool(function()
    local b = CreateFrame("Button", nil, wc)
    b:SetWidth(WW)
    W.Fill(b, 1, 1, 1, 0.04)
    linkZone(b)
    b.name = W.Text(b, "GameFontNormal")
    b.name:SetPoint("TOPLEFT", 10, -6)
    b.goals = {}   -- die Zeilen, angelegt nach Bedarf (goalRow)
    return b
  end)
  local function goalRow(b, i)
    local r = b.goals[i]
    if r then return r end
    r = CreateFrame("Frame", nil, b)
    r:SetSize(WW, ZONE_ROW)
    r:SetPoint("TOPLEFT", 0, -ZONE_HEAD - (i - 1) * ZONE_ROW)
    r.box = box(r, 10)
    r.label = W.Text(r, "GameFontHighlight")
    r.label:SetPoint("LEFT", 40, 0)
    r.shield = shield(r)
    r.shield:SetPoint("RIGHT", -10, 0)
    r.value = W.Text(r, "GameFontHighlightSmall")
    r.value:SetJustifyH("RIGHT")
    r.value:SetWidth(112)
    r.value:SetPoint("RIGHT", -50, 0)
    r.done = W.Text(r, "GameFontHighlightSmall")
    r.done:SetPoint("LEFT", 136, 0)
    r.bar = bar(r)
    r.bar:SetPoint("LEFT", 136, 0)
    b.goals[i] = r
    return r
  end
  local heads = W.Pool(function() return W.Text(wc, "GameFontNormal") end)
  local notes = W.Pool(function()
    local t = W.Text(wc, "GameFontHighlightSmall", true)
    t:SetWidth(WW)
    return t
  end)

  -- Kopf der Übersicht: der Jägerrang als Einleitung, der Balken zeigt den Weg zum nächsten
  local RANK_X = 96   -- links davon das Wappen
  local rank = CreateFrame("Frame", nil, wc)
  rank:SetSize(WW, 72)
  rank:SetPoint("TOPLEFT")
  rank.shield = shield(rank, SHIELD_RANK)   -- so groß, dass auch drei Ziffern in die dunkle Fläche passen
  rank.shield:SetPoint("CENTER", rank, "TOPLEFT", RANK_X / 2 - 6, -37)
  rank.lead = W.Text(rank, "GameFontHighlightSmall")
  rank.lead:SetPoint("TOPLEFT", RANK_X, -4)
  rank.lead:SetText(L["Your hunter rank"])
  rank.title = W.Text(rank, "GameFontNormalLarge")
  rank.title:SetPoint("TOPLEFT", RANK_X, -19)
  rank.text = W.Text(rank, "GameFontHighlightSmall")
  rank.text:SetPoint("TOPLEFT", RANK_X, -42)
  rank.text:SetPoint("TOPRIGHT", 0, -42)
  rank.bar = bar(rank)
  rank.bar:SetPoint("TOPLEFT", RANK_X, -61)
  local line = wc:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(1, 1, 1, 0.13)
  line:SetHeight(1)
  line:SetPoint("TOPLEFT", 0, -79)
  line:SetPoint("TOPRIGHT", 0, -79)

  -- ---- Texte ----
  local function achieved(done, id)
    local text = L["Achieved"]
    if done.time > 0 and date then text = (L["Achieved on %s"]):format(date(L["%Y-%m-%d"], done.time)) end
    text = GREEN .. text .. "|r"
    if ns.char.featsNew and ns.char.featsNew[id] then
      viewed[id] = true
      text = text .. " |cffff9c3a" .. L["new"] .. "|r"
    end
    return text
  end
  local function forget()
    for id in pairs(viewed) do
      if ns.char.featsNew then ns.char.featsNew[id] = nil end
      viewed[id] = nil
    end
  end

  -- ---- Zeichnen ----
  local y
  local function place(frame, h, gap)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", 0, -y)
    y = y + h + (gap or 0)
  end
  local function head(text)
    local t = heads:Get()
    t:SetText(text)
    place(t, 16, 5)
  end
  local function card(e)
    local b = cards:Get()
    local f, done = e.f, e.done
    b.map = f.map
    b.hl:SetShown(f.map ~= nil)
    b.box.check:SetShown(done ~= nil)
    b.shield:Set(f.points, done ~= nil)
    b.name:SetText(f.title)
    -- ein geschaffter nennt die Zahl von damals, ein offener die heutige
    b.sub:SetText(ns.FeatGoal(f, done and done.at) .. " · "
      .. (done and achieved(done, f.id) or (L["%d of %d"]):format(e.value, f.at)))
    b.bar:SetShown(not done)
    if not done then b.bar:Set(WW - 40 - 52, e.value, f.at) end
    place(b, CARD_H, CARD_GAP)
  end
  local GOAL_TEXT = { zoneFound = { "%d found", "%d of %d found" }, zoneStudied = { "%d studied", "%d of %d studied" } }
  -- goals: die Jagderfolge dieses Gebiets, die zu sehen sein sollen, beliebig viele (#321)
  local function zoneCard(map, goals)
    local b = zoneCards:Get()
    b.map = map
    b.name:SetText(ns.ZoneName(map))
    for i, e in ipairs(goals) do
      local r, done, text = goalRow(b, i), e.done, GOAL_TEXT[e.f.what]
      r:Show()
      r.label:SetText(e.f.label)
      r.box.check:SetShown(done ~= nil)
      r.shield:Set(e.f.points, done ~= nil)
      r.done:SetText(done and achieved(done, e.f.id) or "")
      r.bar:SetShown(not done)
      if not done then r.bar:Set(WW - 136 - 170, e.value, e.f.at) end
      r.value:SetText(done and (L[text[1]]):format(done.at) or (L[text[2]]):format(e.value, e.f.at))
    end
    for i = #goals + 1, #b.goals do b.goals[i]:Hide() end
    local h = ZONE_HEAD + #goals * ZONE_ROW + ZONE_FOOT
    b:SetHeight(h)
    place(b, h, CARD_GAP)
  end

  local function note(text, h, gap)
    local t = notes:Get()
    t:SetText(text)
    place(t, h, gap)
  end
  -- lässt „Anzeigen“ diesen Jagderfolg zu?
  local function wanted(e) return v.show[e.done and "done" or "open"] end

  local function sums(list)
    local s = { n = 0, done = 0, points = 0, all = 0 }
    for _, e in ipairs(list) do
      s.n, s.all = s.n + 1, s.all + e.f.points
      if e.done then s.done, s.points = s.done + 1, s.points + e.f.points end
    end
    return s
  end

  -- Auswahl mit dem Stand je Gebiet neu füllen („Dun Morogh 2/2“, mit Haken, wenn alles geschafft ist) und dem Spieler folgen
  local function withTally(name, done, n)
    return (n > 0 and done >= n and ("|T%s:14:14|t "):format(ICON_DONE) or "") .. ("%s %d/%d"):format(name, done, n)
  end
  local function zoneLabel(map)
    local t = tallies[map]
    return t and withTally(ns.ZoneName(map), t[1], t[2]) or ns.ZoneName(map)
  end
  local function fillZones(list)
    local maps, s = {}, sums(list)
    tallies = {}
    for _, e in ipairs(list) do
      local map = e.f.map
      if map then
        if not tallies[map] then tallies[map] = { 0, 0 }; maps[#maps + 1] = map end
        local t = tallies[map]
        t[1], t[2] = t[1] + (e.done and 1 or 0), t[2] + 1
      end
    end
    local options = { { value = CURRENT, label = L["Current zone"] }, { value = ALL, label = withTally(L["All zones"], s.done, s.n) } }
    for _, map in ipairs(maps) do options[#options + 1] = { value = map, label = zoneLabel(map) } end   -- schon alphabetisch
    zoneDD:SetOptions(options)
    if not follow then return end
    local here = ns.HereZone() or zone   -- ohne Karte bleibt das letzte Gebiet
    if here ~= zone then wall:ScrollTo(0) end
    zone = here
    zoneDD.label:SetText(L["Current zone"] .. (zone and (": " .. zoneLabel(zone)) or ""))
  end

  local function drawOverview(all)
    local s = sums(all)
    local r, nextRank = ns.HunterRank(s.points)
    rank.shield:Set(s.points, true)
    rank.title:SetText(L[r.name])
    rank.text:SetText(nextRank and (L["Next rank: %s from %d hunting points."]):format(L[nextRank.name], nextRank.at)
      or L["Highest rank reached."])
    rank.bar:Set(WW - RANK_X, s.points, nextRank and nextRank.at or r.at)
    y = 89
    note((L["%d of %d hunting feats achieved"]):format(s.done, s.n), 14, 12)
    local recent, near = {}, {}
    for i, e in ipairs(all) do
      if not wanted(e) then   -- ohne „geschafft“ kein „Zuletzt geschafft“, ohne „offen“ kein „Bald geschafft“
      elseif e.done and e.done.time > 0 then
        recent[#recent + 1] = { e = e, i = i }
      elseif not e.done then
        near[#near + 1] = { e = e, i = i, share = e.value / e.f.at }
      end
    end
    table.sort(recent, function(a, b)
      if a.e.done.time ~= b.e.done.time then return a.e.done.time > b.e.done.time end
      return a.i < b.i
    end)
    table.sort(near, function(a, b)
      if a.share ~= b.share then return a.share > b.share end
      if a.e.f.at ~= b.e.f.at then return a.e.f.at < b.e.f.at end   -- am Anfang zuerst die leichten
      return a.i < b.i
    end)
    local n = math.min(#recent, RECENT)
    if n > 0 then
      head(L["Recently achieved"])
      for i = 1, n do card(recent[i].e) end
      y = y + 6
    end
    if #near > 0 then
      head(L["Almost there"])
      for i = 1, math.min(#near, CARDS - n) do card(near[i].e) end
    end
    if n == 0 and #near == 0 then note(L["Nothing matches this selection."], 14) end
  end

  local function drawGroup(list, group)
    local only = group.key == ZONES and zone or nil   -- das gewählte Gebiet
    title:SetText(L[group.name])
    local s = sums(list)
    sum:SetText((L["%d of %d hunting feats achieved, %d of %d hunting points"]):format(s.done, s.n, s.points, s.all))
    y = 26
    -- Jagderfolge eines Gebiets sammeln: eine Karte, dort, wo der erste steht
    local items, byMap = {}, {}
    for _, e in ipairs(list) do
      local map = e.f.map
      if not wanted(e) or (only and map and map ~= only) then
        -- ausgeblendet; was zu keinem Gebiet gehört, bleibt bei jeder Wahl stehen (Maintainer, 27.12.2026)
      elseif map and byMap[map] then
        table.insert(byMap[map], e)
      else
        items[#items + 1] = e
        if map then byMap[map] = { e } end
      end
    end
    for _, e in ipairs(items) do
      if e.f.map then zoneCard(e.f.map, byMap[e.f.map]) else card(e) end
    end
    if only and not tallies[only] then
      note(L["No hunting feats in this zone yet."], 14, 12)
    elseif #items == 0 then
      note(L["Nothing matches this selection."], 14, 12)
    end
    if group.key == ZONES and not only then note(L["More zones will follow once their beasts are known well enough."], 28) end
  end

  function v:Render()
    if not ns.FeatsOn() then return end
    local counts, feats = ns.FeatCounts(), ns.Feats()
    local all, byGroup = {}, {}
    for i, f in ipairs(feats) do
      local e = { f = f, done = ns.FeatDone(f.id), value = ns.FeatValue(f, counts, feats) }
      all[i] = e
      byGroup[f.group] = byGroup[f.group] or {}
      table.insert(byGroup[f.group], e)
    end
    for _, b in ipairs(rows) do
      local s = sums(b.key == OVERVIEW and all or byGroup[b.key] or {})
      b.count:SetText(("%d / %d"):format(s.done, s.n))
      b.sub:SetText((L["%d of %d hunting points"]):format(s.points, s.all))
      b.sel:SetShown(b.key == sel)
    end
    cards:Reset(); zoneCards:Reset(); heads:Reset(); notes:Reset()
    local overview = sel == OVERVIEW
    rank:SetShown(overview)
    line:SetShown(overview)
    title:SetShown(not overview and sel ~= ZONES)
    zoneDD:SetShown(sel == ZONES)
    if sel == ZONES then fillZones(byGroup[ZONES] or {}) end
    sum:SetShown(not overview)
    local top = overview and 0 or FILTER_H
    wall:ClearAllPoints()
    wall:SetPoint("TOPLEFT", LEFT_W + GAP, -top)
    wall:SetViewHeight(H - top)
    if overview then
      drawOverview(all)
    else
      for _, g in ipairs(ns.FEAT_GROUPS) do
        if g.key == sel then drawGroup(byGroup[sel] or {}, g) end
      end
    end
    wall:SetContentHeight(y)
  end

  function v:Select(key)
    forget()
    sel = key
    wall:ScrollTo(0)
    self:Render()
  end
  function v:SetShow(key, on)
    self.show[key] = on
    if on then saved[key] = nil else saved[key] = false end
    wall:ScrollTo(0)
    self:Render()
  end
  -- Beim Öffnen erst prüfen, damit nichts mit voller Zahl als offen dasteht (Core/Feats.lua)
  function v:Open()
    ns.CheckFeatsNow()
    self:Render()
  end

  parent:SetScript("OnHide", forget)
  local function refresh() if parent:IsVisible() then v:Render() end end
  ns.RefreshFeats = refresh
  ns.OnModeChanged(refresh)
  local function moved() if follow and sel == ZONES then refresh() end end   -- „Aktuelles Gebiet“ folgt dem Spieler
  ns.On("ZONE_CHANGED_NEW_AREA", moved)
  ns.On("PLAYER_ENTERING_WORLD", moved)
  v.filterDD, v.zoneDD = filterDD, zoneDD   -- für die Prüfung ohne Spiel
  return v
end
