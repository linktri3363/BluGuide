-- From "The Beast Within -- A Guide to Blue Mage" (FFXIAH forum, spell sets section).
-- The guide lists 70 points, but these spells cost 75 at today's values. Spells load in this order until
-- you run out of points, so the flexible pick is last and Diffusion Ray is the first core spell to drop.
return {
	name = 'Advanced DD',
	book = 26,                  -- macro book MacroBuilder builds for this preset (//mb blu)
	book_title = 'BLU-Adv DD',
	points = '70 points + 100 JP gift',
	description = 'DW IV, TA, Store TP III; Acc, Crit and Skillchain Bonus II.',
	spells = {
		"Quad. Continuum",
		"Delta Thrust",
		"Barbed Crescent",
		"Empty Thrash",
		"Heavy Strike",
		"Thrashing Assault",
		"Sudden Lunge",
		"Glutinous Dart",
		"Sinker Drill",
		"Sweeping Gouge",
		"Paralyzing Triad",
		"Nat. Meditation",
		"Erratic Flutter",
		"Molting Plumage",
		"Blazing Bound",
		"Fantod",
		"Diffusion Ray",
		-- One flexible pick (the guide lists these as alternatives); the first one you've learned is used.
		{'Barrier Tusk', 'Magic Fruit', 'Occultation', 'Saline Coat', 'Battery Charge', 'Magic Barrier', 'Dream Flower'},
	},
}
