-- From "The Beast Within -- A Guide to Blue Mage" (FFXIAH forum, spell sets section).
return {
	name = 'AoE',
	book = 29,                  -- macro book MacroBuilder builds for this preset (//mb blu)
	book_title = 'BLU-AoE',
	points = '59 points',
	description = 'Cleaving: AoE nukes plus defense. Swap nukes for weaknesses.',
	spells = {
		-- Only for subs without their own Dual Wield, so they're skipped on /NIN and /DNC.
		{'Delta Thrust', skip_if_sub = {'NIN', 'DNC'}},
		{'Barbed Crescent', skip_if_sub = {'NIN', 'DNC'}},
		"Glutinous Dart",
		"Spectral Floe",
		"Subduction",
		"Entomb",
		"Tenebral Crush",
		"Cocoon",
		"Barrier Tusk",
		"Occultation",
		"Diamondhide",
		"Dream Flower",
		"Magic Fruit",
		"Magic Hammer",
		"Battery Charge",
	},
}
