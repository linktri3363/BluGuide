--------------------------------------------------------------------------------------------------
-- presets.lua - load spell set presets from the presets folder and work out what to set.
-- By Linktri. MIT License.
--
-- A preset is a small Lua file in presets/ (see presets/README.md). Preset files run in an empty
-- sandbox: they can only describe a list of spells, not run commands or touch files.
--------------------------------------------------------------------------------------------------
local spellinfo = require('res/spellinfo')

local P = {}

-- Other spellings people use, mapped to the game's short names.
local ALIASES = {
	naturesmeditation = 'natmeditation',
	windsofpromyvion = 'windsofpromy',
	everyonesgrudge = 'evryonegrudge',
	tempestuousupheaval = 'temupheaval',
	quadruplecontinuum = 'quadcontinuum',
	quadrupedcontinuum = 'quadcontinuum',
	atramentouslibations = 'atralibations',
}

local function norm(s) return (s:lower():gsub('[^%w]', '')) end

local by_name
function P.resolve(name)
	if not by_name then
		by_name = {}
		for id, s in pairs(spellinfo) do by_name[norm(s.name)] = id end
	end
	local n = norm(name)
	return by_name[ALIASES[n] or n]
end

local function read(path)
	local f = io.open(path, 'r')
	if not f then return nil end
	local src = f:read('*a')
	f:close()
	return src
end

