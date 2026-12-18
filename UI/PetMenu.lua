-- Forever Hunter Pets · Menü des eigenen Pets (Rechtsklick aufs Porträt, #278): Kann das aktive Pet einen Rang, den
-- der Jäger noch nicht hat, steht vor „Freilassen“ ein „!“, und beim Hovern nennt ein Tooltip die Ränge. So lässt man
-- das Tier nicht aus Versehen frei. Klick und Bestätigungsdialog des Spiels bleiben, wie sie sind.
--
-- Weg: Menu.ModifyMenu, der für Addons vorgesehene Eingriff ins Menüsystem; „Freilassen“ ist keine geschützte
-- Aktion. Gefunden wird das Element über das Wort des Clients (PET_ABANDON), nicht über eine Position. Findet es
-- sich nicht, kommt dieselbe Warnung als eigene Zeile ans Ende des Menüs. Ohne Menu.ModifyMenu (älterer Client)
-- bleibt das Menü unverändert.
local _, ns = ...
local L = ns.L

-- Text eines Menüelements, wie das Menüsystem ihn führt
local function textOf(desc)
  if MenuUtil and MenuUtil.GetElementText then
    local ok, t = pcall(MenuUtil.GetElementText, desc)
    if ok and type(t) == "string" then return t end
  end
  return type(desc.text) == "string" and desc.text or nil
end

-- Wörter des Clients für „Freilassen“
local function releaseWords()
  local words = {}
  for _, key in ipairs({ "PET_ABANDON", "ABANDON_PET" }) do
    local w = ns.clean(_G[key])
    if type(w) == "string" and w ~= "" then words[w] = true end
  end
  return words
end

-- das Element „Freilassen“, auch eine Ebene tiefer
local function findRelease(root, words)
  if not root.EnumerateElementDescriptions then return nil end
  for _, desc in root:EnumerateElementDescriptions() do
    local t = textOf(desc)
    if t and words[t] then return desc, t end
    local inner = findRelease(desc, words)
    if inner then return inner, textOf(inner) end
  end
  return nil
end

-- Tooltip: „! Fehlt dir“ und je Rang eine Zeile mit Icon – kurz, wie vom Maintainer gewünscht (Test #278)
local function tooltipFor(list)
  return function(tooltip)
    tooltip:SetText(ns.PetAheadMark(L["You lack it"]))
    for _, x in ipairs(list) do
      local rank = ns.RankLabel(x.a, x.r)
      tooltip:AddLine("|T" .. ns.AbilityIcon(x.a) .. ":14:14|t " .. ns.AbilityName(x.a) .. (rank ~= "" and (" " .. rank) or ""),
        1, 1, 1)
    end
  end
end

-- Schrift einer Menüzeile: das Feld fontString der Vorlage, sonst die Schrift mit dem alten Text
local function markButton(button, text, marked)
  local fs = button.fontString
  if not (fs and fs.SetText) and button.GetRegions then
    for _, region in ipairs({ button:GetRegions() }) do
      if region.GetObjectType and region:GetObjectType() == "FontString" and ns.clean(region:GetText()) == text then
        fs = region
      end
    end
  end
  if fs and fs.SetText then fs:SetText(marked) end
end

local function modify(_, root)
  local list = ns.PetAheadList()
  if #list == 0 then return end
  local desc, text = findRelease(root, releaseWords())
  if desc then
    local marked = "|cffffa633!|r " .. text
    if MenuUtil and MenuUtil.SetElementText then
      MenuUtil.SetElementText(desc, marked)
    else
      desc.text = marked
    end
    -- Den Text zu ändern, zeigte im Test kein „!“ (die Zeile hatte ihren Text schon): deshalb auch beim Aufbau der
    -- Zeile direkt in ihre Schrift
    if desc.AddInitializer then desc:AddInitializer(function(button) markButton(button, text, marked) end) end
    if desc.SetTooltip then desc:SetTooltip(tooltipFor(list)) end
    return
  end
  -- Rückfallebene: eigene Zeile am Ende, ein Klick schließt nur das Menü
  if root.CreateDivider then root:CreateDivider() end
  if root.CreateButton then
    local line = root:CreateButton(ns.PetAheadMark(L["Your pet has it"]), function() end)
    if line and line.SetTooltip then line:SetTooltip(tooltipFor(list)) end
  end
end

ns.On("PLAYER_LOGIN", function()
  ns.SafeCall("petmenu", function()
    if not (Menu and Menu.ModifyMenu) then return end
    Menu.ModifyMenu("MENU_UNIT_PET", function(owner, root, context)
      local ok, err = pcall(modify, owner, root, context)
      if not ok then ns.ReportError("petmenu", err) end
    end)
  end)
end)
