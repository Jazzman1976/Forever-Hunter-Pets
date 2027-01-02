-- Forever Hunter Pets · Ansicht „Ausbildung“: der Lernstand als Liste, angelehnt an das Fenster
-- „Wildtierausbildung“. Farben wie dort: grün kann das Pet jetzt lernen, gelb fehlen ihm die
-- Ausbildungspunkte, rot braucht mehr Pet-Stufe, grau hat es schon erlernt oder erlaubt seine Familie
-- nicht. Jeder Zustand ist eine Gruppe mit Überschrift; die Mehrfachauswahl „Anzeigen“ blendet einzelne aus.
-- Rechts oben steht das Pet, darunter dasselbe wie im Banner beim Aufstieg (#349): was es jetzt lernen kann, was dem Jäger
-- dafür fehlt und was er beim Tierausbilder bekäme. Ist nichts lernbar, sagt ein Satz, warum (#347).
local _, ns = ...
local L = ns.L
local W = ns.W
local D = ns.Data

local LIST_W, ROW_H, GAP, COUNT_H = 400, 24, 12, 18
local FILTER_H = 32   -- links: Auswahl 24 hoch, darunter 8 Abstand
local GROUP_H, INDENT = 25, 20   -- Überschrift einer Gruppe in der Liste; so weit sind die Ränge darunter eingerückt
local PET_H, PET_GAP = 74, 14   -- rechts: Kopf mit dem Pet, mindestens so hoch; darunter eine Linie und der Abstand zum Detailfeld
local FACE = 56
local LABEL_H, PER_ROW = 20, 11   -- Kopf: Überschrift über den Symbolen, Symbole je Reihe
local MAX_LOYALTY = 6
local GREEN, GREY, WHITE, RED = { 0.25, 1, 0.25 }, { 0.5, 0.5, 0.5 }, { 1, 1, 1 }, { 1, 0.35, 0.3 }
local YELLOW, BLUE = { 1, 0.85, 0.1 }, { 0.4, 0.8, 1 }

-- Zustand einer Zeile, in der Reihenfolge der Liste
local ORDER = { ok = 1, tp = 2, later = 3, has = 4, no = 5 }
local COLOR = { ok = GREEN, tp = YELLOW, later = RED, has = GREY, no = GREY }
local GROUP = { ok = L["Learnable now"], tp = L["Not enough training points"], later = L["Pet level too low"],
  has = L["Your pet already has it"], no = L["For other families"] }

-- Kann das Pet noch Ausbildungspunkte oder Stufen dazubekommen? Ohne Auskunft ja
local function canGrow(level, loyal)
  local ok, max = pcall(function() return GetMaxPlayerLevel() end)
  max = ok and tonumber(ns.clean(max)) or 60
  return not (level and loyal) or level < max or loyal < MAX_LOYALTY
end

-- Stufe, freie Punkte und Kosten des Pets: Core/Upgrades.lua (#340)

-- Gefärbt wird immer für das aktive Pet: seine Familie, seine Stufe und was es schon kann.
function ns.BuildTraining(parent)
  local v = { show = { ok = true, tp = true, later = true, has = true, no = true } }
  local H = ns.CONTENT_H

  -- Was abgewählt ist, steht je Charakter in den gespeicherten Daten. Ob es die Sitzung überdauert,
  -- hat die Ansicht „Fähigkeiten“ beim Aufbau schon entschieden (Einstellung „Filter merken“).
  ns.char.filters.training = ns.char.filters.training or {}
  local saved = ns.char.filters.training
  local FILTERS = {
    { header = L["Status"] },
    { key = "ok", label = L["learnable"], tip = L["Your pet can learn it right now: its family allows it, its level is high enough and it has the training points."] },
    { key = "tp", label = L["not enough TP"], tip = L["Family and pet level fit, but your pet has too few free training points. With a lower rank already learned, only the difference counts."] },
    { key = "later", label = L["pet level too low"], tip = L["Your pet needs a higher level for this rank."] },
    { key = "has", label = L["your pet has it"], tip = L["Ranks your active pet already has."] },
    { header = L["Family"] },
    { key = "no", label = L["for other families"], tip = L["Ranks you have, but the family of your active pet cannot learn."] },
  }
  local filterDD = W.MultiDropdown(parent, nil, L["Show"], FILTERS, function(key, on)
    v.show[key] = on
    if on then saved[key] = nil else saved[key] = false end
    v:Render()
  end)
  filterDD:SetPoint("TOPLEFT")
  for _, o in ipairs(FILTERS) do
    if o.key and saved[o.key] == false then
      v.show[o.key] = false
      filterDD:SetChecked(o.key, false)
    end
  end

  -- ---- Kopf der rechten Spalte: das gerufene Pet, so hoch wie sein Inhalt; ohne Pet ein Platzhalter ----
  local DW = ns.CONTENT_W - LIST_W - GAP
  local pet = CreateFrame("Frame", nil, parent)
  pet:SetSize(DW, PET_H)
  pet:SetPoint("TOPRIGHT")
  pet.face = W.BeastIcon(pet, FACE)
  pet.face:SetPoint("TOPLEFT", 2, -4)
  pet.face:SetClass(nil)
  local textX = FACE + 16
  pet.name = W.Text(pet, "GameFontNormalLarge")
  pet.name:SetPoint("TOPLEFT", textX, -2)
  pet.name:SetWidth(DW - textX)
  pet.line = W.Text(pet, "GameFontHighlightSmall")
  pet.line:SetPoint("TOPLEFT", textX, -23)
  pet.line:SetWidth(DW - textX)
  pet.can = W.Text(pet, "GameFontHighlight", true)
  pet.can:SetWidth(DW - textX)
  -- die beiden Reihen, die Zeile zum Tierausbilder und der Hinweis, alle über die volle Breite
  local function wide(font, color)
    local fs = W.Text(pet, font, true)
    fs:SetWidth(DW)
    if color then fs:SetTextColor(color[1], color[2], color[3]) end
    return fs
  end
  pet.now = wide("GameFontHighlight", GREEN)
  pet.now:SetText(L["Can learn now"])
  pet.nowIcons = W.LearnIcons(pet, function(u) ns.SafeCall("training", v.ShowRank, v, u.r) end)
  pet.lack = wide("GameFontHighlight", BLUE)
  pet.lackIcons = W.LearnIcons(pet, function(u) ns.SafeCall("training", ns.OpenRank, u.a, u.r) end)
  pet.trainer = wide("GameFontHighlight")
  -- die ganze Zeile ist anklickbar, das Ziel steht in Gold
  pet.more = CreateFrame("Button", nil, pet)
  pet.more:SetSize(DW, 16)
  pet.more.text = W.Text(pet.more, "GameFontDisableSmall")
  pet.more.text:SetPoint("LEFT")
  local function moreText(color)
    pet.more.text:SetText((L["Whatever else you lack is listed under %s."]):format("|cff" .. color .. L["Abilities"] .. "|r"))
  end
  moreText("ffd100")
  pet.more:SetScript("OnEnter", function() moreText("ffffff") end)
  pet.more:SetScript("OnLeave", function() moreText("ffd100") end)
  pet.more:SetScript("OnClick", function() ns.SafeCall("training", ns.OpenView, "abilities") end)
  local rule = pet:CreateTexture(nil, "ARTWORK")
  rule:SetColorTexture(1, 1, 1, 0.18)
  rule:SetHeight(1)
  rule:SetPoint("BOTTOMLEFT")
  rule:SetPoint("BOTTOMRIGHT")
  v.pet = pet

  -- Ein Satz, ob das Pet etwas lernen kann, und warum nicht. n: Ränge je Zustand, count: lernbare Fähigkeiten
  local function petSentence(n, count, loyal)
    if not ns.HasBeastTraining() then return L["You can only teach it once you have learned Beast Training."], GREY end
    if count > 0 then
      return count == 1 and L["Can learn 1 ability now"] or (L["Can learn %d abilities now"]):format(count), GREEN
    end
    if n.tp + n.later > 0 then
      return canGrow(v.level, loyal) and L["Needs more loyalty or levels to learn something."]
        or L["Has too few training points to learn anything."], YELLOW
    end
    if n.has > 0 then return L["Already knows everything you can teach it."], GREY end
    return L["You don't know anything yet that your pet can learn."], GREY
  end

  local detail   -- Detailfeld, weiter unten angelegt; es beginnt unter dem Kopf

  -- Ab y ausgelegt: Überschrift und Symbole; liefert die nächste freie Höhe
  local function iconRow(label, icons, entries, y)
    label:SetShown(#entries > 0)
    if #entries == 0 then
      icons:Reset()
      return y
    end
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT", 0, -y)
    y = y + math.max(LABEL_H, label:GetStringHeight() + 6)
    return y + icons:Fill(entries, 1, y, PER_ROW) + 4
  end

  local function renderPet(n, count, free)
    W.PetFace(pet.face)
    -- dieselbe Liste wie im Banner (Core/Upgrades.lua)
    local now, lack, names, trainer = {}, {}, {}, {}
    local teach = v.fam and ns.HasBeastTraining()
    local read = teach and ns.TrainingRead(v.fam)
    if teach then
      local list
      list, trainer = ns.LearnList()
      for _, u in ipairs(list) do
        if u.state == "new" or u.state == "ok" then
          now[#now + 1] = u
        else
          lack[#lack + 1], names[#names + 1] = u, u.name
        end
      end
    end
    local text, color = L["Call your pet to see what it can learn."], GREY
    local line = ""
    if v.fam then
      local family, name = ns.FamilyName(v.fam), ns.PetName()
      pet.name:SetText(name and ("%s (%s)"):format(name, family) or family)
      local loyalText, loyal = ns.PetLoyalty()
      local parts = {}
      if v.level then parts[#parts + 1] = (L["Level %d"]):format(v.level) end
      parts[#parts + 1] = loyalText
      if free then parts[#parts + 1] = (L["Training points (TP): %d"]):format(ns.ShownPoints(free)) end
      line = table.concat(parts, " · ")
      if teach and not read then
        text, color = L["Open Beast Training once, then you see here what you still lack."], YELLOW
      elseif #now > 0 then
        text = ""   -- das sagen die Symbole
      else
        text, color = petSentence(n, count, loyal)
      end
    else
      pet.name:SetText(L["No pet called"])
    end
    pet.line:SetText(line)
    pet.can:SetText(text)
    pet.can:SetTextColor(color[1], color[2], color[3])
    -- Name, Zeile und Satz stehen neben dem Bild; fehlt der Satz, rücken die beiden zur Mitte, fehlt die Zeile, rückt er auf
    local top = text == "" and 10 or 2
    pet.name:SetPoint("TOPLEFT", textX, -top)
    pet.line:SetPoint("TOPLEFT", textX, -top - 21)
    pet.can:ClearAllPoints()
    local canY = line ~= "" and 41 or 25
    pet.can:SetPoint("TOPLEFT", textX, -canY)

    local y = math.max(PET_H - 6, canY + pet.can:GetStringHeight() + 8)
    local bare = y
    y = iconRow(pet.now, pet.nowIcons, now, y)
    pet.lack:SetText(L["You still lack:"] .. " " .. table.concat(names, ", "))
    y = iconRow(pet.lack, pet.lackIcons, lack, y)
    pet.trainer:SetShown(#trainer > 0)
    if #trainer > 0 then
      pet.trainer:SetText(ns.TrainerLine(trainer))
      pet.trainer:ClearAllPoints()
      pet.trainer:SetPoint("TOPLEFT", 0, -y)
      y = y + math.max(14, pet.trainer:GetStringHeight()) + 6
    end
    pet.more:SetShown(read and true or false)
    if read then
      pet.more:ClearAllPoints()
      pet.more:SetPoint("TOPLEFT", 0, -y)
      y = y + 16
    end
    local height = math.max(PET_H, y == bare and y or y + 8)
    pet:SetHeight(height)
    detail:SetPoint("TOPRIGHT", 0, -height - PET_GAP)
    detail:SetHeight(H - height - PET_GAP)
  end

  local list = W.Scroll(parent, LIST_W, H - COUNT_H - FILTER_H)
  list:SetPoint("TOPLEFT", 0, -FILTER_H)
  W.Fill(list, 0, 0, 0, 0.25)
  local foot = W.Text(parent, "GameFontDisableSmall")
  foot:SetPoint("BOTTOMLEFT", 2, 0)
  local empty = W.Text(parent, "GameFontDisable", true)
  empty:SetPoint("TOP", list, "TOP", 0, -40)
  empty:SetWidth(LIST_W - 40)
  empty:SetJustifyH("CENTER")
  empty:SetText(L["Nothing learned yet. Open the Beast Training window or tick ranks in “Abilities” – they are listed here then."])

  -- Warum eine Zeile so gefärbt ist – für Tooltip und Detailfeld
  local function reason(e)
    if e.state == "ok" then return L["Your pet can learn this now"] end
    if e.state == "tp" then return (L["Not enough training points: costs %d, your pet has %d"]):format(e.cost, ns.ShownPoints(e.free)) end
    if e.state == "later" then return (L["Needs pet level %d (your pet: %d)"]):format(e.r.level, v.level) end
    if e.state == "has" then return L["Your pet has it"] end
    if e.state == "no" then return (L["%s cannot learn this."]):format(ns.FamilyName(v.fam)) end
    return nil
  end

  -- ---- Detailfeld zur gewählten Zeile ----
  detail = CreateFrame("Frame", nil, parent)
  detail:SetSize(DW, H - PET_H - PET_GAP)
  detail:SetPoint("TOPRIGHT", 0, -PET_H - PET_GAP)
  local iconBtn = CreateFrame("Button", nil, detail)
  iconBtn:SetSize(44, 44)
  iconBtn:SetPoint("TOPLEFT")
  local icon = W.AbilityIcon(iconBtn, 41)   -- mit Rand 44
  icon:SetPoint("CENTER")
  iconBtn:SetScript("OnEnter", function(self)
    if not v.selected then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if pcall(GameTooltip.SetHyperlink, GameTooltip, "spell:" .. v.selected.r.id) then GameTooltip:Show() end
  end)
  iconBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local title = W.Text(detail, "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", iconBtn, "TOPRIGHT", 10, -3)
  local status = W.Text(detail, "GameFontHighlight")
  status:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
  local needs = W.Text(detail, "GameFontHighlight", true)
  local cost = W.Text(detail, "GameFontHighlight", true)
  local desc = W.Text(detail, "GameFontHighlight", true)
  local who = W.Text(detail, "GameFontHighlightSmall", true)

  local function place(fs, y, text, color)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -y)
    fs:SetWidth(DW)
    fs:SetText(text)
    fs:SetTextColor(color[1], color[2], color[3])
    return y + fs:GetStringHeight() + 8
  end

  function v:RenderDetail()
    local e = self.selected
    detail:SetShown(e ~= nil)
    if not e then return end
    local a, r = e.a, e.r
    icon:SetTexture(ns.AbilityIcon(a))
    local rank = ns.RankLabel(a, r)
    title:SetText(e.name .. (rank ~= "" and (" · " .. rank) or ""))
    local c = COLOR[e.state] or WHITE
    status:SetText(reason(e) or "")
    status:SetTextColor(c[1], c[2], c[3])
    local y = 56
    -- ein Rang aus fremden Zähmungen hat noch keine Pet-Stufe, bis jemand die Wildtierausbildung öffnet (#103)
    local needText = r.level and (L["Requires: pet level %d"]):format(r.level) or L["Requires: pet level unknown"]
    y = place(needs, y, needText, e.state == "later" and RED or WHITE)
    -- für das Pet der Preis seiner Familie; ohne Pet und bei anderen Familien auch die Ausnahmen (#333)
    local price = ns.RankPrice(r, e.fam)
    local both, several = ns.PriceText(r, e.fam)
    local costText = not price and L["Cost: unknown"] or several and (L["Cost: %s"]):format(both)
      or (price == 1 and L["Cost: 1 training point"] or L["Cost: %d training points"]):format(price)
    -- mit einem niedrigeren Rang zahlt das Pet nur die Differenz
    if e.cost and e.cost ~= price and e.state ~= "has" then
      costText = costText .. " · " .. (L["%d for your pet, it already has a lower rank"]):format(e.cost)
    end
    if e.state == "tp" then costText = costText .. " · " .. (L["free: %d"]):format(ns.ShownPoints(e.free)) end
    y = place(cost, y, costText, e.state == "tp" and YELLOW or WHITE)
    y = place(desc, y + 4, ns.Description(r), { 1, 0.82, 0 })
    y = place(who, y + 4, (L["Learnable by: %s"]):format(ns.FamilyNames(a, r)), e.state == "no" and RED or WHITE)
    self.buttonY = y + 10
  end

  -- ---- Knopf „Wildtierausbildung öffnen“ ----
  -- Lehren kann nur das Spielfenster; dieser Knopf öffnet es. Einen Zauber darf ein Addon nur über
  -- einen „sicheren“ Knopf wirken. Hinge der in unserem Fenster, gälte das ganze Fenster im Kampf als
  -- geschützt und ließe sich dann nicht mehr öffnen oder schließen. Deshalb ist er ein eigenes
  -- Element am Bildschirm, das nur an die Stelle im Detailfeld gelegt wird. Im Kampf blendet ihn
  -- der Client selbst aus; angefasst wird er von hier aus nur außerhalb des Kampfs.
  local BEAST_TRAINING = 5149
  local holder, openBtn
  local function syncButton()
    if ns.InCombat() then return end
    local show = parent:IsVisible() and v.selected ~= nil and v.buttonY ~= nil and ns.PetFamily() ~= nil
    if not holder then
      if not show then return end
      holder = CreateFrame("Frame", nil, UIParent)
      holder:SetAllPoints(UIParent)
      holder:SetFrameStrata("DIALOG")
      if RegisterStateDriver then RegisterStateDriver(holder, "visibility", "[combat] hide; show") end
      openBtn = CreateFrame("Button", nil, holder, "SecureActionButtonTemplate,UIPanelButtonTemplate")
      openBtn:SetSize(240, 22)
      openBtn:SetText(L["Open Beast Training"])
      -- je nach Einstellung des Clients löst ein sicherer Knopf beim Drücken oder beim Loslassen aus
      openBtn:RegisterForClicks("AnyDown", "AnyUp")
      openBtn:SetAttribute("type", "spell")
      -- der Name, wie ihn der Client nennt (so in der Probe bestätigt); ohne ihn die ID
      local ok, info = pcall(C_Spell.GetSpellInfo, BEAST_TRAINING)
      info = ok and ns.clean(info)
      local spell = type(info) == "table" and ns.clean(info.name)
      openBtn:SetAttribute("spell", (type(spell) == "string" and spell ~= "") and spell or BEAST_TRAINING)
      openBtn:SetScript("PreClick", function() ns.NoteTrainerSelection(v.selected) end)
      openBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Open Beast Training"], 1, 1, 1)
        GameTooltip:AddLine(L["Opens the game's Beast Training window. Teaching is only possible there; pick the same rank in it."], 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
      end)
      openBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    local left, top = detail:GetLeft(), detail:GetTop()
    if show and left and top then
      openBtn:ClearAllPoints()
      openBtn:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top - v.buttonY)
      openBtn:Show()
    else
      openBtn:Hide()
      -- direkt nach dem Öffnen kennt der Client die Lage des Detailfelds noch nicht: gleich noch einmal
      if show and (v.retries or 0) < 5 then
        v.retries = (v.retries or 0) + 1
        ns.After(0.05, syncButton)
        return
      end
    end
    v.retries = 0
  end
  parent:SetScript("OnShow", function()
    syncButton()
    ns.NoteLearnSeen()   -- Reiter offen: das Zeichen am Pet-Rahmen geht aus
  end)
  parent:SetScript("OnHide", syncButton)
  ns.OnFrameMoved = syncButton
  ns.OnFrameMoveStart = function()
    -- beim Verschieben des Fensters wandert der Knopf nicht mit; solange ausblenden
    if openBtn and not ns.InCombat() then openBtn:Hide() end
  end
  ns.On("PLAYER_REGEN_ENABLED", syncButton)   -- nach dem Kampf wieder an den aktuellen Stand anpassen

  local function choose(e)
    v.selected = e
    for i = 1, v.rows.used do
      local row = v.rows.items[i]
      row.sel:SetShown(row.entry == e)
    end
    v:RenderDetail()
    syncButton()
  end

  v.groups = W.Pool(function()
    local g = CreateFrame("Frame", nil, list.content)
    g:SetHeight(GROUP_H)
    W.Fill(g, 1, 1, 1, 0.07)
    -- weiß statt gold wie sonst: Gelb heißt in dieser Liste „zu wenig Ausbildungspunkte“ (#349)
    g.name = W.Text(g, "GameFontHighlight")
    g.name:SetPoint("LEFT", 8, 0)
    g.count = W.Text(g, "GameFontHighlightSmall")
    g.count:SetPoint("RIGHT", -8, 0)
    return g
  end)

  v.rows = W.Pool(function()
    local b = CreateFrame("Button", nil, list.content)
    b:SetHeight(ROW_H)
    b.sel = W.Selection(b)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.06)
    b.name = W.Text(b, "GameFontHighlight")
    b.later = W.Text(b, "GameFontDisableSmall")
    b.later:SetPoint("LEFT", b.name, "RIGHT", 10, 0)
    b.tp = W.Text(b, "GameFontHighlightSmall")
    b.tp:SetPoint("RIGHT", -8, 0)
    b:SetScript("OnClick", function(self) choose(self.entry) end)
    b:SetScript("OnEnter", function(self)
      local e = self.entry
      local text = reason(e)
      if not text then return end
      local c = COLOR[e.state]
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(self.name:GetText(), 1, 1, 1)
      GameTooltip:AddLine(text, c[1], c[2], c[3], true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end)

  -- Diesen Rang in der Liste wählen und hinscrollen (Klick auf ein Symbol unter „Kann jetzt lernen“, #349). Ist die Gruppe
  -- „lernbar“ abgewählt, kommt sie dafür zurück
  function v:ShowRank(r)
    if not self.show.ok then
      self.show.ok, saved.ok = true, nil
      filterDD:SetChecked("ok", true)
      self:Render()
    end
    for i = 1, self.rows.used do
      local row = self.rows.items[i]
      if row.entry.r == r then
        choose(row.entry)
        list:ScrollTo(row.top - GROUP_H)
        return
      end
    end
  end

  function v:Render()
    -- Familie des aktiven Pets; ohne Pet bleibt die Liste ungefärbt
    local fam = ns.PetFamily()
    local petRanks = fam and ns.PetRanks() or nil
    self.fam, self.level = fam, fam and ns.PetLevel() or nil
    local free = fam and ns.FreePoints() or nil

    local entries, total = {}, 0
    local n = { ok = 0, tp = 0, later = 0, has = 0, no = 0 }
    local can, count = {}, 0   -- Fähigkeiten, von denen das Pet jetzt einen Rang lernen kann
    for _, a in ipairs(D.abilities) do
      if ns.Learnable(a) then
        local name = ns.AbilityName(a)
        local allowed = fam and ns.FamilyMay(a, fam)
        for _, r in ipairs(a.ranks) do
          if ns.IsKnown(r) and ns.RankShown(r) then   -- unsichere fremde Ränge nur mit dem Schalter (#136)
            local state = nil
            if fam then
              if not allowed then
                state = "no"
              elseif petRanks and (petRanks[a] or 0) >= r.rank then
                state = "has"
              elseif self.level and r.level and r.level > self.level then
                state = "later"
              else
                state = "ok"
              end
            end
            local need = fam and allowed and ns.NetCost(a, r, petRanks and petRanks[a], fam) or nil
            -- ohne Kostenangabe oder ohne Auskunft über die Punkte bleibt es bei grün
            if state == "ok" and need and free and need > free then state = "tp" end
            total = total + 1
            if state then n[state] = n[state] + 1 end
            if state == "ok" and not can[a] then can[a] = true; count = count + 1 end
            -- ohne Pet gibt es keinen Zustand, dann wirkt die Auswahl nicht
            if not state or self.show[state] then
              entries[#entries + 1] = { a = a, r = r, name = name, state = state, cost = need, free = free,
                fam = allowed and fam or nil,   -- nur gesetzt, wenn dieses Pet den Rang lernen kann
                key = W.SortKey(name) }
            end
          end
        end
      end
    end
    -- wie im Spiel: erst was das Pet lernen kann, dann der Rest; darin nach Name und Rang
    table.sort(entries, function(x, y)
      local ox, oy = ORDER[x.state] or 0, ORDER[y.state] or 0
      if ox ~= oy then return ox < oy end
      if x.key ~= y.key then return x.key < y.key end
      return x.r.rank < y.r.rank
    end)

    local old, keep = self.selected, nil
    self.rows:Reset()
    self.groups:Reset()
    local y, group = 0, nil
    for _, e in ipairs(entries) do
      if old and e.r == old.r then keep = e end
      if e.state and e.state ~= group then   -- ohne Pet gibt es keine Gruppen
        group = e.state
        local g = self.groups:Get()
        g:ClearAllPoints()
        g:SetPoint("TOPLEFT", 0, -y)
        g:SetPoint("TOPRIGHT", 0, -y)
        g.name:SetText(GROUP[group])
        g.count:SetText(n[group] == 1 and L["1 rank"] or (L["%d ranks"]):format(n[group]))
        y = y + GROUP_H
      end
      local row = self.rows:Get()
      row.entry, row.top = e, y
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", 0, -y)
      row:SetPoint("TOPRIGHT", 0, -y)
      y = y + ROW_H
      local c = COLOR[e.state] or WHITE
      local rank = ns.RankLabel(e.a, e.r)
      row.name:SetText(e.name .. (rank ~= "" and (" (" .. rank .. ")") or ""))
      row.name:SetTextColor(c[1], c[2], c[3])
      row.name:SetPoint("LEFT", e.state and INDENT or 8, 0)   -- ohne Pet keine Gruppen, nichts einzurücken
      row.later:SetText(e.state == "later" and (L["from pet level %d"]):format(e.r.level) or "")
      row.tp:SetText((ns.PriceText(e.r, e.fam)) or "")
      row.tp:SetTextColor(c[1], c[2], c[3])
    end
    list:SetContentHeight(y)
    empty:SetShown(#entries == 0)
    empty:SetText(total == 0
      and L["Nothing learned yet. Open the Beast Training window or tick ranks in “Abilities” – they are listed here then."]
      or L["Nothing to show with this selection."])

    renderPet(n, count, free)
    foot:SetText((total == 1 and L["1 rank you have"] or L["%d ranks you have"]):format(total))

    choose(keep or entries[1])
    if parent:IsVisible() then ns.NoteLearnSeen() end
  end

  -- neu zeichnen, wenn sich Lernstand oder Pet ändern – aber nur, solange die Ansicht zu sehen ist
  local function refresh()
    if parent:IsVisible() then v:Render() end
  end
  ns.OnKnownChanged(refresh)
  ns.OnShowConfChanged(refresh)   -- neue Familie einer Fähigkeit (#328), „Unsichere Angaben zeigen“
  ns.On("UNIT_PET", function(unit) if ns.clean(unit) == "player" then refresh() end end)
  ns.On("UNIT_PET_TRAINING_POINTS", refresh)
  for _, event in ipairs({ "UNIT_LEVEL", "UNIT_NAME_UPDATE", "UNIT_PORTRAIT_UPDATE" }) do   -- der Kopf (#347)
    ns.On(event, function(unit) if ns.clean(unit) == "pet" then refresh() end end)
  end
  -- der Kopf zeigt die Liste aus Core/Upgrades.lua, die kurz nach den Ereignissen neu gerechnet wird; kommt bei offenem
  -- Reiter etwas Neues dazu, hat man es hier schon gesehen (Render merkt es)
  ns.OnUpgradesChanged(refresh)
  ns.On("SPELLS_CHANGED", refresh)   -- das Pet hat etwas gelernt: der Rang wird grau
  ns.On("SPELL_TEXT_UPDATE", function(spellID)
    if v.selected and v.selected.r.id == ns.clean(spellID) and parent:IsVisible() then
      v:RenderDetail()
      syncButton()   -- die Beschreibung kam nach, darunter rutscht alles: sonst verdeckt der Knopf „Lernbar für“ (#349)
    end
  end)

  return v
end
