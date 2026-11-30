--------------------------------------------------------------------------------------------------
-- model.lua - your Blue Magic set, limits and trait points.
-- Limit and trait rules from bluGuide by Anissa of Cerberus (BSD 3-Clause, see LICENSE).
-- Reworked for bluGuide 2 by Linktri.
--------------------------------------------------------------------------------------------------
local spellinfo = require('res/spellinfo')

local M = {
	is_blu = false, main = nil, sub = nil,
	limits = {slots = 0, points = 0, level = 0},
	gifts = 0,
	set = {},       -- slot -> spell id
	slot_of = {},   -- spell id -> slot
	used = {slots = 0, points = 0},
	learned = {},
}

-- Job point gifts add 8 trait points to traits you already have, except these.
local GIFT_EXEMPT = {
	['Double/Triple Attack'] = true,
	['Auto Refresh'] = true,
	['Gilfinder/TH'] = true,   -- was 'Gilfinder/Treasure Hunter', which never matched the trait's name
}

local function tier_slots(level) return math.min(20, math.floor((level + 9) / 10) * 2 + 4) end
local function tier_points(level) return math.floor((level + 9) / 10) * 5 + 5 end

-- Slot values the game uses for "empty".
local function is_empty(id) return id == nil or id == 0 or id == 512 end

local function recount()
	M.slot_of, M.used = {}, {slots = 0, points = 0}
	for slot, id in pairs(M.set) do
		M.slot_of[id] = slot
		M.used.slots = M.used.slots + 1
		M.used.points = M.used.points + (spellinfo[id] and spellinfo[id].cost or 0)
	end
end

-- Re-read everything from the game. Returns false if you're not BLU main or sub.
function M.refresh()
	local p = windower.ffxi.get_player()
	M.set, M.is_blu = {}, false
	if not p then recount() return false end
	M.main, M.sub = p.main_job, p.sub_job

	local level, slots, points, data = 0, 0, 0, nil
	if p.main_job == 'BLU' then
		level = p.main_job_level
		-- Fixed: used the sub job's level for BLU main below 71.
		slots, points = tier_slots(level), tier_points(level)
		if level >= 75 then
			points = points + ((p.merits and p.merits.assimilation) or 0)
			if level == 99 then
				local jp = p.job_points and p.job_points.blu
				points = points + ((jp and jp.blue_magic_point_bonus) or 0)
			end
		end
		data = windower.ffxi.get_mjob_data()
	elseif p.sub_job == 'BLU' then
		level = p.sub_job_level
		slots, points = tier_slots(level), tier_points(level)
		data = windower.ffxi.get_sjob_data()
	else
		M.limits = {slots = 0, points = 0, level = 0}
		M.gifts = 0
		recount()
		return false
	end

	-- Fixed: job point gifts only count on BLU main.
	local spent = p.main_job == 'BLU' and p.job_points and p.job_points.blu and p.job_points.blu.jp_spent or 0
	M.gifts = spent >= 1200 and 2 or (spent >= 100 and 1 or 0)

	M.is_blu = true
	M.limits = {slots = slots, points = points, level = level}
	M.learned = windower.ffxi.get_spells() or {}
	for slot, id in pairs(data and data.spells or {}) do
		if type(slot) == 'number' and slot >= 1 and slot <= 20 and not is_empty(id) then M.set[slot] = id end
	end
	recount()
	return true
end

function M.in_set(id) return M.slot_of[id] ~= nil end
function M.is_learned(id) return M.learned[id] and true or false end

-- Why a spell can't be added right now, or nil if it can.
function M.blocked(id)
	if M.in_set(id) then return nil end
	if not M.is_learned(id) then return 'not learned' end
	local s = spellinfo[id]
	if not s then return 'unknown spell' end
	if M.used.slots >= M.limits.slots then return 'no free slots' end
	if M.used.points + s.cost > M.limits.points then return 'not enough points' end
	return nil
end

-- Add or remove a spell. Updates the local copy at once so quick clicks don't pick the same slot twice.
-- Returns true if a request was sent to the game.
function M.toggle(id)
	local slot = M.slot_of[id]
	if slot then
		windower.ffxi.remove_blue_magic_spell(slot)
		M.set[slot] = nil
		recount()
		return true
	end
	if M.blocked(id) then return false end
	for i = 1, M.limits.slots do
		if M.set[i] == nil then
			windower.ffxi.set_blue_magic_spell(id, i)
			M.set[i] = id
			recount()
			return true
		end
	end
	return false
end

-- Trait points from the set (plus gifts), as the game counts them.
function M.trait_points(trait)
	local pts = 0
	for _, v in ipairs(trait.spells) do
		if M.slot_of[v.id] then pts = pts + v.points end
	end
	if pts >= 8 and not GIFT_EXEMPT[trait.name] then pts = pts + 8 * M.gifts end
	return pts
end

-- Which tiers of a trait you have: list of {value, lit}, lowest first.
function M.trait_tiers(trait)
	local pts, out = M.trait_points(trait), {}
	for v = 8, 48 do
		local value = trait.tiers[v]
		if value ~= nil then
			local lit
			if trait.name == 'Double/Triple Attack' then
				-- Double Attack needs exactly 8 or 12 points (or /WAR); Triple Attack needs 16 (or /THF).
				if v == 8 then lit = pts == 8 or pts == 12 or M.sub == 'WAR'
				else lit = pts >= 16 or M.sub == 'THF' end
			else
				lit = v <= pts or (trait.subs[M.sub] ~= nil and trait.subs[M.sub] >= v)
			end
			out[#out + 1] = {value = value, lit = lit}
		end
	end
	return out, pts
end

return M
