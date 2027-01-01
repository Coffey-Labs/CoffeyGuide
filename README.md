# Coffey's Leveling Guide

A free, standalone leveling and gear guide for **World of Warcraft: Forever**, by
[Coffey Labs LLC](https://coffeylabs.org).

It works out your race, class, spec and professions on its own, then shows the next
thing to do: the zone route from 1 to 60 for both factions and every race, including
Skyborne, with quest-by-quest steps for every zone.

Formerly named ForeverGuide. It was renamed in 3.0.0 because another WoW Forever addon already
uses that name and the `/fg` command.

## Features

- **Route 1-60** for Horde and Alliance, every starting zone including the Skyborne
  start on Zephras Isle, with dungeon steps, class quests and class mounts.
- **Quest-by-quest plans** for every zone on the route: accept, kill, collect and
  turn-in steps with map waypoints, checked against your quest log and
  completed-quest history.
- Riverglades, Shen'dralas and Mount Hyjal have no published routes yet, so their
  steps follow the quest chains and quest-giver locations, and some objectives there
  have no waypoint. If a step looks wrong, skip it and open an issue.
- **Direction arrow** in your tracker theme's colors: it shines when you face the target,
  shows the distance and time to get there, and says when you've arrived. It docks beside
  the tracker or floats (right-click it). `/way x y [note]` points it anywhere.
- **Quest list** in its own see-through window on the right, where the game's list sits (or
  docked under the tracker): the quests in your log by zone with live counts; ready ones say
  where they go and which way. Click for the arrow, shift-click to link, right-click to share,
  abandon, or hide a quest from the list (it stays on the map). Drag it anywhere while the UI
  is unlocked.
- **Quest pins** on the world map and minimap: ! where the stop you're on picks up quests,
  ? where quests in your log are handed in (gold when ready), and a ring over each
  objective you still need. An NPC with several of your quests gets one pin that lists them all.
  Mob tooltips name the quest objective a mob counts for.
- **Your route on the world map**: a dotted line from you through the next stops, numbered.
- **Closest first** (off by default): does the objectives between two trips in the shortest round
  from where you stand, instead of the plan's order, which is worked out for XP. `/cguide closest`
  switches it.
- **Also in this area**: under the current objective, the other quests in your log that are done
  in the same place.
- **New spell ranks on your action bars**: when you learn a new rank, buttons that had your
  best rank move up to it after combat. Buttons kept on a lower rank on purpose stay put.
- **New spells on your action bars**: a spell you didn't have goes on the first empty button of
  the bar you see (then any extra bars you have shown), unless it's already on a bar. A card shows
  it and the button glows until you first cast it.
- **Trainer helper**: "Train recommended" buys new spells and new ranks of the spells on your bars,
  and leaves ranks of spells you never press for later. "Train all" is there too.
- **Quest marks on nameplates**: mobs that count for a quest in your log show a mark and how many
  you still need.
- **Bags and repairs**: the tracker says when your bags are nearly full or your gear is worn out,
  with the nearest vendor or repair NPC. `/cguide vendor | repair | inn | trainer | flight` points
  the arrow at the nearest one (needs QuestieDB).
- **Turn-in XP on the XP bar**: a gold band for the XP your ready quests will give.
- **Upgrade arrows on bag items**, in the game's bags and in Bagnon.
- **Learn button** on the tracker for the next talent in the plan.
- **Optional automation** (off by default): fast loot, skipping the talk with flight masters,
  vendors, trainers and bankers, and the modern client's interact key.
- **Hide the game's own quest icons** on the world map (off by default), so nothing shows twice.
- **Spawn dots** (optional, with the QuestieDB addon; Questie itself can stay off): a dot for
  every spawn of the mobs, objects and item drops your open objectives need, a shaded area over
  each group of them, and the nearest ones on the minimap. Click a dot for the arrow. Mob
  tooltips can show drop chances too (off by default; mostly Classic numbers).
- **Attunements and keys**: Onyxia's Lair for both factions, the Scholomance Skeleton Key,
  the City of Dalaran sewer key, the Shadowforge Key and the Seal of Ascension, step by step.
  Steps that fit your leveling (the Onyxia letters in the Burning Steppes, Skeletal Fragments
  in Eastern Plaguelands, the Dalaran key in Hillsbrad) are called out in the tracker when
  the route gets there, and dungeon steps list what to do inside.
