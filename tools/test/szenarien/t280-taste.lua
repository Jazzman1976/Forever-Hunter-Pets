-- #280: Das Fenster lässt sich per Taste öffnen und schließen. Die Belegung steht in Bindings.xml (liest der Client
-- selbst, hier nicht prüfbar) und ruft ForeverHunterPets_Toggle; die ruft wie /fhp und der Knopf im Addon-Menü
-- ns.Toggle. Die Texte im Menü „Tastaturbelegung“ kommen aus BINDING_HEADER_… und BINDING_NAME_… (deutscher Client).

Login({})
local toggled = 0
NS.Toggle = function() toggled = toggled + 1 end

ok(BINDING_HEADER_FOREVERHUNTERPETS == "Forever Hunter Pets", "Überschrift im Menü: Forever Hunter Pets")
ok(BINDING_NAME_FOREVERHUNTERPETS_TOGGLE == "Fenster öffnen oder schließen", "Name der Belegung übersetzt")
ok(NS.Locales.deDE["Open or close the window"] ~= nil, "englischer Schlüssel hat eine Übersetzung")

ok(type(ForeverHunterPets_Toggle) == "function", "ForeverHunterPets_Toggle gibt es")
ForeverHunterPets_Toggle()
ok(toggled == 1, "Taste ruft ns.Toggle")
ForeverHunterPets_OnCompartmentClick()
ok(toggled == 2, "Knopf im Addon-Menü ruft weiter ns.Toggle")
SlashCmdList.FOREVERHUNTERPETS("")
ok(toggled == 3, "/fhp ruft weiter ns.Toggle")

-- ein Fehler in ns.Toggle landet in der Fehlermeldung des Addons, nicht beim Client
NS.Toggle = function() error("kaputt") end
ERRORS = {}
ForeverHunterPets_Toggle()
ok(#ERRORS == 1 and ERRORS[1]:find("window", 1, true), "Fehler beim Öffnen per Taste wird abgefangen")
ERRORS = {}
