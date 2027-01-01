-- Forever Hunter Pets · Tooltip eines Tiers: sein Status in dieser Zone (Fährte, gefunden, bekannt), dann
-- Angriffstempo und die Ränge, die es beibringt, jeweils mit Lernstand des Jägers („gelernt“/„neu“). Über die Lehre wird nichts vermutet: Weiß
-- sie noch niemand, sagt das im Komplettmodus eine eigene Zeile (#23); fehlen noch Belege, eine andere (#40).
-- Gelernt / neu unterscheiden Farbe und Wort – nie die Farbe allein. Was nicht belegt ist, erscheint nur
-- nach den Einstellungen und trägt ein „?“ bzw. „!“; erklärt wird das dort, nicht hier.
-- Dazu warnt der Tooltip eines Pet-Zaubers, wenn das Pet den Rang kann und der Jäger noch nicht (#278, spellLines),
-- und er sagt wie der Tooltip des eigenen Pets, wenn es einen höheren Rang haben könnte (#340, Core/Upgrades.lua).
local _, ns = ...
local L = ns.L
local D = ns.Data

-- Fähigkeits-Icon wie in der Wildtierausbildung
local function iconTag(a)
  return "|T" .. ns.AbilityIcon(a) .. ":16:16|t"
end

-- Status des Tiers in dieser Zone (E7), mit denselben Wörtern wie im Reiter „Gebiet“. Der Tooltip kann vor
-- der Sichtung kommen; deshalb nimmt er Fährte und Fundort notfalls selbst auf, damit „Fährte aufgenommen“ nie
-- bei einem Tier steht, das im selben Moment gefunden wird. Kein Fundort in Kampf, Instanz und während
-- „Augen des Wildtiers“ oder „Adlerauge“ – wie bei der Sichtung (Core/Sightings.lua).
local function quiet() return ns.Quiet() or ns.Possessing() end

-- Nur ein wildes Tier unter der Maus, wie bei der Sichtung (ns.WildBeast): mit Familie, Wildtier, keinem Spieler
-- gehörend. Sonst bekämen Wachen, Händler und Dämonen (#80) Fährten und Fundorte.
local function wildBeastUnderMouse(guid)
  local okG, g = pcall(UnitGUID, "mouseover")
  if not (okG and guid and ns.clean(g) == ns.clean(guid)) then return false end
  local fam = ns.WildBeast("mouseover")
  return fam ~= nil, fam
end

-- Begleiter eines NPCs oder auf dieser Karte gesperrt (#90)? Dann gar keine Zeilen. Den Besitzer zeigt nur der
-- Tooltip der Einheit; ist es nicht die unter der Maus, zählt allein die Sperre.
local function excluded(id, guid)
  local okG, g = pcall(UnitGUID, "mouseover")
  if okG and guid and ns.clean(g) == ns.clean(guid) then return ns.Excluded("mouseover", id, ns.clean(guid)) end
  return ns.Blocked(id, (ns.CellHere()))
end

local function statusLine(id, guid)
  local wild, fam = wildBeastUnderMouse(guid)
  if not wild then return nil end
  local map, cell = ns.CellHere()
  if not map then return nil end
  ns.NoteTrack(id, map)
  local okN, name = pcall(UnitName, "mouseover")
  if okN then ns.NoteTrackName(id, fam, ns.clean(name)) end
  if not quiet() and ns.UnitClose("mouseover") then
    ns.AddCells(id, map, cell)
  end
  -- nil bei „Noch nie gesehen“: keine Zeile; dazu der Status selbst (#173)
  return ns.StatusText(id, map), ns.Discovering() and ns.BeastStatus(id, map) or nil
end

local function addLines(tooltip, guid)
  if not (ns.db and ns.db.ui.tooltip) then return end
  if not ns.ModeChosen() then return end   -- vor der Wahl des Modus nichts verraten
  local id = ns.NpcFromGuid(guid)
  if id and excluded(id, guid) then return end
  local status, st
  if id then status, st = statusLine(id, guid) end
  local list
  if ns.Discovering() then
    -- Entdeckermodus: erst, wenn das Tier studiert ist, dann aus den kompletten Daten wie im Komplettmodus (#169)
    list = id and ns.Studied(id) and ns.BeastTeaches(id)
  else
    list = id and ns.BeastInfo(id) and ns.BeastTeaches(id)
  end
  list = list or {}
  -- Schon gelernte Ränge weglassen, wenn die Einstellung „Bekannte Fähigkeiten anzeigen“ aus ist
  if ns.db.ui.tooltipShowKnown == false and ns.char then
    local rest = {}
    for _, e in ipairs(list) do
      if not (ns.Learnable(e.a) and ns.IsKnown(e.r)) then rest[#rest + 1] = e end
    end
    list = rest
  end
  -- Weiß man, dass das Tier nichts lehrt, sagt der Tooltip das (Wunsch des Nutzers: sonst fehlt jeder Hinweis)
  local info, unsure
  if id then info, unsure = ns.TeachInfo(id, ns.Discovering()) end
  -- wie die gelernten Ränge: mit „Bekannte Fähigkeiten anzeigen“ aus nicht zeigen (Wunsch des Nutzers)
  local nothing = info ~= nil and #info == 0 and ns.db.ui.tooltipShowKnown ~= false
  -- Entdeckermodus, „Tier gefunden“ und noch nicht studiert (#173): Hier gelten die beiden goldenen Zeilen unten wie im
  -- Komplettmodus (Maintainer, 13.11.2026: derselbe Zustand sieht in beiden Modi gleich aus, und vor dem Tier ist die
  -- Aufforderung zum Zähmen am wertvollsten). Belege unter der Schwelle aus den kompletten Daten.
  local found = id and ns.Discovering() and st == "found" and not ns.Studied(id)
  if found then unsure = select(2, ns.TeachInfo(id, false)) end
  -- Studiert, aber niemand weiß, was es lehrt (#183): Seit Wildtierkunde geht das ohne Zähmung. Dann gelten dieselben
  -- goldenen Zeilen wie bei „Tier gefunden“; nach einer eigenen Zähmung ist die Lehre nie unbekannt.
  local blank = id and ns.Discovering() and ns.Studied(id) and info == nil
  local hints = id and (not ns.Discovering() or found or blank)
  -- Weiß noch niemand, was ein wildes Tier lehrt, sagt der Tooltip das, statt zu schweigen (#23, sonst wirkt es, als
  -- könne das Tier nichts). Geprüft wird roh, nicht nach den Einstellungen: ausgeblendete unsichere Angaben sind
  -- keine fehlenden Daten.
  local missing = hints and #ns.ObservationsOf(id) == 0
    and #(ns.AllBeastTeaches(id) or {}) == 0 and wildBeastUnderMouse(guid)
  -- Gibt es Angaben unter der Schwelle, bittet eine Zeile um mehr Belege (#40). Auch roh geprüft: Die Aussage
  -- stimmt auch bei ausgeblendeten Angaben, und ohne sie bliebe ein Tier mit nur unsicheren Lehren stumm. Nach einer
  -- eigenen Zähmung ist alles belegt, die Zeile fällt von selbst weg.
  local proof = hints and unsure and not missing and wildBeastUnderMouse(guid)
  -- „Tier gefunden“: dazu grau, ob es etwas lehrt (#173). „lehrt nichts“ folgt wie oben der Einstellung „Auch Ränge
  -- zeigen, die du hast“, „lehrt etwas“ steht immer. Weiß niemand etwas, sagt es eine der goldenen Zeilen; nur wenn
  -- keine passt (etwa nur fremde Zähmungen mit unbekanntem Zauber, #114), steht „Keine Daten“. Im Komplettmodus
  -- ebenso, an derselben Stelle (#269): Sonst schwieg der Tooltip ganz, während der Reiter „Gebiet“ „Keine Daten“ sagt.
  local summary
  if found then
    local kind
    summary, kind = ns.TeachSummary(id)
    if kind == "nothing" and ns.db.ui.tooltipShowKnown == false then summary = nil end
    if kind == "none" and (missing or proof) then summary = nil end
  elseif id and (not ns.Discovering() or blank) and info == nil and not missing and not proof and wildBeastUnderMouse(guid) then
    summary = ns.NoData()
  end
  if #list == 0 and not status and not nothing and not missing and not proof and not summary then return end

  -- Leerzeilen davor und danach trennen die Zeilen von denen anderer Addons (Einstellungen)
  if ns.db.ui.tooltipGapBefore then tooltip:AddLine(" ") end
  tooltip:AddLine("Forever Hunter Pets", 0.62, 0.83, 0.37)
  -- alle Zeilen bündig mit der Kopfzeile (Wunsch des Nutzers)
  if status then tooltip:AddLine(status, 1, 0.82, 0) end
  if summary then tooltip:AddLine(summary, 0.6, 0.6, 0.6) end
  if nothing then tooltip:AddLine(L["teaches nothing"] .. ns.ConfMark(info.conf), 0.6, 0.6, 0.6) end   -- grau wie „gelernt“; „?“ unsicher (#136)
  if missing then   -- gold wie der Status
    tooltip:AddLine(L["No hunter knows yet what this beast teaches. Tame it and help!"], 1, 0.82, 0, true)
  end
  if proof then   -- gold wie #23, einmal je Tier
    tooltip:AddLine(L["Hunters need more proof of what this beast teaches. Tame it!"], 1, 0.82, 0, true)
  end
  for _, e in ipairs(list) do
    local text = iconTag(e.a) .. " " .. ns.AbilityName(e.a)
    if not ns.Learnable(e.a) then
      -- angeborenes Angriffstempo, steht vorn: „Schnellerer Angriff III (1,5 s)“, ohne Lernstand
      tooltip:AddLine(text .. " (" .. ns.Decimal(e.a.speed) .. " s)" .. ns.ConfMark(e.conf), 1, 1, 1)
    else
      -- „Beißen (Rang 3)“, nicht belegt „Beißen (Rang 3)?“; ohne Rangnummer nur der Name
      local rank = ns.RankLabel(e.a, e.r)
      text = text .. (rank ~= "" and " (" .. rank .. ")" or "") .. ns.TeachMark(e.a, e.r, e.conf)
      local state, red, green, blue = ns.KnownState(e.a, e.r)
      if state then
        tooltip:AddLine(text .. " – " .. (state == "known" and L["you have it"] or L["you lack it"]), red, green, blue)
      else
        tooltip:AddLine(text, 1, 1, 1)
      end
    end
  end
  if ns.db.ui.tooltipGapAfter then tooltip:AddLine(" ") end
end

-- Tooltip des eigenen Pets, am Tier wie am Pet-Rahmen (#340): je Fähigkeit mit einem höheren Rang eine Zeile, „Große
-- Ausdauer: Rang 5 lernbar“. „Zu wenig TP“ steht hier nicht (ns.UpgradeList). Zwischen „lernbar“ und „fehlt dir“ eine
-- Zeile „9 neue Fähigkeiten lernbar“ mit dem Plus; sie kommt und geht mit ihm (#347). true, wenn es das eigene Pet ist
local function petLines(tooltip, guid)
  guid = ns.clean(guid)
  local ok, pet = pcall(UnitGUID, "pet")
  if not (ok and guid and ns.clean(pet) == guid) then return false end
  local list, new = ns.UpgradeList(), ns.NewCount()
  if #list == 0 and new == 0 then return true end
  if ns.db.ui.tooltipGapBefore then tooltip:AddLine(" ") end
  tooltip:AddLine("Forever Hunter Pets", 0.62, 0.83, 0.37)
  local function newLine()
    if new == 0 then return end
    local text, red, green, blue = ns.NewText(new)
    tooltip:AddLine("|T" .. ns.PLUS_ICON .. ":16:16|t " .. text, red, green, blue)
    new = 0
  end
  for _, u in ipairs(list) do
    if u.state == "lacking" then newLine() end
    local text, red, green, blue = ns.UpgradeText(u.a, u)
    tooltip:AddLine(iconTag(u.a) .. " " .. u.name .. ": " .. text, red, green, blue)
  end
  newLine()
  if ns.db.ui.tooltipGapAfter then tooltip:AddLine(" ") end
  return true
end

-- Tooltip eines Pet-Zaubers (Pet-Leiste, Zauberbuch des Pets, #278): Kann das aktive Pet den Rang, der Jäger aber
-- noch nicht, eine Zeile als Warnung. Könnte das Pet einen höheren Rang haben, eine zweite (#340). Sonst nichts. Die Zauber-IDs dort sind die der Pet-Ränge aus den Daten. Gilt
-- unabhängig von der Einstellung für den Tier-Tooltip: Es warnt vor dem Freilassen. Geheime Werte: keine Zeile.
-- Zwei Wege führen hierher (Rückmeldung des Tooltips und die Haken an SetPetAction/SetSpellBookItem, siehe hook);
-- steht eine Zeile schon unter den letzten beiden, kommt sie nicht noch einmal.
local function warnText() return ns.PetAheadMark(L["You lack it – don't release your pet"]) end

local function hasLine(tooltip, text)
  local n = tooltip.NumLines and tooltip:NumLines()
  if type(n) ~= "number" then return false end
  local prefix = (tooltip.GetName and tooltip:GetName() or "GameTooltip") .. "TextLeft"
  for i = math.max(n - 1, 1), n do
    local fs = _G[prefix .. i]
    if fs and fs.GetText and ns.clean(fs:GetText()) == text then return true end
  end
  return false
end

-- Zauber-ID, die der Tooltip selbst nennt
local function tooltipSpell(tooltip)
  if not tooltip.GetSpell then return nil end
  local ok, _, sid = pcall(tooltip.GetSpell, tooltip)
  return ok and ns.clean(sid) or nil
end

-- Zauber-ID eines Platzes im Zauberbuch: neue API (Tabelle mit spellID), sonst die alte (Typ, ID). Der Tooltip des
-- Zauberbuchs nennt seine ID nicht selbst (Test am 18.12.2026)
local function bookSpell(slot, bank)
  local SB = C_SpellBook
  if SB and SB.GetSpellBookItemInfo then
    local ok, info = pcall(SB.GetSpellBookItemInfo, slot, bank)
    info = ok and ns.clean(info)
    if type(info) == "table" then return ns.clean(info.spellID) end
  end
  if GetSpellBookItemInfo then
    local ok, _, id = pcall(GetSpellBookItemInfo, slot, bank)
    return ok and ns.clean(id) or nil
  end
  return nil
end

-- true, wenn eine Zeile dazukam
local function spellLines(tooltip, id)
  id = ns.clean(id)
  if type(id) ~= "number" then id = tooltipSpell(tooltip) end
  if type(id) ~= "number" then return false end
  local hit, added = ns.RankById(id), false
  if hit and ns.PetAhead(hit.a, hit.r) and not hasLine(tooltip, warnText()) then
    tooltip:AddLine(warnText())
    added = true
  end
  local u, a = ns.UpgradeOfSpell(id)
  if u then
    local text, red, green, blue = ns.UpgradeText(a, u)
    if not hasLine(tooltip, text) then
      tooltip:AddLine(text, red, green, blue)
      added = true
    end
  end
  return added
end

local function hook()
  local function run(tooltip, guid)
    local ok, err = pcall(function() if not petLines(tooltip, guid) then addLines(tooltip, guid) end end)
    if not ok then ns.ReportError("tooltip", err) end
  end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
      -- nur der gewöhnliche Tooltip, nicht Vergleichs- oder Addon-eigene
      if tooltip == GameTooltip then run(tooltip, data and data.guid) end
    end)
    -- Zauberbuch und Aktionsleiste liefern „Zauber“, die Pet-Leiste womöglich „Pet-Aktion“: beide, je einmal
    local seen = {}
    for _, kind in ipairs({ "Spell", "PetAction" }) do
      local t = Enum.TooltipDataType[kind]
      if t and not seen[t] then
        seen[t] = true
        TooltipDataProcessor.AddTooltipPostCall(t, function(tooltip, data)
          if tooltip ~= GameTooltip then return end
          local ok, err = pcall(spellLines, tooltip, data and data.id)
          if not ok then ns.ReportError("tooltip", err) end
        end)
      end
    end
  elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetUnit", function(self)
      local _, unit = self:GetUnit()
      unit = ns.clean(unit)
      if unit then run(self, UnitGUID(unit)) end
    end)
  end
  -- Pet-Leiste und Zauberbuch in Forever gehen nicht über die Rückmeldung oben (Test am 18.12.2026): deshalb auch
  -- direkt an den Methoden, die sie aufrufen. Die ID der Pet-Leiste kommt aus GetPetActionInfo (7. Wert),
  -- sonst aus dem Tooltip. Nach einer neuen Zeile Show, damit der Tooltip seine Größe anpasst.
  if hooksecurefunc and GameTooltip then
    local function after(self, id)
      local ok, added = pcall(spellLines, self, id)
      if not ok then ns.ReportError("tooltip", added) elseif added then self:Show() end
    end
    if GameTooltip.SetPetAction then
      hooksecurefunc(GameTooltip, "SetPetAction", function(self, slot)
        local id
        if GetPetActionInfo then
          local ok, _, _, _, _, _, _, sid = pcall(GetPetActionInfo, slot)
          id = ok and sid or nil
        end
        after(self, id)
      end)
    end
    -- Zauberbuch: ID über den Platz (bookSpell); manche Fenster zeigen den Zauber auch über seine ID
    if GameTooltip.SetSpellBookItem then
      hooksecurefunc(GameTooltip, "SetSpellBookItem", function(self, slot, bank) after(self, bookSpell(slot, bank)) end)
    end
    if GameTooltip.SetSpellByID then
      hooksecurefunc(GameTooltip, "SetSpellByID", function(self, id) after(self, id) end)
    end
  end
end

ns.On("PLAYER_LOGIN", function() ns.SafeCall("tooltip", hook) end)
