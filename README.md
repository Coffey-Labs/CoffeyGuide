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
  where they go and which way. Click for the arrow, shift-click to link, right-click to share
  or abandon. Drag it anywhere while the UI is unlocked.
- **Quest pins** on the world map and minimap: ! where the stop you're on picks up quests,
  ? where quests in your log are handed in (gold when ready), and a ring over each
  objective you still need. Mob tooltips name the quest objective a mob counts for.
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
- **Hardcore mode** for WoW Forever Hardcore characters (on by itself when the game reports
  Hardcore, or set it in Settings or with `/cguide hardcore on`): quests too risky to do alone
  are left out of the route, and the tracker warns before escorts, elites and quests more than
  a level above you. `/cguide hardcore diag` shows what the game reports.
- **Self-Found** (on by itself with the Self-Found buff, or `/cguide selffound on`): the Gear tab
  marks crafted picks that need a profession you don't have, and suggests an alternative you can
  get from quests, vendors, reputation or drops (with QuestieDB enabled, it looks up where each
  alternative comes from).
- **Optional automation** (off by default): fast loot, skipping the talk with flight masters,
  vendors and trainers, and the modern client's interact key.
- **Spawn dots** (with the QuestieDB addon enabled; Questie itself can stay off): a dot for
  every spawn of the mobs, objects and item drops your open objectives need, a shaded area over
  each group of them, and the nearest ones on the minimap. Click a dot for the arrow.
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
- **Talents**: two or three leveling builds per class, detected from the points you
  have spent, with the next talent highlighted in the talent window.
- **Spec guides** for all 27 specs.
- **Gear**: an upgrade score in item tooltips, a bag-upgrade popup, quest-reward
  advice, and level 20/30/40/50 and pre-raid best-in-slot lists. Only items your class
  can equip count as upgrades (no other classes' items, no untrained weapon types, no
  off-hand weapons without Dual Wield).
- **Professions**: a leveling guide for each profession you have learned.
- **Gold and extras**: gold-making tips, mounts, attunements and dungeon notes.
- Optional quality-of-life settings (auto accept, auto turn-in, sell gray items,
  auto repair). All are off by default; hold Shift to bypass them.
- A resizable guide window with search on every tab, settings grouped by topic (also
  under Options > AddOns), key bindings, adjustable tracker and text size, a class-color
  or gold accent, and a colorblind-friendly palette.

Coffey's Leveling Guide needs no other addons: the arrow, quest list and quest pins are its
own. With QuestieDB enabled it reads spawn locations from it at runtime (through QuestieDB's
public API; none of its data is copied into this addon) for spawn dots and exact mob tooltips.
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
| `/cguide pace` | Print quest XP left here, XP per hour and time to level |
| `/cguide sync` | Re-read completed quests |
| `/cguide reset` | Clear this character's guide progress (manual checkmarks and skips) |
| `/cguide resetpos` | Reset window positions |
| `/cguide talentdebug` | Print what the game's talent API returns, for bug reports |
| `/cguide support` | Show the link to our funding options |

`/coffeyguide` works as a longer alias for `/cguide`.

The minimap button and the addon compartment open the guide (left-click) or toggle
the tracker (right-click).

Key bindings are under Options > Keybindings > AddOns > Coffey's Leveling Guide: show
or hide the tracker, open the guide, check off the current objective, next and previous
step, waypoint, compact mode, and use the quest item.

## Development

`tools/harness.lua` loads the addon against a mock game API and runs the main flows:

    lua5.1 tools/harness.lua . Data Undead Scourge PALADIN Horde 12

Set `HISTORY=1` to start with class quests already completed. By default the mock
exposes the classic global talent functions; `TALENT_API` swaps them for `id`, `new`,
`tier` (how WoW Forever does it) or `traits`. `TALENT_LATE=1` keeps talent data empty until after login, as on a slow
client.

It also runs a progress-detection scenario: quests from a later zone in the log, the
jump and its undo, and a quest that should count as passed by. In zsh, quote-split the
arguments (`${=args}`) if you loop over several characters.

Hardcore tags live on plan rows: `hc = "skip"` leaves a row out for Hardcore characters,
`hc = "warn", hcWhy = "..."` warns about it, and `hcOnly = true` adds a row only for them. Rows are
hidden, never moved, so saved progress stays put. To find candidates, run the audit against a
local QuestieDB (needs python `cbor2`):

    lua5.1 tools/hardcore/dump_plans.lua . > plans.tsv
    python3 -I tools/hardcore/audit.py plans.tsv <QuestieDB addon dir> <out dir>

It writes a Markdown and CSV report of escorts, elite targets, rares and over-level quests. The
report is built from QuestieDB data, so keep it out of the repo.

Tracker theme art lives in `tools/themes/art.html` (the vector drawings and colors for every
look). `sh tools/themes/build.sh` turns it into `Art/Themes/*.tga` and `UI/ThemeData.lua`
(needs node, rsvg-convert and ImageMagick), and `lua5.1 tools/themes/test.lua` checks the
theme rules and that every texture is there.

`tools/validate_plans.lua` checks a quest-plan data file:

    lua5.1 tools/validate_plans.lua Data/plans_horde_10_26.lua h_tirisfal_late,h_silverpine

`media/` holds the project logo. It is not part of the release zip.

## Credits

Bundled libraries: LibStub, CallbackHandler-1.0, HereBeDragons-2.0, LibDataBroker-1.1
and LibDBIcon-1.0, each under its own license. Route, quest and gear data were compiled
from public WoW Forever guides and databases. Quest item and quest XP data
(`Data/questinfo.lua`) come from QuestieDB.

## Support the project

Coffey's Leveling Guide is free and will stay free. If it saves you time, you can help keep
Coffey Labs going through GitHub Sponsors or Liberapay. Our
[funding options](https://coffeylabs.org/support/) page lists both, along with what
the money pays for. In game, `/cguide support` shows the link.

## License

MIT. See [LICENSE](LICENSE). Copyright (c) 2026 Coffey Labs LLC.
