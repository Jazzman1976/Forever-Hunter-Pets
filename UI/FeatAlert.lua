-- Forever Hunter Pets · Meldung eines Jagderfolgs (#184): das Erfolgsbanner des Spiels mit eigenem Inhalt, unten in der
-- Mitte, dazu Ton und Chatzeile. Aufgerufen von Core/Feats.lua, nie im Kampf.
-- Eben Geschafftes bekommt je ein Banner. Nachgetragenes (erster Start, neue Version, Umschalten einer Einstellung)
-- kommt in ein einziges: Der Client zeigt zwei zugleich und lässt sechs warten, der Rest ginge verloren. Bringt eben
-- Geschafftes einen neuen Jägerrang, folgt dafür ein eigenes Banner; Nachgetragenes meldet ihn nicht.
-- Technik im Spiel geprüft (docs/technik/api-befunde.md): eine eigene Warteschlange mit der Vorlage des Clients. Ihre
-- Rahmen gehören nur uns, die Erfolge des Spiels bleiben unberührt. Angelegt wird sie erst bei der ersten Meldung.
-- Fehlt die Vorlage oder passt sie nicht mehr, bleiben Ton und Chatzeile.
local _, ns = ...
local L = ns.L

local TEMPLATE, SHIELD = "AchievementAlertFrameTemplate", "ui-achievement-shield-2"
local DURATION, SOUND = 8, 73277
local RANK_ICON = "Interface\\Icons\\ClassIcon_Hunter"
local system   -- nil: noch nicht angelegt, false: geht in diesem Client nicht

-- Der Reiter „Jagderfolge“; während der Tour bleibt deren Ansicht
local function openTab()
  if not ns.FeatsOn() then return end
  if not (ns.frame and ns.frame:IsShown()) then ns.Toggle() end
  if ns.frame and ns.frame:IsShown() and not (ns.TourStep and ns.TourStep()) then ns.frame.ShowView("feats") end
end

-- Rechtsklick schließt wie bei den Meldungen des Spiels. Das Skript der Vorlage öffnete sonst das Erfolgsfenster, und
-- das kennt unsere Jagderfolge nicht.
local function onClick(self, button, down)
  if AlertFrame_OnClick and AlertFrame_OnClick(self, button, down) then return end
  ns.SafeCall("feats", openTab)
end

local function fill(f, a)
  f.Unlocked:SetFontObject(GameFontBlackTiny)
  f.Unlocked:SetText(a.head or L["Hunting feat"])
  f.Name:SetText(a.name)
  f.Shield.Points:SetFontObject(a.points < 100 and GameFontNormal or GameFontNormalSmall)
  f.Shield.Points:SetText(a.points)
  f.Shield.Icon:SetAtlas(SHIELD)
  f.Icon.Texture:SetTexture(a.icon)
  f.duration = DURATION
  f:SetScript("OnClick", onClick)
end
-- Läuft in der Warteschlange des Clients: Ein Fehler darf dort nicht heraus. false heißt „nicht zeigen“.
local function setUp(f, a)
  if ns.SafeCall("feats", fill, f, a) then return true end
  system = false
  return false
end

local function banner(a)
  if system == nil then
    system = false
    local ok, s = pcall(function()
      -- lädt den Teil der Oberfläche, den die Vorlage beim Anlegen braucht
      if AchievementFrame_LoadUI then AchievementFrame_LoadUI() end
      return AlertFrame:AddQueuedAlertFrameSubSystem(TEMPLATE, setUp, 2, 6)
    end)
    if ok and s then system = s end
  end
  if system and not pcall(system.AddAlert, system, a) then system = false end
end

local function pointsText(n)
  return n == 1 and L["1 hunting point"] or (L["%d hunting points"]):format(n)
end

-- fresh: Liste aus ns.Feats(), late: nachgetragen, rank: neuer Jägerrang oder nil, points: Jagdpunkte insgesamt
function ns.AnnounceFeats(fresh, late, rank, points)
  local icons = {}
  for _, g in ipairs(ns.FEAT_GROUPS) do icons[g.key] = g.icon end
  if late and #fresh > 1 then
    local sum = 0
    for _, f in ipairs(fresh) do sum = sum + f.points end
    local name = (L["%d hunting feats credited"]):format(#fresh)
    banner({ name = name, points = sum, icon = ns.FEATS_ICON })
    ns.Print((L["%s (%s). You find them in the “%s” tab."]):format(name, pointsText(sum), L["Hunting feats"]))
  else
    for _, f in ipairs(fresh) do
      banner({ name = f.title, points = f.points, icon = icons[f.group] })
      ns.Print((late and L["Hunting feat credited: %s (%s)"] or L["Hunting feat achieved: %s (%s)"])
        :format(f.title, pointsText(f.points)))
    end
  end
  if rank then
    banner({ head = L["New hunter rank"], name = L[rank.name], points = points, icon = RANK_ICON })
    ns.Print((L["New hunter rank: %s (%s)"]):format(L[rank.name], pointsText(points)))
  end
  if #fresh > 0 and PlaySound then pcall(PlaySound, SOUND, "Master") end
end