-- One preset file -> {name, description, file, points_note, entries = {{ids, names, skip_if_sub}}}, warnings
local function compile(file, src)
	local chunk, err = loadstring(src, '@' .. file)
	if not chunk then return nil, 'syntax error: ' .. tostring(err) end
	setfenv(chunk, {})
	local ok, t = pcall(chunk)
	if not ok then return nil, tostring(t) end
	if type(t) ~= 'table' or type(t.name) ~= 'string' or type(t.spells) ~= 'table' then
		return nil, 'needs at least name = "..." and spells = {...}'
	end
	local p = {name = t.name, description = type(t.description) == 'string' and t.description or '',
		book = tonumber(t.book) and math.floor(tonumber(t.book)) or nil,
		points_note = type(t.points) == 'string' and t.points or (type(t.points) == 'number' and tostring(t.points) or nil),
		file = file, entries = {}, warnings = {}}
	for k, e in ipairs(t.spells) do
		local names, skip = {}, nil
		if type(e) == 'string' then names = {e}
		elseif type(e) == 'table' then
			for _, n in ipairs(e) do if type(n) == 'string' then names[#names + 1] = n end end
			if type(e.skip_if_sub) == 'table' then
				skip = {}
				for _, j in ipairs(e.skip_if_sub) do skip[tostring(j):upper()] = true end
			end
		end
		local ids, known = {}, {}
		for _, n in ipairs(names) do
			local id = P.resolve(n)
			if id then ids[#ids + 1] = id; known[#known + 1] = spellinfo[id].name
			else p.warnings[#p.warnings + 1] = ('entry %d: unknown spell "%s"'):format(k, n) end
		end
		if #ids > 0 then p.entries[#p.entries + 1] = {ids = ids, names = known, skip_if_sub = skip} end
	end
	return p
end

local function load_dir(dir, user, list, errors)
	local ok, files = pcall(windower.get_dir, dir)
	if not ok or type(files) ~= 'table' then return end
	table.sort(files)
	for _, file in ipairs(files) do
		if file:lower():match('%.lua$') then
			local src = read(dir .. file)
			local p, err = src and compile(file, src)
			if p then
				p.user, p.path = user, dir .. file
				list[#list + 1] = p
			else errors[#errors + 1] = file .. ': ' .. tostring(err or 'could not read') end
		end
	end
end

-- Your saved presets (data/presets/, sorted by file name) first, then the built-in ones (presets/).
-- Returns list, errors.
function P.load_all()
	local list, errors = {}, {}
	load_dir(P.user_dir(), true, list, errors)
	load_dir(windower.addon_path .. 'presets/', false, list, errors)
	return list, errors
end

--------------------------------------------------------------------------------------------------
-- Your own presets: saved from your current set into data/presets/ (git ignores that folder).
--------------------------------------------------------------------------------------------------
function P.user_dir() return windower.addon_path .. 'data/presets/' end

local function lua_string(s) return "'" .. s:gsub('\\', '\\\\'):gsub("'", "\\'"):gsub('\n', ' ') .. "'" end

-- File name for a title: lowercase letters, digits and dashes.
local function file_for(title)
	local base = title:lower():gsub('[^%w]+', '-'):gsub('^%-+', ''):gsub('%-+$', '')
	if base == '' then base = 'preset' end
	return base:sub(1, 40) .. '.lua'
end

-- Save `ids` (spell ids, in slot order) as a preset called `title`. Replaces your preset with the
-- same title. Returns the file path, or nil and an error.
-- Your presets get macro books 31-38 (MacroBuilder builds them). First free one, or nil if all are taken.
P.USER_BOOKS = {31, 38}
function P.free_book(presets, existing)
	if existing and existing.book then return existing.book end
	local used = {}
	for _, p in ipairs(presets) do if p.book then used[p.book] = true end end
	for b = P.USER_BOOKS[1], P.USER_BOOKS[2] do if not used[b] then return b end end
	return nil
end

function P.save(title, ids, existing, book)
	title = title:match('^%s*(.-)%s*$')
	if title == '' then return nil, 'give it a title' end
	if #title > 40 then return nil, 'keep the title under 40 characters' end
	windower.create_dir(windower.addon_path .. 'data')
	windower.create_dir(P.user_dir())
	local path = existing and existing.path or (P.user_dir() .. file_for(title))
	local lines = {
		'-- Saved by bluGuide on ' .. os.date('%Y-%m-%d') .. '. Edit or delete it like any preset.',
		'return {',
		'\tname = ' .. lua_string(title) .. ',',
		'\tdescription = ' .. lua_string('Your preset, saved ' .. os.date('%Y-%m-%d') .. '.') .. ',',
		'\tspells = {',
	}
	if book then table.insert(lines, 4, '\tbook = ' .. book .. ',                  -- macro book MacroBuilder builds for this preset (//mb blu)') end
	for _, id in ipairs(ids) do lines[#lines + 1] = '\t\t' .. lua_string(spellinfo[id].name) .. ',' end
	lines[#lines + 1] = '\t},'
	lines[#lines + 1] = '}'
	local f, err = io.open(path, 'w')
	if not f then return nil, 'could not write ' .. path .. ': ' .. tostring(err) end
	f:write(table.concat(lines, '\n') .. '\n')
	f:close()
	return path
end

-- Give one of your presets a macro book by adding "book = N," to its file (after the name line).
-- For presets saved before macro books existed. Returns true, or nil and an error.
function P.set_book(preset, book)
	if not preset.user or not preset.path then return nil, 'not one of your presets' end
	local src = read(preset.path)
	if not src then return nil, 'could not read ' .. preset.path end
	if src:match('\n%s*book%s*=') then return nil, 'already has a book' end
	local new, n = src:gsub('(\n([ \t]*)name%s*=[^\n]*\n)', function(line, indent)
		return line .. indent .. 'book = ' .. book .. ',                  -- macro book MacroBuilder builds for this preset (//mb blu)\n'
	end, 1)
	if n == 0 then return nil, 'no name line found' end
	local f, err = io.open(preset.path, 'w')
	if not f then return nil, tostring(err) end
	f:write(new)
	f:close()
	preset.book = book
	return true
end

function P.delete(preset)
	if not preset.user then return nil, 'built-in presets can\'t be deleted here' end
	local ok, err = os.remove(preset.path)
	if not ok then return nil, tostring(err) end
	return true
end

-- The spell an entry uses for you right now: the first choice you've learned and can set.
local function pick(entry, M, taken)
	for _, id in ipairs(entry.ids) do
		local s = spellinfo[id]
		if not taken[id] and s.level <= M.limits.level and (M.is_learned(id) or M.in_set(id)) then return id end
	end
end

-- What loading `preset` would set, given your limits. Spells are taken in the preset's order
-- until slots or points run out. Returns ids, report = {missing, no_room, skipped, cost}.
function P.plan(preset, M)
	local ids, taken = {}, {}
	local report = {missing = {}, no_room = {}, skipped = {}, cost = 0, full_cost = 0}
	local slots, points = 0, 0
	for _, e in ipairs(preset.entries) do
		report.full_cost = report.full_cost + spellinfo[e.ids[1]].cost
		if e.skip_if_sub and e.skip_if_sub[M.sub or ''] then
			report.skipped[#report.skipped + 1] = e.names[1]
		else
			local id = pick(e, M, taken)
			if not id then
				report.missing[#report.missing + 1] = table.concat(e.names, ' / ')
			else
				local cost = spellinfo[id].cost
				if slots + 1 > M.limits.slots or points + cost > M.limits.points then
					report.no_room[#report.no_room + 1] = spellinfo[id].name
				else
					ids[#ids + 1], taken[id] = id, true
					slots, points = slots + 1, points + cost
				end
			end
		end
	end
	report.cost = points
	return ids, report
end

-- Is the preset exactly what's set now?
function P.is_loaded(preset, M)
	local ids = P.plan(preset, M)
	if #ids ~= M.used.slots then return false end
	for _, id in ipairs(ids) do if not M.in_set(id) then return false end end
	return true
end

return P