- **Tracker** that answers "what do I do now?": a NOW card with the objective, its live
  count, Done and Show on map, then the next two objectives, one heads-up at a time
  (a jump offer, a talent point, a class quest left open) and where you go after this
  zone. When a quest is ready and its turn-in NPC is within 100 yards, it goes first
  while you're passing. A turn-in for a finished quest reads READY TO TURN IN with the
  distance and direction to the NPC (and the zone, if it's elsewhere), and a finished
  quest that this stop doesn't hand in gets a heads-up with where it goes. Compact mode
  is just the next action, with a checkbox.
- **Tracker themes**: the tracker wears art for your class and talent tree, 37 looks in
  all: a look for each class before level 10 and one for every tree, each with its own
  emblem, corners, top ornament and drifting particles (Protection Paladins get an
  Alliance and a Horde version). Automatic follows the tree you've put the most points
  in, or pick any look for the character; motion can be calmed or turned off, and the
  Simple and Plain styles are still there. It fades in combat, goes compact in dungeons
  and hides in raids and battlegrounds (all optional).
- **Painted frames**: once you have a talent tree, the tracker and the guide's windows wear a
  frame painted for it: 28 in all, one per tree, with Alliance and Horde versions for Protection
  Paladins. The direction arrow is painted to match. Before level 10 the edge and the arrow stay
  simple, unless you pick one of your class's trees as your theme. Settings > Tracker look >
  Frames switches them off.
- **Quest item button**: when the objective needs an item you carry (seeds to plant, a
  kit to use), a button for it sits on the NOW card, with its own key binding.
- **Elite and group quests** are tagged on the tracker; when you're on your own, Skip
  drops the whole quest from the plan.
- **Quest log help**: the Quest Log tab lists quests the route won't turn in and grey ones,
  with Abandon, and the tracker warns when the next stops would overflow your log.
- **Pace**: quest XP left in the zone, XP per hour and time to your next level.
- **Dungeon prep**: when a dungeon fits your level, the tracker says which of its quests
  to pick up first; the Dungeons tab shows each dungeon's quests.
- **Hearthstone cooldown** on "Hearth to" steps.
- **Party sync**: party members who use the guide see where each other are on the route and
  which upcoming quests someone already has; share a quest from the tracker's menu.
- **Flight times** on the flight map and a countdown while you fly, learned from your own
  flights and estimated (~) for routes you haven't flown.
- **Picks up where you are.** It reads your completed quests, quest log and current zone.
  Quests you walked past no longer hold up a zone's checklist. If your quest log shows
  you're further along than the route thinks, the tracker offers to jump there; earlier
  steps are marked skipped, and Undo puts them back. Class quests and mounts you've
  outleveled stop blocking the route but stay listed as "still open".
- A **welcome panel** on each new character sums up what was detected and lets you pick
  a layout and the automation you want.
- **Talents**: three or four leveling builds per class, at least one for every talent tree,
  detected from the points you have spent, with the next talent highlighted in the talent window.
- **Your own spec profiles**: export any plan, or the talents you have, as plain text; edit it,
  keep it in a file, share it, and import the ones others send you ([below](#spec-profiles)).
- **Spec guides** for all 27 specs.
- **Gear**: an upgrade score in item tooltips, a bag-upgrade popup, quest-reward
  advice, and level 20/30/40/50 and pre-raid best-in-slot lists. Only items your class
  can equip count as upgrades (no other classes' items, no untrained weapon types, no
  off-hand weapons without Dual Wield). Advice follows the talent tree with the most
  points; **Your spec** in Settings picks another.
- **Professions**: a leveling guide for each profession you have learned.
- **Gold and extras**: gold-making tips, mounts, attunements and dungeon notes.
- Optional quality-of-life settings (auto accept, auto turn-in, sell gray items,
  auto repair). All are off by default; hold Shift to bypass them. Auto accept leaves escort
  quests to you, since they start as soon as you accept.
- A resizable guide window with search on every tab, settings grouped by topic (also
  under Options > AddOns), key bindings, adjustable tracker and text size, a class-color
  or gold accent, and a colorblind-friendly palette.

Coffey's Leveling Guide needs no other addons: the arrow, quest list and quest pins are its
own. QuestieDB is optional: with it enabled, the guide reads spawn locations, quest turn-ins and
drop chances from it at runtime (through QuestieDB's public API; none of its data is copied into
this addon) for spawn dots, exact mob tooltips and the way to quests that aren't on the route.
When Questie is installed it adds turn-in and pickup locations for quests that aren't on the
guide's route; ForeverDungeonJournal adds dungeon notes. It never changes their
settings or frames.

## Install

Download `CoffeyGuide-<version>.zip` from
[Releases](https://git.coffeylabs.org/coffey-labs/CoffeyGuide/releases) and unzip it into
`World of Warcraft/_forever_/Interface/AddOns/`, so the addon ends up in
`AddOns/CoffeyGuide`. Then restart the game or type `/reload`.

Cloning this repository straight into `AddOns/` works too.

## Commands

| Command | Does |
|---|---|
| `/cguide` | Show or hide the tracker |
| `/cguide guide` | Open the full guide window |
| `/cguide quests` | Open the quest log tab |
| `/cguide talents`, `/cguide spec`, `/cguide gear`, `/cguide prof` | Open those tabs |
| `/cguide gold`, `/cguide dungeons`, `/cguide settings` | Open those tabs |
| `/cguide next`, `/cguide prev` | Move between route steps |
| `/cguide check` | Check off the current objective |
| `/cguide compact` | Switch the tracker between compact and full |
| `/cguide lock`, `/cguide unlock` | Lock the tracker, arrow, quest list and popups in place (also in the tracker's ⋯ menu) |
| `/cguide welcome` | Show the welcome panel again |
| `/cguide wp` | Point the arrow at the current objective |
| `/way [zone] x y [note]` | Point the arrow anywhere (`/cguide way ...` if another addon owns `/way`); `/way clear` |
| `/cguide list` | Show or hide the quest list |
| `/cguide closest` | Closest objectives first, or back to the plan's order |
| `/cguide pace` | Print quest XP left here, XP per hour and time to level |
| `/cguide sync` | Re-read completed quests |
| `/cguide reset` | Clear this character's guide progress (manual checkmarks and skips) |
| `/cguide resetpos` | Reset window positions |
| `/cguide import`, `/cguide export` | Bring in a spec profile, or write out the plan you follow |
| `/cguide talentdebug` | Print what the game's talent API returns, for bug reports |
| `/cguide support` | Show the link to our funding options |

`/coffeyguide` works as a longer alias for `/cguide`.

The minimap button and the addon compartment open the guide (left-click) or toggle
the tracker (right-click).

Key bindings are under Options > Keybindings > AddOns > Coffey's Leveling Guide: show
or hide the tracker, open the guide, check off the current objective, next and previous
step, waypoint, compact mode, and use the quest item.

## Spec profiles

A spec profile is a talent plan as plain text, so it can live in a `.txt` file, a forum post or a
chat message. The Talents & Spec tab has the buttons:

- **Export this plan** writes out the plan you follow, and **Export my talents** the talents you
  have now. Press Ctrl+C and paste the text into a file.
- **Import spec** takes the text back: open the file, copy everything, and paste it with Ctrl+V.
  (Add-ons can't open files while the game runs, which is why it goes through copy and paste.)
- You can change the text in the same window. The line under it says what to fix, or that it's ready;
  **Save and use** keeps it for every character of that class on your account.

A saved spec works like the built-in plans: the tracker, talent window, Learn button, level-up popup
and gear advice follow it. A complete file:

    CoffeyGuide spec 1
    Class: Mage
    Name: Fire starter
    Author: you
    10-14: Accelerant
    15: Precision
    16-20: Incineration
    21: Pyroblast

Each line is a level, or a run of levels, and the talent to take: one rank per level, from 10 on, for
as many levels as you've planned. `Tree`, `Role`, `Summary`, `Author` and `Source` are optional, and
lines starting with `#` are comments. For a plan with a respec, add `Respec at: 40` and everything you
take there: `Respec: Ice Barrier 1, Shatter 3, ...`. The import checks talent names, ranks, points per
row and required talents, so a plan the game wouldn't allow is refused with the reason.

## Development

`tools/harness.lua` loads the addon against a mock game API and runs the main flows:

    lua5.1 tools/harness.lua . Data Undead Scourge PALADIN Horde 12

Set `HISTORY=1` to start with class quests already completed. By default the mock
exposes the classic global talent functions; `TALENT_API` swaps them for `id`, `new`,
`tier`, `traits` or `forever` (what the live WoW Forever client returns: one flat list, no points
per tree). `TALENT_LATE=1` keeps talent data empty until after login, as on a slow client.

`SPEC_FILE=my-spec.txt` also imports that spec profile (run it with the spec's class).

It also runs a progress-detection scenario: quests from a later zone in the log, the
jump and its undo, and a quest that should count as passed by. In zsh, quote-split the
arguments (`${=args}`) if you loop over several characters.

Tracker theme art lives in `tools/themes/art.html` (the vector drawings and colors for every
look). `sh tools/themes/build.sh` turns it into `Art/Themes/*.tga` and `UI/ThemeData.lua`
(needs node, rsvg-convert and ImageMagick), and `lua5.1 tools/themes/test.lua` checks the
theme rules and that every texture is there.

The painted window frames are drawn by the Python files in `tools/frames`, one per look, and the
arrows by `arrows.py` beside them. `python3 tools/frames/build.py` renders them and writes
`Art/Frames/*.blp` (needs numpy, Pillow, rsvg-convert and ImageMagick; name a look, like
`mage_2`, to build just that one), and `lua5.1 tools/frames/test.lua` checks the textures and that
the pieces meet at every window size.

`tools/validate_plans.lua` checks a quest-plan data file:

    lua5.1 tools/validate_plans.lua Data/plans_horde_10_26.lua h_tirisfal_late,h_silverpine

`media/` holds the project logo. It is not part of the release zip.

## Credits

Bundled libraries: LibStub, CallbackHandler-1.0, HereBeDragons-2.0, LibDataBroker-1.1
and LibDBIcon-1.0, each under its own license. Route, quest and gear data were compiled
from public WoW Forever guides and databases. Quest item and quest XP data
(`Data/questinfo.lua`) come from QuestieDB. The talent trees
(`Data/talenttrees.lua`) come from wowforevertalents.com.

## Support the project

Coffey's Leveling Guide is free and will stay free. If it saves you time, you can help keep
Coffey Labs going through GitHub Sponsors or Liberapay. Our
[funding options](https://coffeylabs.org/support/) page lists both, along with what
the money pays for. In game, `/cguide support` shows the link.

## License

MIT. See [LICENSE](LICENSE). Copyright (c) 2026 Coffey Labs LLC.
