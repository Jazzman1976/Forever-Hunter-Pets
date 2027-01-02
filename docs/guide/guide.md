# Forever Hunter Pets – User Guide

Everything the addon does, how it works and why it behaves the way it does. Short version in the [README](../../README.md).

**Contents:** [The idea](#the-idea) · [Getting started](#getting-started) · [Complete mode and explorer mode](#complete-mode-and-explorer-mode) · [The window](#the-window) · [Abilities](#abilities) · [Zone](#zone) · [Training](#training) · [Beast tooltip](#beast-tooltip) · [How the addon learns](#how-the-addon-learns) · [Your learning progress](#your-learning-progress) · [Sharing with other players](#sharing-with-other-players) · [Trustworthy data](#trustworthy-data) · [What your pet can learn](#what-your-pet-can-learn) · [Pet frame](#pet-frame) · [Settings](#settings) · [Commands](#commands) · [Questions and answers](#questions-and-answers)

## The idea

Hunters learn pet abilities from beasts: tame a beast that knows a rank, let it use the ability in combat until the game says you learned it, and from then on you can teach that rank to every pet. The hard part is knowing **which beast teaches which rank, and where it lives**.

Forever Hunter Pets answers that – and turns the search into a game:

- **Find everything.** The addon catalogues every ability, every rank, every beast that teaches it and every place it was seen.
- **Collected in the game.** Nothing comes from websites or other addons. What the addon knows was found by players of the addon – by you, and by others who share what they see.
- **Gaps are tasks.** What nobody has found yet is shown as such (a red ✖ with *No data*, *spawn point unknown*). Finding it is part of the fun.
- **Your choice how you want to play.** In *explorer mode* the search becomes a hunt of your own: the more you discover, the more you unlock. *Complete mode* is a reference book of what is known so far – without the hunt.

The addon follows the language of your client (English and German).

## Getting started

### Installation

The folder in `AddOns` must be named `Forever-Hunter-Pets`, like the `.toc` file inside it.

- **With the CurseForge app** (easiest): pick WoW Forever and install [Forever Hunter Pets](https://www.curseforge.com/wow/addons/forever-hunter-pets). The app picks the right folder and keeps the addon up to date.
- **With git** (easy to update with `git pull`):
  ```
  cd "<World of Warcraft>\_forever_\Interface\AddOns"
  git clone https://github.com/Jazzman1976/Forever-Hunter-Pets Forever-Hunter-Pets
  ```
- **Without git:** download the ZIP, unpack it into `AddOns` and rename the folder (for example `Forever-Hunter-Pets-main`) to `Forever-Hunter-Pets`. This file must exist afterwards:
  `<World of Warcraft>\_forever_\Interface\AddOns\Forever-Hunter-Pets\Forever-Hunter-Pets.toc`

`_forever_` is the folder of the WoW Forever client inside your World of Warcraft folder. Start the game (a new addon needs a full restart, `/reload` is not enough) and make sure **Forever Hunter Pets** is ticked under **AddOns** on the character selection screen.

**Updating:** the CurseForge app, `git pull`, or replace the folder. Your progress and collected data live in the client's `WTF` folder and survive the update. After an update that adds new files, restart the game once.

**Coming from version 0.5.0 or older:** the folder used to be called `ForeverHunterPets`. Delete the old folder, and in `WTF\Account\<account>\SavedVariables` (and in each character's `SavedVariables` folder) rename `ForeverHunterPets.lua` to `Forever-Hunter-Pets.lua` to keep your progress.

### First start

Type `/fhp` or click the button at the minimap. You can also open and close the window with a key of your choice: set it under *Options → Gameplay → Key Bindings → Forever Hunter Pets → Open the window* (no key is set by default). The first time a character opens the addon, it asks **how you want to play**:

- **Explorer mode** – the hunt is yours: the world is full of beasts and their secrets. The more you discover, the more you unlock – from the first glimpse to what a beast teaches. Fill your trophy wall and raise your hunter rank.
- **Complete mode** – the addon serves as a reference book: what is known about the beasts, you can look up here. In return there is nothing to discover, no progress of your own and no hunter rank.

![Start view: explorer mode and complete mode side by side, each with a short description and a button, below the notes on the data, your characters and sharing (German client)](../images/start.jpg)

The data is still growing, so don't be surprised if something is missing.

If you close the window without choosing, you play in explorer mode. Until you choose, the addon shows nothing that could spoil the search; it already collects in the background. Every character chooses on its own; you can change it any time in the settings or with `/fhp mode`, or open the start view again with `/fhp start`.

The window also tells you that **sharing** is on: what you see, tame and read in *Beast Training* is shared with other players of the addon, and once enough of them have confirmed it, it becomes part of the addon's data under the MIT license. It also says that the addon joins the channel `ForeverHunterPetsNet` to find other players of the addon: others there see your character name, the data itself is whispered invisibly, and only a short code is stored. You can switch sharing, or just the channel, off in the settings; then the note is left out or shortened.

In explorer mode, a short **tour** follows the first time you open the window: speech bubbles show you where the beasts, the checkboxes, the map and your progress are, and what the other tabs are for. Close it any time with the X or Esc. It comes once per account; `/fhp tour` shows it again.

**After an update.** The first time you open the addon after an update, a small *What's new* window lists up to five points about the new version, with the buttons *Got it* and *Settings*. If you skipped several versions, it shows the latest ten points and tells you where to read the rest. It comes once per account, only for characters that already had the addon before the update – a new character gets the start view instead. It never opens by itself and only tells you about the version you have installed, never about newer versions or betas. `/fhp news` shows it again any time.

![Tour, step 2 of 7: the list of beasts is framed in gold, and a speech bubble explains hidden, tracked, found and studied beasts (German client)](../images/tour.jpg)

The current mode is shown in small letters in the top right corner of the window, next to the gear. Hover over it for a short explanation; click it to open the settings.

## Complete mode and explorer mode

| | Complete mode | Explorer mode |
| --- | --- | --- |
| Meant for | players who want the answer | players who want to search |
| Teaching beasts, names, spawn points | everything that is known: the shipped data, what other players shared, what you found | only what you found yourself; once you have tamed a beast, everything that is known about what it teaches |
| Beasts you have not found | shown with their name, like all others | shown anonymously as *hidden beast* or *4 hidden beasts*, or as a count (*2 not studied yet*) |
| Status of a beast (*tracked* …) | not shown – it doesn't matter there | shown in the beast tooltip and in the Zone tab |
| Progress in the Zone tab | how much of the zone is known at all (the state of data collection) | how much of the zone **you** know, and per zone in the zone list |
| [Hunting feats](#hunting-feats) and hunter rank | – | goals for your own finds, in a tab of their own |
| Collecting and sharing | on | on – explorers help everybody |

Both modes rest on the same data; explorer mode only decides *when* you see it. Once you have tamed a beast yourself, the addon shows everything that is known about what it teaches – also ranks your own taming did not show, for example because you tamed it at a lower level – and lists it with every rank it teaches in the Abilities tab.

**Switching.** Tick or untick *Explorer mode* in the settings (the gear, or a click on the mode in the title bar), or type `/fhp mode`. Before it switches to complete mode, `/fhp mode` asks first – complete mode reveals everything at once. Your finds are kept either way: the addon collects in complete mode too, so nothing is lost when you switch back.

In explorer mode every character discovers on its own: what your other characters sighted, found or tamed does not count for this one. If you'd rather share your finds across the account, switch on *Show finds of my other characters* below *Explorer mode* in the settings. The mode is chosen per character, and so is this option. Collecting and sharing with other players work the same either way.

**Coming from version 0.10.0 or older:** back then finds counted for the whole account. Your main character – the one with the most sightings and tamings – keeps them; your other characters start from scratch.

## The window

Four tabs: **Abilities**, **Zone**, **Trophies** and **Training**; in explorer mode a fifth, **Hunting feats**. Top right: the current mode, the gear (opens the settings) and the close button.

## Abilities

Every pet ability, rank by rank, and the beasts that teach it.

![Abilities tab in complete mode: ranks with checkbox, pet level, training points and number of teaching beasts on the left; Claw rank 5 on the right with the families that can learn it and its teaching beasts, split into those you can tame at your level and those you can't yet (German client)](../images/abilities.jpg)

**The list (left).** In alphabetical order, one row per rank: name, rank, from which pet level, training point cost (*15 TP (0 TP)* means some families pay less – *Learnable by* on the right names them; with a family selected you see only its price), and how many beasts teach it (*3 beasts*). In explorer mode, beasts you have not studied yet are counted instead (*2 not studied yet*). A red ✖ with *No data* means nobody has found a beast for this rank yet. The checkbox shows whether **you, the hunter,** have learned the rank (see [learning progress](#your-learning-progress)); its tooltip says *You have it* or *You lack it*. An orange **! your pet has it** after the rank marks ranks your current pet has, but you don't have yet – don't release that pet too early.

**Filters (top).**
- **Show** (left) – a multi-select. By status, from the hunter's point of view: **you lack it, in reach** (a beast up to your level or the pet trainer teaches it), **you lack it, out of reach** (every known teaching beast is above your level, or none is known), **you have it**. In explorer mode, beasts you have not studied yet count as well: *in reach* then tells you there is something to find at your level, not which beast it is. If nobody knows a beast's level yet (*Level ?*), the pet level of the rank counts instead, or 60 if that is missing too. You can learn a rank long before your pets are high enough to be taught it. By source: **innate** (what a beast brings along and can never be taught, like its attack speed) and **Pet trainer** (learned from the trainer, no taming needed). A tick means "is shown".
- **Zone** and **family** (right). *Current zone* follows where you stand, *Current family* your active pet. With a zone selected, *in reach* means in reach in this zone. In explorer mode, the zone list and the ranks per zone are the same as in complete mode: you learn that a rank can be found in a zone, but beasts you have not studied stay hidden.
- The addon remembers your filters per character (setting *Remember filters*).

**Details (right).** Icon, name, rank, description, which families can learn it (**?** behind a family: uncertain), and the teaching beasts – the easiest first, split into *Tameable at your level* and *Above your level*. In explorer mode, a single line at the end counts the ones you have not studied yet (*4 hidden beasts*). Hover over a beast for its level, classification, family, zones and an **effort** rating (easy, medium, hard – based on level, elite or rare, dungeon or raid, number of known spawn points, enemy faction territory). Uncertain beasts are listed under their own heading and marked **?** (see [trustworthy data](#trustworthy-data)). In explorer mode, teaching beasts you have not studied yourself appear as *hidden beast*.

**Beast page.** Click a beast: its level, family and (in explorer mode) status, its 3D model (drag to rotate), a short profile – the family's specialization and diet (known once you or the addon's data have looked at such a beast with *Beast Lore*) and what the beast teaches, with **! your pet has it** – and the zone map with its spawn points (in explorer mode: all known ones in the zones where you found and tamed it). The map is revealed as far as your character has explored the zone, like the world map. Spawn points show the area, not the exact spot (see [spawn points](#spawn-points)).

![Beast page: a tarantula with its level, family and status, the specialization and diet of its family, the rank it teaches, its 3D model, and its spawn points on the map of the Redridge Mountains (German client)](../images/beast.jpg)

## Zone

A progress book for one zone at a time. At the top, *Current zone* is selected: it shows the zone you are in and follows you when you move to another zone. Pick a zone from the list to stay on it, and *Current zone* to follow again. In a zone without known beasts (a capital city, for example) the list says so. A zone you discover appears in the list right away.

![Zone tab for Stranglethorn Vale in explorer mode: the beasts of the zone with status, checkbox, family, level and what they teach on the left, the studied ones first; the spawn points of the selected gorilla and the counters with their tiles on the right, hidden beasts and ranks as question marks (German client)](../images/area.jpg)

**Where is the hunt worth it?** In explorer mode, every zone in the list shows how far you are there: *The Barrens 3/12* means you have found 3 of its 12 beasts (the same number as the *Beasts* counter below the map; a track doesn't count yet). A zone where you have found every beast also carries a ✔ tick. At the very top of the list, a line you can't select sums it up: *All zones: 37 of 134 beasts found*. A beast that lives in several zones counts in each of them, but only once in this sum. The zones stay in alphabetical order. In complete mode the list shows just the names.

![Zone list in explorer mode: at the top the sum over all zones, then every zone with the beasts you have found there, a finished zone with a tick (German client)](../images/zones.jpg)

**The beasts (left).** Every beast of the zone, with the checkbox from *Abilities*, its family icon, its name and below: family, level and what it teaches – *teaches* followed by the ability icons (hover over the row for names and ranks, each with *– you lack it* or *– you have it*), *teaches nothing*, or a red ✖ with *No data* when nobody knows yet. In complete mode an uncertain rank carries a **?** right after its icon and after the rank in the row's tooltip, as in the beast tooltip (only if you switched uncertain data on). The same **?** follows anything else that only 2 other characters have reported: a name, family or level, *teaches nothing*, or a beast that is listed in the zone only because of their spawn points.

The list has two groups, in both modes: **Common beasts** and **Special beasts**. Special are

- all **rare** and **rare elite** beasts,
- all **elite** beasts (except in instances, where nearly every beast is elite), and
- beasts that have been seen in only one or two places, or in three or four spots close together, in zones other hunters have explored well. Perhaps they appear rarely, or only through a quest – the addon can't tell.

In short: every beast with a dragon around its icon, and those hardly anyone has seen. Many of them are hard to find, so don't worry if one of them stays hidden for a long time. The number at the heading is how many of the group you have found (*7/16*), in complete mode how many there are. A zone without special beasts has just the first group. As more spawn points get known, a beast can move from *Special* to *Common*; your own spawn points don't move it.

Icons of beasts and families are round, and the frame shows the classification as on the target frame of the game: a plain ring for normal beasts, a silver dragon for *Rare* and *Rare elite*, a golden one for *Elite* and *Boss*. The word also stands behind the name, for hidden beasts too. Icons of abilities are square with the same fine frame, in all tabs: round means beast, square means ability.

- **Explorer mode:** each beast carries its status, and the checkbox follows it – a different shape at each step, so you can tell them apart without colour:

  | Status | Meaning | Checkbox |
  | --- | --- | --- |
  | **never seen** – listed as *hidden beast* | you haven't come across it in this zone yet – name hidden. The beast is known, you just have to find it: *Go on the prowl and find it.* | none |
  | **tracked** | you have seen it in this zone, but were never close to it | empty |
  | **beast found** | you were close to it in this zone, so its spawn point is on your map | dot |
  | **beast studied** | found, and you have tamed it or looked at it with *Beast Lore* – you know what it teaches (also when it teaches nothing) | ticked |

  What it teaches shows step by step: nothing while you only tracked it; once you found it, whether it teaches anything – *teaches something*, *teaches nothing*, or a red ✖ with *No data* when nobody knows yet (attack speed counts as something); once you studied it, *teaches* with the ability icons. A beast you have studied in another zone shows its icons as soon as you track it, because what a beast teaches is the same everywhere.

  Sorted by status within each group: studied first, never seen last. Every row can be selected, hidden beasts too – their name stays hidden in the map title and in the tooltip.

  **What to do next.** Hover over a row: below what it teaches, a gold line tells you how to get to the next step – for a hidden beast, that targeting it, hovering over it or seeing its nameplate picks up its trail, that *Eyes of the Beast* and *Eagle Eye* help from far away, and that *Track Beasts* shows you on the minimap where beasts are; for a tracked beast, that you need to get closer to find it; for a found beast, that taming it or looking at it with *Beast Lore* tells you what it teaches (only taming, if nobody knows yet); for a beast you studied with *Beast Lore* while nobody knows what it teaches, that taming it tells you. While the map shows no spawn point for the selected beast, it says the same in its middle: that a hidden beast is hiding somewhere in this zone, or that you have picked up the trail of a tracked beast but need to get closer to see where it lives. A hidden special beast says what is special about it: *It rarely shows itself.*, *Seen in only a few places.* or *It is stronger than other beasts.*

  When other hunters have discovered beasts in a zone since you last looked at it, a line above the beasts says so: *+ Since you last looked here, other hunters have discovered 1 new beast – the hunt goes on.* That is why a zone can grow from *8 of 8* to *8 of 9*: there is something new to find, nothing was lost. Beasts you found yourself never count here. The line stays until you pick another zone or close the window.
- **Complete mode:** every beast with its name, no status. The checkbox is ticked when it is known what the beast teaches. Beasts with known abilities come first.

**The map (right).** Shows the spawn points of the selected beast – one beast is always selected, otherwise the map would be covered in pins. In explorer mode only your own spawn points – until you have studied the beast and found it in this zone: then all known spawn points of the zone. Click another beast to switch. Click the name above the map (the one with a **>** behind it) to open the [beast page](#abilities) for this zone; *< Back* brings you back to the map and the counters. In explorer mode, only beasts you have studied have this link, as in *Trophies*, and a beast without spawn points on the map gets a hint in the middle of the map instead (see *What to do next* above).

**The counters (below the map).**
Each counter is a full sentence next to its short title; a long sentence wraps.

- **Beasts** – explorer mode: *You have found X of Y beasts*, and in zones with special beasts how many of those you found are special (*2 of them special*). Special beasts count like all others. Finding a beast moves the bar (and studying it, of course); tracking it doesn't. Complete mode: *For X of Y beasts it is known what they teach*. Hover over it to read what the statuses mean.
- **Teachers** – the teaching beasts. Explorer mode: *You have studied X of Y teaching beasts*; complete mode: *X of Y teaching beasts are known*. Beasts of this zone that teach something. Below, one tile per teaching beast: a red question mark until you have identified it, then its family icon. The frame shows its classification from the start. Hover over a tile for its name and what it teaches; click it to show the beast on the map. Hidden tiles only say *teaching beast not studied yet*, plus the classification.
- **Abilities** – explorer mode: *Doing so, you have discovered X of Y ranks*; complete mode: *X of Y ranks are known*. Ranks taught by beasts of this zone. Ranks from the pet trainer don't count – you don't have to search for them. Below, one tile per rank: a red question mark until you have discovered it, then the ability icon; hover for name and rank, click it to show the easiest beast of this zone that teaches it. A small red **x** in the corner marks a rank you have not learned yet, and the tooltip says *You lack it* or *You have it*. The x disappears as soon as you learn the rank. Attack speed carries neither, because it can't be learned; in explorer mode, a rank you have not discovered yet doesn't either.
- Tiles keep their place and flip over when you discover them. Two tiles can look the same (several ranks, several beasts of one family) – the tooltip tells them apart. If there are more than two rows, the last tile shows *+n*.
- **Spawn points** – at the bottom left: as many as the map shows over all beasts of the zone – in explorer mode your own spots plus all spawn points of the beasts you have tamed, in complete mode all known spawn points of the zone.

All three counters always read *X of Y*, even when everything is known. In complete mode all tiles are uncovered. In explorer mode, X is what you know; in complete mode, X is what is known at all – so the *Beasts* bar shows how far data collection has come. In complete mode the counters and tiles count what the list shows: with uncertain beasts switched off, uncertain ranks count nowhere; switched on, they count, and the rank tile's tooltip carries a **?** unless another beast of the zone teaches that rank for sure.

## Trophies

Every beast by family and skin – a collection to complete. At the top left you choose the zone, as in the *Zone* tab: *Current zone* (selected at first, follows you), *All zones*, or any single zone. With a zone selected, the list, the counters and the tiles show only the beasts of that zone; families and skins without a beast there disappear. On the left the families, each with a second line such as *15 different skins from 21 known beasts* and, in explorer mode, how many of its skins you have revealed (*4 / 6*). On the right the selected family: its name, *X of Y skins revealed*, its specialization and diet, the abilities it can learn, and one tile per skin, two in a row, each showing the beast at rest with the beasts of that skin below it.

*Abilities* lists what this family shares with others, *Special ability* what only this family can learn, for example *Thunderstomp* for gorillas. Both are the same in both modes and for every zone. Abilities from the pet trainer (such as *Great Stamina* or *Natural Armor*) are left out, because every family can learn them. An uncertain one appears only with *Show uncertain data* and carries a **?**.

![Trophies tab in explorer mode for all zones: the families with their counters on the left; the scorpids on the right with their specialization and diet, their abilities and their special ability, each revealed skin as a 3D model with its beasts and their levels below, a line that counts the hidden beasts, and trophies that are still hidden (German client)](../images/trophies.jpg)

- In explorer mode a skin and its beasts reveal themselves once you have **studied** one of them (tamed it or looked at it with *Beast Lore*) – a trophy has to be earned. Until then the tile shows a question mark and *hidden skin*; its beasts are not named, a single line counts them (*3 hidden beasts*). Hover for what to do.
- Revealed skins come first, then hidden ones. A last tile *skin unknown* lists the beasts whose skin nobody has recorded yet, without a picture.
- The wall shows every beast the addon knows, not only those that came with the addon: beasts you have found or tamed yourself, and beasts other players have shared (from three players on, or earlier with *Show uncertain data*). A beast that has only been seen stays off the wall until there is a spawn point or a taming for it: your own counts at once, those of other players from three players on, just like in the *Zone* tab (or from two on with *Show uncertain data*) – so every trophy is one you can really go for. New ones appear the next time you open the tab. While the tab is open, the addon looks up the skins of beasts that don't have one yet, one after another, out of combat; such a beast then moves from *skin unknown* to its own tile. Until the skins are grouped in a later update, two tiles may show the same look.
- Click a revealed beast to open its beast page with exactly this skin. If nobody knows yet where the beast lives, the page shows the world map with *spawn point unknown* on it.
- In explorer mode every zone in the list shows how many of its skins you have revealed, across all families, for example *The Barrens 3/12*, with a check mark once all are revealed; *All zones* shows the total.
- In complete mode every skin is revealed.

## Training

The page of your **active pet**. Top right you see its level, loyalty level and free training points, and below that the same as in the [banner when it advances](#what-your-pet-can-learn): **Can learn now**, **You still lack** and what the pet trainer has. Click an icon under *Can learn now* to select that rank in the list, or one under *You still lack* to open it in *Abilities*, where its beasts are listed. If it can learn nothing right now, one sentence tells you why. Without a pet, it asks you to call one.

On the left is every rank you have, in groups: **Learnable now** (green), **Not enough training points** (yellow), **Pet level too low** (red), **Your pet already has it** and **For other families** (grey). Hover for the reason. Training points (TP) come with your pet's level and loyalty; only the difference to a lower rank counts – if your pet has *Bite 3*, *Bite 4* costs only the difference. Costs are those of your pet's family: a crab learns *Dash 1* for free, a wolf pays 15 TP. Without a pet, and for other families, you see both: *15 TP (0 TP)*. **Show** hides any of these groups.

![Training tab for a cat: every rank with its state and cost in groups on the left; on the right the pet with what it can learn now, what you still lack and what the pet trainer has, below it the selected rank with the pet level it needs, its cost and the families that can learn it (German client)](../images/training.jpg)

The button **Open Beast Training** opens the game's window. Teaching happens there: the game does not let addons teach.

## Hunting feats

Goals for your hunt, and your hunter rank. The tab is there in explorer mode only; complete mode has no progress of its own. Hunting feats have nothing to do with the game's achievements: their **hunting points** only count towards your hunter rank, you can't spend them. Nothing about them is shared with other players.

**Overview.** At the top, in a big crest, your hunting points and next to them your **hunter rank**. It grows with your hunting points, whatever you earn them with; the bar shows the way to the next rank:

| Hunter rank | from hunting points |
| --- | --- |
| Tracker | 0 |
| Stalker | 15 |
| Warden | 40 |
| Big Game Hunter | 80 |
| Veteran of the Hunt | 125 |
| Master of the Wild | 200 |

Below it how many hunting feats you have achieved, the ones you achieved last (*Recently achieved*) and the ones you are closest to (*Almost there*). A single beast you are asked to find or tame never shows up there: you have done it or you haven't.

![Hunting feats, overview: the groups with their counters on the left; the crest with the hunting points, the hunter rank with the bar to the next one, the hunting feats achieved last and those almost there on the right (German client)](../images/feats-overview.jpg)

**Show (top left).** Tick what you want to see: *open* and *achieved* hunting feats, in every group and in the overview. The numbers in the list on the left always count everything. The addon remembers your ticks (setting *Remember filters*).

**The groups (left).**

| Group | What counts |
| --- | --- |
| Found beasts | how many beasts you have found across all zones – the same number as *All zones: … beasts found* at the top of the zone list in the Zone tab |
| Studied beasts | how many beasts you have studied |
| Special beasts | elite beasts studied, rare beasts found; a rare elite counts as both |
| Abilities | how many ranks you have discovered by studying beasts, attack speeds included |
| Zones | per zone *Scout* (beasts found) and *Ranger* (the same number studied), and hunting feats made for that zone; on top how many zones you are a ranger of. |

**One zone only.** In the group *Zones* you pick a zone above the list: *Current zone* (preset), which follows you, *All zones* or a fixed one. Each zone shows how many of its hunting feats you have achieved, with a tick when you have them all. With a zone picked you see its own hunting feats and those that belong to no single zone.

**Scout and Ranger** exist for 17 zones whose common beasts are well known; more follow once players have collected more. The number per zone is a bit below the common beasts known there, and every beast of the zone counts, so you never need a rare one for these two.

![Hunting feats of Dun Morogh, all achieved: Scout and Ranger, a group of snow leopards and four beasts wanted by name, each with its hunting points (German client)](../images/feats.jpg)

**Made for the zone.** 34 zones have hunting feats of their own, each with its own title. Finding counts, in that zone only; you don't need to study the beast, unless you are asked to tame it:

- *Wanted: Lupos* asks for one beast by name: a rare one, an elite or a loner. Where it lives is up to you to find out.
- *Tame: Dire Condor* asks you to tame that beast yourself. Finding it or casting *Beast Lore* on it is not enough; if you tamed it before, it counts.
- *Find 3 different bears* asks for a group: a family, a kind of beast or a theme. There is at most one per zone, and beasts nobody knows yet count as well.

If a beast you are asked to find or tame turns out not to be tameable, its hunting feat disappears. If you already have it, you keep it.

A tick and the word *Achieved* mark what you have done, with the date, and the line names the number that counted then. Goals may change with a new version of the addon – what you have achieved stays achieved.

**When you achieve one,** the game's achievement banner appears at the bottom of the screen, headed *Hunting feat*, with a sound and a chat line. If it brings you a new hunter rank, a second banner tells you so. Click a banner to open the tab, right-click to close it. In combat the addon waits until the fight is over. What you had already done before – at your first login with hunting feats, after an update, or when you switch on explorer mode or one of the options below – is credited in a single banner (*21 hunting feats credited*). It has no date and is marked *new* until you have looked at it.

**Your other characters.** With *Show finds of my other characters* switched on, their finds count here, too. Switch it off again, and only what this character achieved on its own counts; nothing is deleted, so switching it on brings everything back.

**Don't want them?** Switch off *Hunting feats* below *Explorer mode* in the settings: no tab, no banner, no hunter rank. What you have achieved stays saved.

## Beast tooltip

When you hover over a beast, the addon adds its lines below **Forever Hunter Pets**:

![Beast tooltip in explorer mode: below the beast's name and level, Forever Hunter Pets shows the status beast studied and the ranks it teaches, each marked you have it (German client)](../images/tooltip.jpg)

1. **Status** (explorer mode only): *tracked*, *beast found* or *beast studied*; none while you have never seen it.
2. **Attack speed** if it differs from normal (for example *Faster Attack III (1.5 s)*) – your pet takes it over.
3. **Every rank it teaches**, with the ability icon: *– you have it* (grey) if you have the rank, *– you lack it* (green) if not.
4. *teaches nothing* (grey) when it is known that the beast teaches nothing. In explorer mode, for a beast you have found but not studied yet: *teaches something* or *teaches nothing* (grey) – *what* it teaches you find out by taming it or with *Beast Lore*. If nobody knows yet, you see lines 5 and 6 as in complete mode. In both modes, a red ✖ with *No data* appears if nobody knows what the beast teaches and neither line 5 nor line 6 applies – for example, if the tames so far only show a spell the addon doesn't know yet.
5. *No hunter knows yet what this beast teaches. Tame it and help!* (complete mode, and in explorer mode for a beast you have found, or studied with *Beast Lore*) when neither the data nor anybody's taming says what the beast teaches. Tame it, and the addon learns what it teaches – and so does everybody you share with.
6. *Hunters need more proof of what this beast teaches. Tame it!* (complete mode, and in explorer mode for a beast you have found, or studied with *Beast Lore*) when something about the beast is known from fewer than 3 characters and the addon's data doesn't confirm it yet – even if uncertain beasts are switched off. Tame it yourself, and it counts as confirmed.

In explorer mode the ranks are listed once you have studied the beast (tamed it or looked at it with *Beast Lore*), then from all data, as in complete mode. Uncertain ranks carry a **?** (only if you switched them on). Settings: switch the tooltip off, add an empty line before or after (to separate it from other addons), and hide ranks you already have (*Also show ranks you have* – this also hides *teaches nothing*).

## How the addon learns

The addon quietly notes what you see – outside combat and instances, without slowing the game down.

### Seeing a beast

The addon looks at beasts you **target**, **hover over** with the mouse, or see with a **nameplate** (enemy nameplates must be switched on – then it notices beasts just by riding past). Only beasts you could tame count: pets of other hunters, companions of NPCs (their tooltip names an owner) and demons are left out.

| Distance | What is noted |
| --- | --- |
| any distance | a **track** in your current zone, plus the beast's name and family |
| about 28 m | name, level, classification, family and attack speed – this is shared |
| about 10 m | the **spawn point** (see below) |

**Tips for tracking:** *Eyes of the Beast* – nameplates, hovering and targeting work far away, so you pick up tracks from a distance. *Eagle Eye* – the same, but without nameplates: hover over beasts or target them. While you look through either, no spawn points are recorded: you are standing somewhere else. *Track Beasts* – shows on your minimap where beasts are, so you know where to look; it does not give a track by itself.

### Spawn points

The game only tells the addon where **you** are, not where the beast is. So a spawn point is only recorded when the beast is within about **10 m**, and rounded to a grid of 2 % of the map (about 60–100 m). The map therefore shows "around here", and a wandering beast leaves a trail of cells – which helps the search. Precise points matter more than many points; that is why the distance is short.

**Fighting a beast** gives you its spawn point too: on the way in, or next to it after the fight. During combat itself the addon rests – the game hides most information then.

**At a zone border** the spot counts for the zone *you* stand in. If you pull a beast up to the border and it stops on the other side, the zone list may show it in your zone, even though it does not live there. Known cases are kept out of the data; if you find one, please open an issue.

### Taming

When you tame a beast, the addon notes what it actually brought along: its abilities and ranks, its level and its attack speed, and the spot where you started taming (always – *Tame Beast* only reaches about 30 m). The chat says *Observed: … brought …*, attack speed first: *brought Faster Attack III (1.5 s), Bite Rank 3*. A tamed beast is *beast studied* in its zone. In explorer mode a second line follows when the taming uncovers something in the [Zone](#zone) tab: *Discovered: Bite Rank 3 – Duskwood: 5 of 12 ranks* for new rank tiles, otherwise *Discovered: … studied – Duskwood: 4 of 9 beasts studied* when the beast becomes *beast studied* there. Finding a beast stays quiet in the chat. Taming a beast you already knew stays quiet.

### Beast Lore

*Beast Lore* is the second way to *beast studied*, as good as taming. In Forever it shows no abilities, only whether the beast is tameable, its specialization and its diet (the addon notes those two for the family and shows them in the *Trophies* tab and on the beast page) – what the beast teaches comes from what the addon knows, as for a tamed beast. Cast it on a wild beast out of combat: the beast becomes *beast studied*, and the spot where you stand counts as its spawn point (*Beast Lore* reaches 40 m, *Tame Beast* 30 m – about the same cell). In explorer mode the chat says once, for example *Beast Lore: Forest Strider studied – now you know what it teaches you.* If nobody knows yet what the beast teaches, it says so and asks you to tame it: *Beast Lore* can only show what is already known. What it does record is whether the beast is tameable, and it shares that with other players (see [sharing](#sharing-with-other-players)) – also for beasts the addon already knows, so that it gets noticed if the game ever changes. A beast that *Beast Lore* shows as not tameable does not become *beast studied*. In dungeons and raids it doesn't count – the game hides there which beast it is.

**Taming in a dungeon or raid.** The game has no maps for instances and hides most information about beasts there, even out of combat. A beast you tame inside is still recorded: the instance becomes a zone of its own in both tabs, named by the game, with a single spot meaning "somewhere in this instance". Instead of a map, the *Zone* tab shows the world map with the instance's name and a short note, as the game does inside. In instances, beasts become known only by taming them – targeting and hovering don't work there.

### Beast Training and the pet trainer

Whenever you open *Beast Training* or visit the pet trainer, the addon reads the abilities and ranks shown there: spell, rank, pet level, cost. A new ability counts at once – you don't have to wait for an update. To be safe, the addon only counts *Beast Training* when two openings in a row show the same list – if something seems missing, just open the window once more. It reads the window about 1.5 seconds after it opens. If you hide rows with the window's filters, the addon briefly shows all rows to read them and then puts your filters back as they were – you may see the list jump; this happens only until the list of your pet's family has been counted, usually the first two times per session. Calling a pet also reads its spellbook and its family icon.

## Your learning progress

The addon keeps track of which ranks **you, the hunter,** have learned – per character and rank by rank (rank 3 doesn't mean you have rank 2):

- from the *Beast Training* window, each time you open it,
- from the message *You have learned a new spell*.

What your pet knows does not count – you only have the rank once the game says so. Until then the addon warns you with an orange **!** and a word, so you don't release the pet too early:

- in *Abilities*: *! your pet has it* after the rank in the list and on a beast's map page, *! you lack it* in the details;
- in *Zone*: *! your pet has it* in the tooltips of ranks and beasts;
- in the tooltip of the pet's spell (pet action bar, pet spellbook): *! You lack it – don't release your pet*;
- in your pet's menu (right-click its portrait): a **!** before the entry that releases your pet; hover over it for *! You lack it* and the ranks your pet knows that you can still learn.

Every state names whose it is: *you have it* and *you lack it* are about you, the hunter; *your pet has it* is about your pet; *beast studied* is about a beast (you tamed it or looked at it with *Beast Lore* and know what it teaches). To tick or untick ranks by hand, switch on **Manual editing** in the settings.

## Sharing with other players

Addons can't reach the internet, so players share in the game: over your guild and your group, and by whispering back when someone greets. The addon greets when you log in and when you join a group or raid; whoever greets you in your guild or group gets a greeting back, so both sides receive what the other one has. Each answer is a conversation that runs quietly in the background, one after the other, so nothing gets lost; in a big guild this can take a while after you log in. An answer picks at random from what you have, starting with what differs from the addon's data and what is not yet confirmed, and the addon remembers what each player already got from you, so you don't send the same things twice. Shared are: beasts you saw (name, level, family, classification, attack speed), what tamed beasts brought along, whether *Beast Lore* shows a beast as tameable, and spawn points – with the time and a short code instead of your name. No character names are stored. These are addon messages: nobody sees them in the chat. Messages are throttled, so traffic stays low.

**The channel as a meeting point.** To find players of the addon outside your guild and group, the addon joins the chat channel `ForeverHunterPetsNet` a little while after you log in. It never writes there – WoW Forever doesn't allow addon messages in channels anyway. The channel only shows who else is around: when you join, the addon reads the channel's member list once (without showing it in your chat) and greets up to 30 of the players there with a whisper, chosen at random (your guild is greeted through the guild). Those who have the addon answer and greet back, and both sides share as described above; each player answers at most 10 newcomers per hour. All of this is invisible addon messages. Others in the channel can see your character name, like in any channel; the addon stores no names, only a short code. The channel never takes the place of a default channel: the addon joins only once your channels have settled (not during the intro or a loading screen, not in combat or an instance), and it leaves again if a default channel such as *General* or *Trade* would end up behind it. It shows up in no chat window. If you leave the channel yourself, or it has a password, the addon stays out until you log in again and shares with guild and group only. To leave it for good, untick **Also share via the channel** below *Share observations* in the settings. New finds still go to your guild and group only; in the channel, players share once when they log in.

Up to version 1.1.0 the addon used another hidden channel (`FHPetsNet`) and wrote addon messages there, which WoW Forever doesn't allow; the addon leaves that old channel when you log in. Up to version 1.4.0 you could look for other hunters with `/fhp search`; since 1.5.0 the channel does that for you, and the command is gone. Once per session the addon checks whether it may yell to players nearby (an invisible addon message, as in the beta) and uses that way as soon as WoW Forever allows it again. If it had taken the first place in your channel list, *General* stays where it moved to: drag it back to the top in the *Channels* settings of the chat window.

What other players share shows up in your addon right away. It becomes part of the shipped data under the MIT license only once enough different characters have confirmed it (see [Trustworthy data](#trustworthy-data)); by playing with sharing on, you agree to this. The short code is derived from the character name: it keeps names out of the data, but it is a pseudonym, not full anonymity. Shared data that reaches the project is stored in its public repository even before it is confirmed – with the short code replaced by a new, secret one and the time cut to the day.

Switch **Share observations** off and nothing is sent or received.

## Trustworthy data

- **What you saw yourself** counts as confirmed – both that a beast teaches a rank and that it doesn't.
- **What other players report** counts once **3 different characters** saw the same – and their reports reached you through more than one player, so a single sender can never confirm something alone. Characters, not people: the game does not show which characters belong to one account, so someone with several characters counts once per character. That goes for everything: which beast teaches which rank, *teaches nothing*, a beast's level, and where it lives – a beast that only one or two other characters found does not show up in the *Zone* tab yet.
- **Uncertain:** what **2 other characters** have reported is *uncertain* – which beast teaches a rank, a new rank or attack speed, a beast's name, family or level, where it lives, *teaches nothing*. It is hidden by default; switch on *Show uncertain data* and it appears marked **?** right after the value (*Rank 5?*, *Level 12?*), and it counts in *X of Y*. What only one other character reports is kept, but not shown.
- **New ranks from other players:** when other players tame a beast with a rank the addon does not know yet, your game tells the addon its name and rank. Once 3 characters saw it (2 with *Show uncertain data*, marked **?**), it appears as a new rank of the ability – without pet level and training points until someone opens *Beast Training* with it. Completely new abilities only arrive with an addon update.
- **New families of an ability:** when your own *Beast Training* or your pet's spellbook shows an ability the addon does not know for that family, the family counts at once. From other players it takes 3 characters (2 with *Show uncertain data*, marked **?**). Costs and pet levels stay as shipped until an addon update, with one exception: if a family pays less than the others and newer *Beast Training* lists show the normal price again – yours, or those of 3 characters – the addon switches to the normal price at once.
- **A beast tamed without a rank although its level was high enough** is never shown as teaching it.
- **Names, family and level** of a beast appear as soon as you have seen it yourself, otherwise once 3 other characters have reported the same (for the name: 3 characters with your client's language). Until then you see what the shipped data or your own tracks know, or *Unknown beast (#ID)*.
- **WoW Forever is new** and still changes. Where nothing is known, the addon says so instead of guessing.

## What your pet can learn

Your pet has *Bite* rank 5 and is high enough for rank 6? You know *Cower*, but your pet does not? The addon tells you, as soon as you have learned *Beast Training*. It only looks at ranks your pet's level allows.

| | What it means | What to do |
| --- | --- | --- |
| green arrow, *Rank 6 learnable* | you have the rank and your pet has enough training points | open *Beast Training* and teach it |
| yellow plus, *3 new abilities learnable* | abilities your pet does not have at all yet; you have a rank, its family can learn them, and it has enough training points | have a look at the *Training* tab |
| blue arrow, *Rank 6: you lack it* | you do not have the rank yet, and your pet has enough training points for it | get it from a beast or the pet trainer; the *Abilities* tab shows where |
| no arrow, *Rank 6: not enough TP* | your pet is short of training points for a higher rank | nothing for now; this line is only in the tooltip of the ability |

You see it in these places:

- **pet frame:** one sign at the circle with your pet's level – the green arrow first, then the yellow plus, then the blue arrow (not with *Show current level* switched off);
- **tooltip of your pet:** one line per higher rank, and one for all new abilities together;
- **tooltip of the ability**, on the pet action bar and in the spellbook;
- **spellbook**, on your pet's page: an arrow at the icon and the text behind the rank.

![Pet frame with a green arrow at the level of a raptor, and the lines in its tooltip: Natural Armor rank 2 learnable in green, rank 3 of Bite, Great Stamina and Claw marked you lack it in blue (German client)](../images/higher-ranks.jpg)

![Pet page of the spellbook: a green arrow and rank 2 learnable at Natural Armor, blue arrows and you lack rank 3 at Great Stamina, Bite and Claw (German client)](../images/spellbook.jpg)

Without enough training points there is never an arrow. So a pet that has spent them all shows none.

Green names the highest rank you can teach right now, because your pet can skip ranks at no extra cost. Blue names the next rank you lack. Neither names a beast, so it spoils nothing in explorer mode.

**No blue arrow although you lack a rank?** Either your pet is short of training points, or the addon does not know your ranks yet: It only says *you lack it* once it knows what you have. Open *Beast Training* once with your pet. The other way round, a rank you just learned from the pet trainer can keep its blue arrow until you open *Beast Training* the next time.

**The sign at the pet frame goes away** once you have opened the *Training* tab or *Beast Training* with that pet, even if you taught it nothing – you may be saving points on purpose. It comes back when there is something new, that is a higher rank than last time or one you lacked and now have, and with every new level or loyalty level of your pet. The lines for higher ranks in the tooltip and the arrows in the spellbook stay.

**When your pet advances**, that is with every new level and loyalty level, a banner shows everything it could learn, with the same signs, and a chat line names it. Click the banner to open *Training*, right-click to close it. In combat it waits until the fight is over, and if there is nothing to show, there is no banner.

**Abilities neither of you has:** The banner, the chat line and the *Training* tab also show what your pet could learn with its level and training points if only you had it. Abilities taught by beasts get a blue arrow (*Rank 1: you lack it*), those from the pet trainer are named in one line, *From the pet trainer: Great Stamina, Natural Armor*. This starts once you have opened *Beast Training* with a pet of the same family, because that window only lists what this family can learn. Whatever your pet lacks the points or the level for is listed under *Abilities*.

![Banner at a new loyalty level of a cat: Bite and Great Stamina with a yellow plus, Cower and Claw with a blue arrow, and Natural Armor from the pet trainer (German client)](../images/banner.jpg)

**In the game's pet window** (character window, page of your pet) a line above the experience bar shows the free training points and how many abilities your pet can learn. Click it to open *Training*.

If you do not want the signs, switch off *Show what your pet can learn* in the settings; for the banner and the chat line it is *Announce what your pet can learn when it advances*.

## Pet frame

The addon adds two small things to the game's pet frame:

- your pet's **level** in a small circle at the bottom left,
- a slim **experience bar** below it. Hover over the bar for the exact numbers: level, experience and percent, and how much is left to the next level. At the highest level your pet can reach (your own level), the bar is full and the tooltip says *Max*.

![Pet frame: the pet's level in a circle and the experience bar below it; the tooltip shows level, experience, percent and how much is left to the next level (German client)](../images/petframe.jpg)

Both can be switched off in the settings, one by one or together (*Pet frame additions*). If another addon replaces the game's pet frame, nothing is shown.

## Settings

Game options → **AddOns → Forever Hunter Pets**, or the gear in the window.

![Settings page with the logo and all options, from explorer mode with the hunting feats to showing what your pet can learn and sharing via the channel, and the note where your finds are stored (German client)](../images/settings.jpg)

| Setting | Default | What it does |
| --- | --- | --- |
| Explorer mode | on (asked at first start) | explorer mode for this character; off = complete mode |
| – Show finds of my other characters | off | in explorer mode, also count what your other characters found, for the hunting feats as well (per character) |
| – Hunting feats | on | in explorer mode, the *Hunting feats* tab, its banner and your hunter rank (per character) |
| Minimap button | on | button at the minimap; Ctrl + drag to move it |
| Remember filters | on | keeps the filters of *Abilities*, *Training* and *Hunting feats* per character |
| Beast tooltips | on | the addon's lines in beast tooltips |
| – Empty line before / after | on / off | separates the lines from other addons |
| – Also show ranks you have | on | also lists ranks you have, and *teaches nothing* |
| Show uncertain data | off | what 2 other characters have reported (fewer than 3), marked **?** |
| Manual editing | off | tick or untick learned ranks by hand |
| Pet frame additions | on | level and experience bar at the game's pet frame |
| – Show current level | on | your pet's level in a circle at the pet frame; the signs for [what it can learn](#what-your-pet-can-learn) sit there too |
| – Show experience bar | on | experience bar below the pet frame, numbers on hover |
| Show what your pet can learn | on | signs and tooltip lines for higher ranks and new abilities, see [What your pet can learn](#what-your-pet-can-learn) |
| Announce what your pet can learn when it advances | on | banner and chat line at a new level or loyalty level |
| Share observations | on | share with and receive from other players |
| – Also share via the channel | on | join the channel `ForeverHunterPetsNet` to find other players of the addon (see [Sharing with other players](#sharing-with-other-players)) |

## Commands

| Command | Effect |
| --- | --- |
| `/fhp` | open or close the window |
| `/fhp area` | progress of the zone you are in, in the chat |
| `/fhp share` | sharing status: what was sent and received this session (tamings, sightings, spawn points, greetings), also per route (guild, group, raid, whisper), whether yelling works this session, what was stored or dropped and why, conversations (started, finished, open) and what they sent, and the last message from another player |
| `/fhp mode` | switch between explorer mode and complete mode; before complete mode it asks first |
| `/fhp start` | show the start view again and choose the mode there; closing it keeps the mode you have |
| `/fhp tour` | show the explorer mode tour again |
| `/fhp news` | show the *What's new* window for this version again |

Any other word after `/fhp` lists these commands in the chat. Instead of `/fhp` you can use a key: see [First start](#first-start).

## Questions and answers

**A beast is called *Unknown beast (#833)*.** The addon only knows its number. Target it or hover over it once – from any distance – and its name appears.

**I stood right next to beasts, but no new spawn point appeared.** Spawn points are kept once per beast and cell (about 60–100 m). Another beast of the same kind in the same area adds nothing new. The beast must also be targeted, hovered over or have a visible nameplate.

**My tamed beast "brought no ability".** Some beasts teach nothing. If you are sure it does: open *Beast Training* with that pet once, then the addon knows the ability.

**A beast shows no status in the tooltip.** Status is shown in explorer mode only, and only for beasts that live in this zone or that you tracked here.

**Where is my data?** In `WTF\Account\<account>\SavedVariables\Forever-Hunter-Pets.lua` (shared by your characters) and in each character's `SavedVariables` folder (mode, learning progress, filters, explorer finds, hunting feats). The account file also holds a short history of sharing over your last 30 sessions (counts only, no names) and the short codes of players who shared with you. For each player you shared with (at most 500), it keeps their short code and short checksums of what they already got from you – no names and no content; after 30 days a player is forgotten and gets everything again. Please don't post the file publicly.

**What if I delete these files or lose them?** They exist only on your computer; there is no copy anywhere else. Without the account file, the addon loses what it collected and what others shared with you; each character's finds come back when it logs in. Without a character's file, that character starts all over: mode, learning progress, finds and hunting feats. Nothing breaks, the addon simply starts fresh. So take the `WTF` folder along when you move to a new computer or reinstall the game.

If you want to delete the `WTF` folder, for example because the game has trouble starting, quit the game and make a copy of the folder first. To bring back only this addon's data afterwards, log in once with each of your characters, quit the game and copy every `Forever-Hunter-Pets.lua` from the copy to the same place in the new `WTF` folder. There is one in the account's `SavedVariables` folder and one in each character's. The addon's own folder in `Interface\AddOns` does not contain your finds, so a copy of that one does not help.

The game also keeps the previous version of every file next to it, as `Forever-Hunter-Pets.lua.bak`: quit the game, delete the damaged `.lua` file if there is one, and remove `.bak` from the name of the copy.
