--------------------------------------------------------------------------------------------------
-- groups.lua - what each bluGuide page lists.
-- Page and group layout from bluGuide by Anissa of Cerberus (BSD 3-Clause, see LICENSE).
-- Reworked for bluGuide 2 by Linktri.
--------------------------------------------------------------------------------------------------
local traits = require('res/traits')
local spellinfo = require('res/spellinfo')

local G = {}

G.PAGES = {'Traits', 'Utility', 'Damage', 'Procs', 'Presets'}

local TRAIT_ORDER = {
	'Dual Wield', 'Double/Triple Attack', 'Attack Bonus', 'Accuracy Bonus', 'Store TP', 'Skillchain Bonus',
	'Critical Attack Bonus', 'Magic Attack Bonus', 'Magic Accuracy Bonus', 'Fast Cast', 'Magic Burst Bonus',
	'Conserve MP', 'Auto Refresh', 'Clear Mind', 'Max MP Boost', 'Counter', 'Defense Bonus', 'Magic Defense Bonus',
	'Magic Evasion Bonus', 'Evasion Bonus', 'Inquartata', 'Auto Regen', 'Max HP Boost', 'Tenacity',
	'Resist Gravity', 'Resist Silence', 'Resist Sleep', 'Resist Slow', 'Gilfinder/TH', 'Beast Killer',
	'Lizard Killer', 'Undead Killer', 'Plantoid Killer', 'Rapid Shot', 'Zanshin',
}

local UTILITY = {
	'Cure', 'Erase', 'Haste', 'Attack Boost', 'Refresh', 'Accuracy Boost', 'Magic Attack Boost',
	'Blink', 'Defense Boost', 'Phalanx', 'Stoneskin', 'Spikes', 'Magic Defense Boost', 'Evasion Boost', 'Regen', 'Counter',
	'Sleep', 'Dispel', 'Defense Down', 'Evasion Down', 'Magic Defense Down',
	'Aspir', 'Drain', 'Poison', 'Stun', 'Terror',
	'Silence', 'Slow', 'Paralyze', 'Reduce TP', 'Plague',
	'Bind', 'Gravity', 'Petrify', 'Flash', 'Blind', 'Accuracy Down',
	'Bio', 'Doom', 'Frost', 'Burn', 'Drown', 'Vit Down', 'Int Down', 'Str Down', 'Dex Down',
}

local SKILLCHAINS = {
	'Gravitation', 'Fusion', 'Distortion', 'Fragmentation', 'Transfixion', 'Compression',
	'Reverberation', 'Induration', 'Impaction', 'Liquifaction', 'Detonation', 'Scission',
}

G.ELEMENTS = {[0] = 'Fire', 'Ice', 'Wind', 'Earth', 'Thunder', 'Water', 'Light', 'Dark', [15] = 'Physical'}

-- Spells that pass `filter` and that you can set at `level`, sorted by name.
local function collect(filter, label_fn, level)
	local list = {}
	for id, s in pairs(spellinfo) do
		if s.level <= level and filter(s) then
			list[#list + 1] = {id = id, label = label_fn and label_fn(s) or s.name, cost = s.cost}
		end
	end
	table.sort(list, function(a, b) return a.label < b.label end)
	return list
end

-- Every group on every page for a BLU of `level`. A group is {key, title, spells = {{id, label, cost, points}}, trait}.
-- Groups with no spells at this level are left out. So are traits you couldn't reach even with every spell set.
function G.build(level)
	local pages = {Traits = {}, Utility = {}, Damage = {}, Procs = {}}

	for _, name in ipairs(TRAIT_ORDER) do
		local tr = traits[name]
		if tr then
			local list, total = {}, 0
			for _, v in ipairs(tr.spells) do
				local s = spellinfo[v.id]
				if s and s.level <= level then
					list[#list + 1] = {id = v.id, label = v.name, cost = s.cost, points = v.points}
					total = total + v.points
				end
			end
			if total >= 8 then
				pages.Traits[#pages.Traits + 1] = {key = 'T:' .. tr.name, title = tr.name, trait = tr, spells = list}
			end
		end
	end

	local function add(page, key, title, list)
		if #list > 0 then pages[page][#pages[page] + 1] = {key = key, title = title, spells = list} end
	end

	for _, effect in ipairs(UTILITY) do
		add('Utility', 'U:' .. effect, effect, collect(function(s) return s.effect[effect] end, nil, level))
	end

	for _, sc in ipairs(SKILLCHAINS) do
		add('Damage', 'S:' .. sc, sc, collect(
			function(s) return s.SCA == sc or s.SCB == sc end,
			-- A spell listed under its second property shows its first one too: "Sinker Drill (Gra)".
			function(s) if s.SCB == sc then return s.name .. ' (' .. s.SCA:sub(1, 3) .. ')' end end,
			level))
	end
	for e = 0, 7 do
		add('Damage', 'N:' .. G.ELEMENTS[e], G.ELEMENTS[e] .. ' nukes', collect(function(s) return s.Nuke and s.element == e end, nil, level))
	end

	for e = 0, 7 do
		add('Procs', 'V:' .. G.ELEMENTS[e], 'Voidwatch - ' .. G.ELEMENTS[e], collect(function(s) return s.Voidwatch and s.element == e end, nil, level))
	end
	add('Procs', 'A:Abyssea', 'Abyssea', collect(function(s) return s.Abyssea end, nil, level))

	return pages
end

return G
