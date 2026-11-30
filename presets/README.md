# Presets
Every `.lua` file in this folder shows up in bluGuide's **Presets** tab, sorted by file name.
`//bg presets` reloads the folder and lists them; `//bg preset <name>` loads one.

The starter presets are the spell sets from **The Beast Within -- A Guide to Blue Mage** on FFXIAH.

## Making your own
Copy one of these files and edit it:

```lua
return {
    name = 'My Set',
    points = '70',                          -- optional note shown on hover
    description = 'What this set is for',   -- optional
    spells = {
        'Delta Thrust',
        'Barbed Crescent',
        {'Barrier Tusk', 'Magic Fruit', 'Occultation'},   -- a choice: the first one you've learned is used
        {'Glutinous Dart', skip_if_sub = {'NIN', 'DNC'}},  -- left out when your sub is NIN or DNC
    },
}
```

- Spell names can be the full name or the game's short name (`Nature's Meditation` or `Nat. Meditation`).
  Capitals, spaces and punctuation don't matter.
- **Order matters.** Loading takes spells from the top until you run out of slots or points, so put the
  spells you care about most first.
- Spells you haven't learned are skipped, and bluGuide tells you which ones.
- Loading keeps spells that are already set where they are and only changes the rest.
- Preset files can only describe a list of spells. They can't run commands or touch files, so shared presets
  are safe to drop in.
