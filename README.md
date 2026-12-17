# bluGuide 2
Pick Blue Magic spells by trait, effect, skillchain or proc, in one compact window.

A rework of [bluGuide](https://github.com/Windower/Lua/tree/dev/addons/bluguide) by Anissa of Cerberus,
by Linktri. Same look and controls as [MacroBuilder](https://github.com/linktri3363/MacroBuilder).

## Install
You need [Windower 4](https://www.windower.net/).

**Option A: download a zip**
1. Click the green **Code** button, then **Download ZIP**, and extract it.
2. Rename the folder to **`bluguide`**.
3. Move it into your Windower `addons` folder. If you already have the old bluGuide there, replace it.

**Option B: git / GitHub Desktop**
Clone this repo into `Windower\addons\bluguide`.

**Then, in game:** `//lua load bluguide`. The window opens if you're BLU main or sub.

## Using it
- **Opening it:** `//bg`, or click the gold **BLU** One-Touch Button (bottom-left, in the row with the Hub, EB2, SB, Trust and DI buttons). Drag it anywhere; drop it near another of those buttons and it snaps flush beside, above or below it. **[Btn]** in the title bar turns it on or off.
- **Left:** your current set, with slots and points used. Click a spell to remove it.
  Under it, **Job traits** lists the traits the set gives you: strength (the highest tier reached) and
  the trait points behind it, or "sub" if it comes from your subjob. Hover for details; click to jump to it
  on the Traits tab.
- **Right:** four tabs.
  - **Traits:** every trait you can reach, with your trait points and its tiers (green = you have it).
  - **Utility:** spells by effect (Haste, Refresh, Slow, Stun...).
  - **Damage:** spells by skillchain property and by nuke element.
  - **Procs:** Voidwatch elements and Abyssea.
  - **Presets:** ready-made spell sets. Open one to see its spells, then click **> Load this preset**.
- **Click a header** to open or close it. **[+ All]** / **[- All]** in the title bar (or right-click any
  header) open or close every group on the tab. Groups start open; the ones you close stay closed next time.
- **Click a spell** to add it to your set or remove it. Green = in your set, white = you can add it,
  dim blue = not enough slots or points right now, grey = not learned.
- **Hover** anything for details at the bottom: level, cost, element, skillchain, effects, or a trait's
  points, gifts and next tier.
- **Scroll** the list. Drag the title bar to move the window. **[Learned]** (title bar) hides spells you haven't learned.
  **[?]** hides the help. **[X]** closes the window (the addon stays loaded).

## Commands (`//bg` or `//bluguide`)
| Command | What it does |
|---|---|
| *(none)* | Open or close the window |
| `show` / `hide` | Open or close the window |
| `button [on\|off\|reset]` | The gold BLU One-Touch Button: turn it on/off, or put it back at its starting spot |
| `tab <name>` | Traits, Utility, Damage, Procs or Presets |
| `presets` | List presets (reloads the `presets` folder) |
| `preset <name>` | Load a preset |
| `save <title>` | Save your current set as a preset |
| `delete <title>` | Delete one of your presets |
| `books` | Switch macro book when a preset loads (toggle, off by default: the window opens only when you ask) |
| `timer` | Blue Magic lockout countdown after a spell change (toggle, off by default: the window opens only when you ask) |
| `timer move` | Show the timer for a minute so you can drag it into place (`timer reset` puts it back) |
| `expand` / `collapse` | Open or close every group on the current page |
| `learned` | Show only spells you've learned (toggle) |
| `auto` | Open automatically when you change to BLU (toggle, off by default: the window opens only when you ask) |
| `refresh` | Re-read your set from the game |
| `reset` | Move the window back to the top-left |
| `columns <1-4>` | List columns side by side (default 4) |
| `rows <20-60>` | Rows per column (default 35) |
| `opacity <0.2-1>` | Window background opacity (default 0.7; text stays solid) |
| `help toggle` | Turn the on-screen help on or off |

## Presets
The starter presets are the spell sets from **The Beast Within -- A Guide to Blue Mage** on FFXIAH:
Basic DD, Intermediate DD, Advanced DD, Zahak Reborn, Dynamis, AoE and Omen AoE.

Loading a preset:
- Takes spells in the preset's order until you run out of slots or points, and tells you what didn't fit.
- Skips spells you haven't learned and lists them. Where the guide gives a choice of spells, the first one
  you've learned is used.
- Keeps spells that are already set and only changes the rest, one change every 0.65 seconds
  (the same pace as AzureSets).

**Advanced DD** costs 75 points at today's spell costs, more than the 70 the guide lists. With 70 points it
loads everything except its last two spells (Diffusion Ray and the flexible pick).

### Lockout timer
Changing your spells stops you casting Blue Magic for a minute. bluGuide shows a countdown
("Blue Magic in 0:42", then "Blue Magic ready") in EnemyBar2's text style with no background, whether the
change came from bluGuide, the game's menu or another addon. Drag it anywhere; it remembers where. Each change
restarts the minute.

### Macro books
Each preset has its own macro book (built-in presets: books 24-30; presets you save: the next free book from
31 to 38). [MacroBuilder](https://github.com/linktri3363/MacroBuilder) builds them with `//mb blu all`, and
saving a preset asks it to build that preset's book. Copy the exported books in at your next logout.

When you load a preset, bluGuide switches to its macro book (set 1) by sending the game's own `/macro book`
and `/macro set` commands, with no Windower command inside any macro. `//bg books` turns the switching off or on.

### Your own presets
Set the spells you want, open the **Presets** tab and click **+ Save current set as a preset** at the top.
Type a title right in the window and press **Enter** (Esc cancels; while the title box is open your keys go
to it, not the game). Or type `//bg save <title>`.

Your presets are listed first, marked with a gold `*`. Open one to **Load** it, **Update** it with your
current set, or **Delete** it (click twice). Saving with the title of one of your presets replaces it.
They're stored in `data/presets/`, which updates never touch.

You can also write presets by hand. See [presets/README.md](presets/README.md).

The list fills four columns side by side (140 rows at once), flowing down the first column and on into the
next. `columns`, `rows` and `opacity` change the size and see-through-ness of the window.

Settings (position, font, size, tab, open groups) are saved in `data/settings.xml`.

## Fixed from the original
- Loading no longer re-sends your whole set to the game.
- BLU main below level 71 now gets the right number of slots (it used your sub job's level).
- Job point gifts no longer count when BLU is your sub job.
- Gilfinder/TH no longer gets gift points (a name mismatch let it through).
- Clicking two spells quickly no longer tries to put them in the same slot.
- Empty slots (which the game reports as spell 512) no longer break loading.
- Changing jobs no longer reloads or unloads the addon; the window just closes or opens.

## Tests
`linkui.lua` is a copy of the shared LinkUI window toolkit (also used by MacroBuilder, AutoControl and Forge).
Its version is at the top of the file.

`pip install lupa`, then from this folder: `python tests/run.py tests/ui_smoke.lua`
