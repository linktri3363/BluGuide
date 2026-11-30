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
- **Left:** your current set, with slots and points used. Click a spell to remove it.
- **Right:** four tabs.
  - **Traits:** every trait you can reach, with your trait points and its tiers (green = you have it).
  - **Utility:** spells by effect (Haste, Refresh, Slow, Stun...).
  - **Damage:** spells by skillchain property and by nuke element.
  - **Procs:** Voidwatch elements and Abyssea.
- **Click a header** to open or close it. **Right-click a header** to open or close every group on that page.
  Groups start closed, and the ones you open stay open next time.
- **Click a spell** to add it to your set or remove it. Green = in your set, white = you can add it,
  red = not enough slots or points, grey = not learned.
- **Hover** anything for details at the bottom: level, cost, element, skillchain, effects, or a trait's
  points, gifts and next tier.
- **Scroll** the list. Drag the title bar to move the window. **[Learned]** hides spells you haven't learned.
  **[?]** hides the help. **[X]** closes the window (the addon stays loaded).

## Commands (`//bg` or `//bluguide`)
| Command | What it does |
|---|---|
| *(none)* | Open or close the window |
| `show` / `hide` | Open or close the window |
| `tab <name>` | Traits, Utility, Damage or Procs |
| `expand` / `collapse` | Open or close every group on the current page |
| `learned` | Show only spells you've learned (toggle) |
| `auto` | Open automatically when you change to BLU (toggle, on by default) |
| `refresh` | Re-read your set from the game |
| `reset` | Move the window back to the top-left |
| `help toggle` | Turn the on-screen help on or off |

Settings (position, font, size, tab, open groups) are saved in `data/settings.xml`.

## Fixed from the original
- Loading no longer re-sends your whole set to the game.
- BLU main below level 71 now gets the right number of slots (it used your sub job's level).
- Job point gifts no longer count when BLU is your sub job.
- Gilfinder/TH no longer gets gift points (a name mismatch let it through).
- Clicking two spells quickly no longer tries to put them in the same slot.
- Empty slots reported by the game are handled correctly.
- Changing jobs no longer reloads or unloads the addon; the window just closes or opens.
