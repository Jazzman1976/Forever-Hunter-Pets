-- #184: Einstellung „Jagderfolge“ unter dem Entdeckermodus (an, je Charakter, nur dort bedienbar) und der Hinweis ganz
-- unten, wo die eigenen Funde liegen. Passt die Vorlage des Hinweises nicht zum Client, fehlt nur er.
-- lädt: UI/Settings.lua
local set, order, boxes, parents = {}, {}, {}, {}
local function layout() return { AddInitializer = function(self, i) self[#self + 1] = i end } end
local page = layout()
local templates = { ForeverHunterPetsLogoTemplate = true, ForeverHunterPetsNoteTemplate = true }
C_XMLUtil = { GetTemplateInfo = function(n) return templates[n] and {} or nil end }
CreateSettingsListSectionHeaderInitializer = function()
  return { GetTemplate = function() return "SettingsListSectionHeaderTemplate" end }
end
Settings = {
  VarType = { Boolean = "boolean" },
  RegisterVerticalLayoutCategory = function() return {}, page end,
  RegisterAddOnCategory = function() page.registered = #page end,
  CreateElementInitializer = function(template, data) return { template = template, name = data.name } end,
  RegisterAddOnSetting = function(_, key, variable, tbl, _, label, default)
    if tbl[variable] == nil then tbl[variable] = default end
    local s = { key = key, label = label, default = default, tbl = tbl, variable = variable }
    s.SetValueChangedCallback = function(_, fn) s.changed = fn end
    set[key] = s
    order[#order + 1] = key
    return s
  end,
  CreateCheckbox = function(_, s, text)
    local init = { setting = s, text = text }
    init.SetParentInitializer = function(self, parent, enabled) parents[s.key] = { parent = parent, enabled = enabled } end
    boxes[s.key] = init
    return init
  end,
}
CreateFrame("Frame")
Minimap = CreateFrame("Frame")
ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = {}, seenIn = {} }
Login({ loc = {}, seenIn = {} })

local s = set.ForeverHunterPets_Feats
ok(s and s.label == "Jagderfolge" and s.default == true and s.tbl == NS.char, "Einstellung „Jagderfolge“, an, je Charakter")
ok(NS.char.feats == true and NS.FeatsOn(), "ohne Zutun an")
ok(order[1] == "ForeverHunterPets_DiscoverMode" and order[2] == "ForeverHunterPets_ShareFinds" and order[3] == "ForeverHunterPets_Feats",
  "gleich nach „Funde anderer Charaktere“")
local p = parents.ForeverHunterPets_Feats
ok(p.parent == boxes.ForeverHunterPets_DiscoverMode and p.enabled() == true, "Unteroption des Entdeckermodus")
NS.char.discover = false
ok(p.enabled() == false, "im Komplettmodus nicht bedienbar")
NS.char.discover = true
ok(boxes.ForeverHunterPets_ShareFinds.text:find("Jagderfolge"), "„Funde anderer Charaktere“ nennt die Jagderfolge")
local changed = 0
NS.OnModeChanged(function() changed = changed + 1 end)
NS.char.feats = false
s.changed()
ok(changed == 1 and not NS.FeatsOn(), "Umschalten wirkt sofort")

ok(page[1].template == "ForeverHunterPetsLogoTemplate", "Logo oben")
local note = page[#page]
ok(note.template == "ForeverHunterPetsNoteTemplate" and page.registered == #page, "Hinweis ganz unten")
ok(note.name == "", "ohne Namen, also ohne Tooltip")
ok(FOREVERHUNTERPETS_SETTINGS_NOTE == "Deine Funde und Jagderfolge liegen nur auf diesem Computer, im Ordner WTF des Spiels.\n"
  .. "Mach eine Kopie dieses Ordners, bevor du ihn löschst, sonst fängst du neu an.", "Text des Hinweises")
-- Vorlage fehlt: Seite ohne Hinweis
templates.ForeverHunterPetsNoteTemplate = nil
page = layout()
FireEvent("PLAYER_LOGIN")
ok(#page == 1 and page[1].template == "ForeverHunterPetsLogoTemplate", "ohne Vorlage kein Hinweis, sonst alles da")
