-- #184: Ein Client ohne AlertFrame und ohne PlaySound: Die Chatzeile kommt trotzdem, kein Fehler.
-- lädt: UI/Widgets.lua UI/Feats.lua UI/FeatAlert.lua
local npc, map
for n, zones in pairs(NS.Data.coords) do
  if NS.Data.beasts[n] and not NS.Blocked(n, next(zones)) then npc, map = n, next(zones) end
end
ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = {}, seenIn = {}, lore = {} }
Login({ loc = {}, seenIn = {}, lore = {} })
RunTimers()
NS.StudyByLore(npc, map, "AA")
RunTimers()
local found = false
for _, p in ipairs(PRINTED) do if p:find("Jagderfolg geschafft: Tierbesitzer (1 Jagdpunkt)", 1, true) then found = true end end
ok(found, "Chatzeile ohne Banner")
