--------------------------------------------------------------------------------------------------
-- ui.lua - bluGuide's window. Same look and controls as MacroBuilder.
-- By Linktri. MIT License (original bluGuide by Anissa of Cerberus, BSD 3-Clause; see LICENSE).
--
-- Left: your current set. Click a spell there to remove it.
-- Right: Traits / Utility / Damage / Procs. Click a header to open or close it, right-click a header
-- to open or close every group on the page. Click a spell to add or remove it. Scroll the list.
--------------------------------------------------------------------------------------------------
local texts  = require('texts')
local images = require('images')
local G = require('groups')
local M = require('model')
local spellinfo = require('res/spellinfo')
local PR = require('presets')

local UI = {}

-- Layout (pixels, relative to the window's top-left corner)
local PAD, GAP = 8, 4
local ROW_H = 22                 -- title bar, tabs, detail strip
local LINE_H = 16                -- list rows
local SET_W = 214
local COL_W = 312                -- one list column (41 characters at size 10)
local BAR_W = 6                  -- scroll bar
local Y_TITLE, Y_TABS, Y_BODY = 0, 26, 52
local DETAIL_H = 68             -- four lines
local HELP_H = 70
local SCROLL_STEP = 3

-- Sized from settings (columns, rows) by layout().
local COLS, BODY_ROWS, VISIBLE, LIST_W, W, X_LIST, Y_DETAIL, Y_HELP, OPACITY

local function layout(settings)
	COLS = math.max(1, math.min(4, math.floor(tonumber(settings.columns) or 3)))
	BODY_ROWS = math.max(20, math.min(60, math.floor(tonumber(settings.rows) or 32)))
	VISIBLE = COLS * BODY_ROWS
	LIST_W = COLS * COL_W + (COLS - 1) * GAP + GAP + BAR_W
	X_LIST = PAD + SET_W + PAD
	W = X_LIST + LIST_W + PAD
	Y_DETAIL = Y_BODY + BODY_ROWS * LINE_H + GAP
	Y_HELP = Y_DETAIL + DETAIL_H + GAP
	OPACITY = math.max(0.2, math.min(1, tonumber(settings.opacity) or 0.7))
end

-- Box opacity (0.2-1, default 0.7). Text stays fully opaque.
local function alpha(a) return math.floor(a * (OPACITY or 0.7) + 0.5) end

local C = {
	window = {225, 16, 20, 28},
	bar    = {255, 34, 42, 60},
	button = {255, 46, 56, 78},
	hover  = {255, 72, 88, 120},
	active = {255, 74, 96, 140},
	slot   = {255, 28, 34, 46},
	filled = {255, 40, 52, 72},
	header = {255, 38, 48, 66},
	entry  = {255, 30, 37, 50},
	track  = {255, 26, 32, 44},
	thumb  = {255, 80, 96, 128},
	help   = {230, 26, 32, 44},
}

local WHITE, DIM, GOLD = '\\cs(235,235,235)', '\\cs(150,160,180)', '\\cs(255,210,110)'
local GREEN, RED, GREY = '\\cs(110,255,110)', '\\cs(255,110,110)', '\\cs(120,124,132)'
local GREY_TIER = '\\cs(110,116,128)'
local FADED = '\\cs(78,98,138)'    -- spells that won't fit right now: muted blue, easy to skip over
local HEAD = '\\cs(120,195,255)'   -- group headers: bold sky blue, so categories stand out from spells

-- Spell colors in your set, by element.
local ELEMENT_COLOR = {
	[0] = '\\cs(255,90,90)', '\\cs(180,180,255)', '\\cs(90,255,90)', '\\cs(255,255,90)',
	'\\cs(255,90,255)', '\\cs(120,140,255)', '\\cs(235,235,255)', '\\cs(180,180,180)', [15] = '\\cs(220,140,60)',
}

local ctx                -- {settings, msg}
local widgets, by_id = {}, {}
local state = {open = false, hovered = nil, hovered_kind = nil, drag = nil, pressed = false, rows = {}, scroll = {}}
local pages = nil        -- from G.build, per level
local presets = {}       -- from PR.load_all
local built_level = nil

--------------------------------------------------------------------------------------------------
-- Widgets (same approach as MacroBuilder: an image box plus an optional text label)
--------------------------------------------------------------------------------------------------
local function origin() return ctx.settings.pos.x, ctx.settings.pos.y end

local function text_settings(x, y)
	return {
		pos = {x = x, y = y},
		bg = {visible = false},
		flags = {draggable = false},
		text = {font = ctx.settings.font, size = ctx.settings.font_size, red = 235, green = 235, blue = 235,
			stroke = {width = 1, alpha = 160, red = 0, green = 0, blue = 0}},
	}
end

local function add(id, x, y, w, h, opts)
	opts = opts or {}
	local ox, oy = origin()
	local wdg = {id = id, x = x, y = y, w = w, h = h, color = opts.color or C.button, on_click = opts.on_click,
		on_right = opts.on_right, visible = opts.visible, text_dy = opts.text_dy or 3, kind = opts.kind, data = opts.data}
	wdg.box = images.new({pos = {x = ox + x, y = oy + y}, size = {width = w, height = h}, draggable = false,
		color = {alpha = alpha(wdg.color[1]), red = wdg.color[2], green = wdg.color[3], blue = wdg.color[4]}, texture = {fit = false}})
	if opts.label ~= false then
		wdg.label = texts.new(opts.text or '', text_settings(ox + x + 4, oy + y + wdg.text_dy))
	end
	widgets[#widgets + 1] = wdg
	by_id[id] = wdg
	return wdg
end

local function set_color(wdg, c)
	wdg.box:color(c[2], c[3], c[4])
	wdg.box:alpha(alpha(c[1]))
end

local function place_widgets()
	local ox, oy = origin()
	for _, wdg in ipairs(widgets) do
		wdg.box:pos(ox + wdg.x, oy + wdg.y)
		if wdg.label then wdg.label:pos(ox + wdg.x + 4, oy + wdg.y + wdg.text_dy) end
	end
end

local function help_visible() return ctx.settings.show_instructions end
local function window_h() return (help_visible() and (Y_HELP + HELP_H) or (Y_DETAIL + DETAIL_H)) + PAD end

local function is_shown(wdg)
	if wdg.id == 'help' then return help_visible() end
	return wdg.visible ~= false
end

--------------------------------------------------------------------------------------------------
-- Text helpers
--------------------------------------------------------------------------------------------------
local function chars(width) return math.floor((width - 8) / (0.75 * ctx.settings.font_size)) end
local function short(s, n) return #s <= n and s or (s:sub(1, n - 1) .. '~') end
local function pad(s, n) s = short(s, n); return s .. string.rep(' ', n - #s) end

-- Word-wrap text that has color codes to n visible characters per line, at most `max_lines` lines.
-- Each new line starts with the color that was active where it broke. Explicit \n starts a new line.
local CODE = '\\cs%(%d+,%d+,%d+%)'
local function visible_len(s) return #(s:gsub(CODE, ''):gsub('\\cr', '')) end
local function last_color(s, current)
	for code in s:gmatch('(\\c[sr][^\\]*)') do
		current = code:match('^' .. CODE) or (code:sub(1, 3) == '\\cr' and '' or current)
	end
	return current
end
local function wrap(s, n, max_lines)
	local lines, color = {}, ''
	for para in (s .. '\n'):gmatch('(.-)\n') do
		local cur, len = color, 0
		for gap, word in para:gmatch('( *)([^ ]+)') do
			local wlen = visible_len(word)
			local sep = len > 0 and gap or ''
			if len > 0 and len + #sep + wlen > n then
				lines[#lines + 1] = cur
				cur, len, sep = color, 0, ''
			end
			cur, len = cur .. sep .. word, len + #sep + wlen
			color = last_color(word, color)
		end
		lines[#lines + 1] = cur
	end
	if #lines > max_lines then
		lines[max_lines] = lines[max_lines] .. '~'
		for k = #lines, max_lines + 1, -1 do lines[k] = nil end
	end
	return table.concat(lines, '\n')
end

--------------------------------------------------------------------------------------------------
-- Groups and rows
--------------------------------------------------------------------------------------------------
-- Groups start open. The settings remember only the ones you've closed.
-- Stored as "key|key|..." or "none". (An empty string can't be used: Windower's settings file reads an
-- empty value back as a table, which then clashes with other characters' values.)
local function closed_set()
	local t, raw = {}, ctx.settings.collapsed
	if type(raw) ~= 'string' then return t end
	for key in raw:gmatch('[^|]+') do if key ~= 'none' then t[key] = true end end
	return t
end

local function save_closed(t)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys)
	ctx.settings.collapsed = #keys > 0 and table.concat(keys, '|') or 'none'
	ctx.settings:save()
end

local function visible_spells(group)
	if not ctx.settings.learned_only then return group.spells end
	local out = {}
	for _, sp in ipairs(group.spells) do
		if M.is_learned(sp.id) or M.in_set(sp.id) then out[#out + 1] = sp end
	end
	return out
end

-- Presets show each entry as the spell it would use for you (first learned choice).
local function preset_groups()
	local out = {}
	for _, p in ipairs(presets) do
		local list = {}
		for _, e in ipairs(p.entries) do
			local id = e.ids[1]
			for _, c in ipairs(e.ids) do if M.is_learned(c) or M.in_set(c) then id = c break end end
			local label = spellinfo[id].name .. (#e.ids > 1 and (' +' .. (#e.ids - 1)) or '') .. (e.skip_if_sub and ' *' or '')
			list[#list + 1] = {id = id, label = label, cost = spellinfo[id].cost, entry = e}
		end
		out[#out + 1] = {key = (p.user and 'Y:' or 'P:') .. p.name, title = p.name, preset = p, spells = list}
	end
	return out
end

local function current_groups()
	if ctx.settings.tab == 'Presets' then return preset_groups() end
	return pages and pages[ctx.settings.tab] or {}
end

local function build_rows()
	local rows, closed = {}, closed_set()
	if ctx.settings.tab == 'Presets' then rows[1] = {kind = 'save'} end
	for _, group in ipairs(current_groups()) do
		local list = visible_spells(group)
		local is_open = not closed[group.key]
		if #list > 0 or group.trait or group.preset then
			rows[#rows + 1] = {kind = 'header', group = group, open = is_open}
			if is_open and group.preset then
				rows[#rows + 1] = {kind = 'load', group = group}
				if group.preset.user then
					rows[#rows + 1] = {kind = 'update', group = group}
					rows[#rows + 1] = {kind = 'delete', group = group}
				end
			end
			if is_open then
				for _, sp in ipairs(list) do rows[#rows + 1] = {kind = 'spell', group = group, spell = sp} end
			end
		end
	end
	state.rows = rows
end

local function max_scroll() return math.max(0, #state.rows - VISIBLE) end
local function get_scroll() return math.min(state.scroll[ctx.settings.tab] or 0, max_scroll()) end
local function set_scroll(v) state.scroll[ctx.settings.tab] = math.max(0, math.min(max_scroll(), v)) end

--------------------------------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------------------------------
local render, detail_for_load

local function toggle_group(group)
	local closed = closed_set()
	closed[group.key] = not closed[group.key] or nil
	save_closed(closed)
	build_rows()
	render()
end

-- Open or close every group on the current page. With no argument: closes them if any are open.
function UI.set_all(want_open)
	local closed = closed_set()
	local groups = current_groups()
	if want_open == nil then
		want_open = true
		for _, g in ipairs(groups) do if not closed[g.key] then want_open = false break end end
	end
	for _, g in ipairs(groups) do closed[g.key] = (not want_open) or nil end
	save_closed(closed)
	set_scroll(0)
	build_rows()
	render()
end

local function toggle_spell(id)
	if not M.is_blu then return end
	if M.in_set(id) then M.toggle(id)
	else
		local why = M.blocked(id)
		if why then ctx.msg(spellinfo[id].name .. ': ' .. why .. '.') return end
		M.toggle(id)
	end
	ctx.touched()
	build_rows()
	render()
end

-- Load a preset: swap out what isn't in it, add what is, in the preset's order until you run out of room.
function UI.load_preset(p)
	if not M.is_blu then ctx.msg('Switch to BLU (main or sub) first.') return end
	local ids, r = PR.plan(p, M)
	local n = M.apply(ids)
	ctx.touched()
	-- Switch to this preset's macro book (plain game commands, sent for you; no macro involved).
	if p.book and ctx.settings.switch_books then
		windower.send_command('input /macro book ' .. p.book)
		coroutine.schedule(function() windower.send_command('input /macro set 1') end, 1)
	end
	if n == 0 then ctx.msg(p.name .. ' is already set.')
	else
		ctx.msg(('Loading %s: %d change(s), %d spells, %d/%d points...'):format(p.name, n, #ids, r.cost, M.limits.points))
		local limit = M.limits.points
		M.after(function()
			ctx.msg(('%s loaded: %d spells, %d/%d points. Blue Magic can be cast again in 1:00.'):format(p.name, #ids, r.cost, limit))
		end)
	end
	if #r.missing > 0 then ctx.msg('Not learned (skipped): ' .. table.concat(r.missing, ', ')) end
	if #r.no_room > 0 then ctx.msg('No room for: ' .. table.concat(r.no_room, ', ')) end
	if #r.skipped > 0 then ctx.msg('Not needed with /' .. (M.sub or '?') .. ': ' .. table.concat(r.skipped, ', ')) end
	build_rows()
	render()
end

-- Save your current set as a preset called `title` (replaces your own preset with that title).
function UI.save_preset(title, existing)
	if not M.is_blu then ctx.msg('Switch to BLU (main or sub) first.') return end
	title = (title or ''):match('^%s*(.-)%s*$')
	if title == '' then ctx.msg('Usage: //bg save <title>') return end
	local ids = {}
	for i = 1, 20 do if M.set[i] then ids[#ids + 1] = M.set[i] end end
	if #ids == 0 then ctx.msg('Your set is empty - nothing to save.') return end
	if not existing then
		for _, p in ipairs(presets) do
			if p.user and p.name:lower() == title:lower() then existing = p break end
		end
	end
	local book = PR.free_book(presets, existing)
	local path, err = PR.save(existing and existing.name or title, ids, existing, book)
	if not path then ctx.msg('Could not save: ' .. err) return end
	if book then
		-- MacroBuilder builds and exports this preset's macro book (copy it in at your next logout).
		windower.send_command('mb blu ' .. book)
		ctx.msg('Macro book ' .. book .. ': MacroBuilder is building it (needs MacroBuilder loaded). Copy it in at your next logout.')
	else
		ctx.msg('No free macro book (31-38 are all used by your presets), so this one has no macro book.')
	end
	ctx.msg((existing and 'Updated' or 'Saved') .. ' preset "' .. (existing and existing.name or title) .. '" (' .. #ids .. ' spells, ' .. M.used.points .. ' points).')
	local closed = closed_set()
	closed['Y:' .. (existing and existing.name or title)] = nil
	save_closed(closed)
	UI.load_presets(false)
	if ctx.settings.tab ~= 'Presets' then UI.set_tab('Presets') end
end

function UI.delete_preset(p)
	local ok, err = PR.delete(p)
	if not ok then ctx.msg('Could not delete: ' .. tostring(err)) return end
	ctx.msg('Deleted preset "' .. p.name .. '".')
	UI.load_presets(false)
end

function UI.delete_preset_named(name)
	local needle = (name or ''):lower():match('^%s*(.-)%s*$')
	for _, p in ipairs(presets) do
		if p.user and p.name:lower() == needle then UI.delete_preset(p) return end
	end
	ctx.msg('None of your presets is called "' .. tostring(name) .. '". (Built-in presets can\'t be deleted.)')
end

function UI.load_preset_named(name)
	local needle = (name or ''):lower()
	for _, p in ipairs(presets) do
		if p.name:lower() == needle or p.file:lower() == needle or p.file:lower() == needle .. '.lua' then UI.load_preset(p) return end
	end
	ctx.msg('No preset named "' .. tostring(name) .. '". //bg presets lists them.')
end

function UI.load_presets(report)
	local list, errors = PR.load_all()
	presets = list
	-- Presets you saved before macro books existed get one now (next free book from 31 to 38).
	for _, p in ipairs(list) do
		if p.user and not p.book then
			local book = PR.free_book(list)
			if not book then
				ctx.msg(p.name .. ': no free macro book (31-38 are all used), so it has no macro book.')
			else
				local ok, err = PR.set_book(p, book)
				if ok then
					ctx.msg(p.name .. ' now has macro book ' .. book .. '. MacroBuilder is building it (needs MacroBuilder loaded); copy it in at your next logout.')
					windower.send_command('mb blu ' .. book)
				else
					ctx.msg(p.name .. ': couldn\'t give it a macro book (' .. tostring(err) .. ').')
				end
			end
		end
	end
	for _, e in ipairs(errors) do ctx.msg('Preset not loaded - ' .. e) end
	for _, p in ipairs(list) do
		for _, w in ipairs(p.warnings) do ctx.msg(p.file .. ': ' .. w) end
	end
	if report then
		ctx.msg(#list .. ' preset(s):')
		for _, p in ipairs(list) do
			local cost = 0
			for _, e in ipairs(p.entries) do cost = cost + spellinfo[e.ids[1]].cost end
			ctx.msg(('  %-22s %2d spells, %2d points'):format(p.name, #p.entries, cost))
		end
	end
	if state.open then build_rows(); render() end
end

function UI.set_tab(name)
	for _, p in ipairs(G.PAGES) do
		if p:lower() == (name or ''):lower() then
			if p ~= 'Presets' then state.naming = nil end
			ctx.settings.tab = p
			ctx.settings:save()
			build_rows()
			render()
			return true
		end
	end
	return false
end

function UI.toggle_learned()
	ctx.settings.learned_only = not ctx.settings.learned_only
	ctx.settings:save()
	build_rows()
	render()
end

function UI.toggle_help()
	ctx.settings.show_instructions = not ctx.settings.show_instructions
	ctx.settings:save()
	render()
end

--------------------------------------------------------------------------------------------------
-- Build
--------------------------------------------------------------------------------------------------
local built = false

local function build()
	if built then return end
	built = true
	layout(ctx.settings)
	add('bg', 0, 0, W, 10, {color = C.window, label = false})
	add('title', 0, Y_TITLE, W, ROW_H, {color = C.bar})
	add('openall', W - 56 - 100 - 4 - 52 - 4 - 52, Y_TITLE + 2, 52, ROW_H - 4, {text = '+ All', text_dy = 1, on_click = function() UI.set_all(true) end})
	add('closeall', W - 56 - 100 - 4 - 52, Y_TITLE + 2, 52, ROW_H - 4, {text = '- All', text_dy = 1, on_click = function() UI.set_all(false) end})
	add('helpbtn', W - 52, Y_TITLE + 2, 22, ROW_H - 4, {text = '?', text_dy = 1, on_click = UI.toggle_help})
	add('close', W - 26, Y_TITLE + 2, 22, ROW_H - 4, {text = 'X', text_dy = 1, on_click = function() UI.close() end})

	-- Left: limits and your set
	add('limits', PAD, Y_TABS, SET_W, ROW_H, {color = C.slot})
	for i = 1, 20 do
		add('slot' .. i, PAD, Y_BODY + (i - 1) * LINE_H, SET_W, LINE_H - 1, {color = C.slot, text_dy = 1, kind = 'slot', data = i,
			on_click = function()
				local id = M.set[i]
				if id then toggle_spell(id) end
			end})
	end

	-- Under the set: the job traits it gives you (header + one line per trait).
	local TRAIT_Y = Y_BODY + 20 * LINE_H + 6
	add('traithead', PAD, TRAIT_Y, SET_W, LINE_H - 1, {color = C.header, text_dy = 1})
	state.trait_lines = math.max(0, BODY_ROWS - 21)
	for k = 1, state.trait_lines do
		add('trait' .. k, PAD, TRAIT_Y + k * LINE_H, SET_W, LINE_H - 1, {color = C.slot, text_dy = 1, kind = 'trait', data = k,
			on_click = function()
				-- Jump to the Traits tab with that trait open.
				local tr = state.trait_rows and state.trait_rows[k]
				if not tr then return end
				local closed = closed_set()
				closed['T:' .. tr.trait.name] = nil
				save_closed(closed)
				UI.set_tab('Traits')
				for i, row in ipairs(state.rows) do
					if row.kind == 'header' and row.group.trait == tr.trait then set_scroll(i - 1) break end
				end
				render()
			end})
	end

	-- Right: tabs, learned filter, rows, scroll bar
	local tx = X_LIST
	for k, tab in ipairs(G.PAGES) do
		local w = 18 + #tab * 7
		add('tab' .. k, tx, Y_TABS, w, ROW_H, {text = tab, on_click = function() UI.set_tab(tab) end})
		tx = tx + w + GAP
	end
	add('learned', W - 56 - 100, Y_TITLE + 2, 100, ROW_H - 4, {text_dy = 1, on_click = UI.toggle_learned})

	-- List rows flow down the first column, then the next (like a newspaper).
	for r = 1, VISIBLE do
		local col, line = math.floor((r - 1) / BODY_ROWS), (r - 1) % BODY_ROWS
		add('row' .. r, X_LIST + col * (COL_W + GAP), Y_BODY + line * LINE_H, COL_W, LINE_H - 1, {color = C.entry, text_dy = 1, kind = 'row', data = r,
			on_click = function()
				local row = state.rows[get_scroll() + r]
				if not row then return end
				if row.kind == 'header' then toggle_group(row.group)
				elseif row.kind == 'load' then UI.load_preset(row.group.preset)
				elseif row.kind == 'save' then
					-- Start (or cancel) typing a title right in the window.
					if state.naming then state.naming = nil
					elseif M.is_blu and M.used.slots > 0 then state.naming = ''
					else ctx.msg('Set some spells first - there\'s nothing to save.') end
					render()
				elseif row.kind == 'update' then UI.save_preset(row.group.preset.name, row.group.preset)
				elseif row.kind == 'delete' then
					local now = os.time()
					if state.confirm_delete == row.group.preset.path and now - (state.confirm_at or 0) <= 5 then
						state.confirm_delete = nil
						UI.delete_preset(row.group.preset)
					else
						state.confirm_delete, state.confirm_at = row.group.preset.path, now
						render()
					end
				else toggle_spell(row.spell.id) end
			end,
			on_right = function()
				local row = state.rows[get_scroll() + r]
				if row and row.kind == 'header' then UI.set_all() end
			end})
	end
	add('track', X_LIST + LIST_W - BAR_W, Y_BODY, BAR_W, BODY_ROWS * LINE_H - 1, {color = C.track, label = false})
	add('thumb', X_LIST + LIST_W - BAR_W, Y_BODY, BAR_W, 10, {color = C.thumb, label = false})

	add('detail', PAD, Y_DETAIL, W - 2 * PAD, DETAIL_H, {color = C.slot})
	add('help', PAD, Y_HELP, W - 2 * PAD, HELP_H, {color = C.help, text =
		DIM .. 'Click a spell to add or remove it. Click one on the left to remove.\n' ..
		'Click a header to open or close it. Right-click: whole page.\n' ..
		'Presets: open one and click "Load this preset". Scroll the list.\n' ..
		'[Learned] hides unlearned spells. [?] hides this help.'})
end

--------------------------------------------------------------------------------------------------
-- Render
--------------------------------------------------------------------------------------------------
local function spell_color(id)
	if M.in_set(id) then return GREEN end
	if not M.is_learned(id) then return GREY end
	if M.blocked(id) then return FADED end
	return WHITE
end

local function header_text(group, open, width)
	local sign = open and '- ' or '+ '
	if group.trait then
		local tiers, pts = M.trait_tiers(group.trait)
		local parts, lens, len = {}, {}, 0
		for _, t in ipairs(tiers) do
			local v = tostring(t.value)
			parts[#parts + 1] = (t.lit and GREEN or GREY_TIER) .. v
			lens[#lens + 1] = #v + 1
			len = len + #v + 1
		end
		-- In a narrow column, drop the highest tiers (marked with +) before cutting the trait's name.
		-- Hovering the header still shows the points and the next tier.
		local dropped = false
		while #parts > 1 and width - 2 - 5 - len - (dropped and 0 or 1) < #group.title do
			len = len - table.remove(lens)
			table.remove(parts)
			if not dropped then dropped, len = true, len + 1 end
		end
		if dropped then parts[#parts] = parts[#parts] .. GREY_TIER .. '+' end
		local name_w = math.max(8, width - 2 - 5 - len)
		return HEAD .. sign .. pad(group.title, name_w) .. (pts > 0 and GOLD or DIM) .. string.format('%2dpt ', pts) ..
			table.concat(parts, ' ') .. '\\cr'
	end
	if group.preset then
		local cost = 0
		for _, sp in ipairs(group.spells) do cost = cost + sp.cost end
		local loaded = M.is_blu and PR.is_loaded(group.preset, M)
		local mark = group.preset.user and (GOLD .. '* ' .. HEAD) or ''
		return HEAD .. sign .. mark .. pad(group.title, width - 8 - (group.preset.user and 2 or 0)) .. (loaded and GREEN or DIM) .. string.format('%2dpt', cost) ..
			(loaded and ' ok' or '   ') .. '\\cr'
	end
	local inset = 0
	for _, sp in ipairs(group.spells) do if M.in_set(sp.id) then inset = inset + 1 end end
	return HEAD .. sign .. pad(group.title, width - 8) .. (inset > 0 and GOLD or DIM) .. string.format('%2d/%-2d', inset, #group.spells) .. '\\cr'
end

local function spell_text(row, width)
	local sp = row.spell
	local tail = row.group.trait and string.format('%2d %2d', sp.cost, sp.points) or string.format('%2d', sp.cost)
	return spell_color(sp.id) .. '  ' .. pad(sp.label, width - 2 - #tail - 1) .. ' ' .. tail .. '\\cr'
end

-- spell id -> {{name, points}, ...}: the job traits a spell counts toward (built once from res/traits).
local traits_of
local function spell_traits(id)
	if not traits_of then
		traits_of = {}
		for _, tr in pairs(require('res/traits')) do
			for _, v in ipairs(tr.spells or {}) do
				traits_of[v.id] = traits_of[v.id] or {}
				table.insert(traits_of[v.id], {name = tr.name, points = v.points})
			end
		end
		for _, list in pairs(traits_of) do table.sort(list, function(a, b) return a.name < b.name end) end
	end
	return traits_of[id] or {}
end

local function detail_for_spell(id)
	local s = spellinfo[id]
	if not s then return '' end
	local bits = {GOLD .. s.name .. '\\cr' .. DIM, 'Lv' .. s.level, 'cost ' .. s.cost, G.ELEMENTS[s.element] or '?'}
	if s.SCA then bits[#bits + 1] = 'SC ' .. s.SCA .. (s.SCB and ('/' .. s.SCB) or '') end
	local effects = {}
	for e in pairs(s.effect or {}) do effects[#effects + 1] = e end
	table.sort(effects)
	if #effects > 0 then bits[#bits + 1] = table.concat(effects, ', ') end
	local why = M.blocked(id)
	if M.in_set(id) then bits[#bits + 1] = GREEN .. 'in set (click to remove)'
	elseif why then bits[#bits + 1] = RED .. why
	else bits[#bits + 1] = WHITE .. 'click to add' end
	-- Second line: the job traits it counts toward, and how many trait points it gives each.
	local tl = {}
	for _, t in ipairs(spell_traits(id)) do tl[#tl + 1] = HEAD .. t.name .. ' ' .. GOLD .. t.points end
	local traits_line = #tl > 0 and ('\n' .. DIM .. 'Traits: ' .. table.concat(tl, DIM .. ', ')) or ('\n' .. DIM .. 'Traits: none')
	return table.concat(bits, '  ') .. traits_line
end

local function detail_for_trait(trait)
	local tiers, pts = M.trait_tiers(trait)
	local next_at
	for v = 8, 48 do
		if trait.tiers[v] ~= nil and v > pts then next_at = v break end
	end
	local gift = (M.gifts > 0 and pts >= 8 and trait.name ~= 'Double/Triple Attack' and trait.name ~= 'Auto Refresh'
		and trait.name ~= 'Gilfinder/TH') and (' (incl. +' .. 8 * M.gifts .. ' from gifts)') or ''
	local subs = {}
	for job, v in pairs(trait.subs or {}) do subs[#subs + 1] = job .. ' ' .. v end
	table.sort(subs)
	return GOLD .. trait.name .. '\\cr' .. DIM .. '  ' .. pts .. ' points' .. gift ..
		(next_at and ('  next tier at ' .. next_at) or '  max tier') ..
		(#subs > 0 and ('  subs: ' .. table.concat(subs, ', ')) or '')
end

detail_for_load = function(p)
	local ids, r = PR.plan(p, M)
	local bits = {GOLD .. 'Load ' .. p.name .. '\\cr' .. DIM, #ids .. ' spells', r.cost .. '/' .. M.limits.points .. ' points'}
	if #r.missing > 0 then bits[#bits + 1] = RED .. #r.missing .. ' not learned' .. DIM end
	if #r.no_room > 0 then bits[#bits + 1] = RED .. #r.no_room .. ' won\'t fit' .. DIM end
	if #r.skipped > 0 then bits[#bits + 1] = #r.skipped .. ' not needed with /' .. (M.sub or '?') end
	return table.concat(bits, '  ')
end

render = function()
	if not state.open then return end
	by_id.bg.box:size(W, window_h())

	local job = M.is_blu and ((M.main == 'BLU' and ('BLU' .. M.limits.level .. '/' .. (M.sub or '-')) or
		((M.main or '?') .. '/BLU' .. M.limits.level))) or 'not BLU'
	by_id.title.label:text(WHITE .. 'bluGuide' .. DIM .. '   ' .. job .. '\\cr')

	local over = M.used.points > M.limits.points
	by_id.limits.label:text(string.format('%sSlots %s%2d/%-2d  %sPoints %s%2d/%-2d\\cr', DIM, WHITE, M.used.slots, M.limits.slots,
		DIM, over and RED or WHITE, M.used.points, M.limits.points))

	local set_w = chars(SET_W)
	for i = 1, 20 do
		local wdg, id = by_id['slot' .. i], M.set[i]
		wdg.visible = i <= M.limits.slots
		if id then
			local s = spellinfo[id]
			local name = s and s.name or ('#' .. id)
			local cost = s and string.format('%2d', s.cost) or ' ?'
			wdg.label:text((s and ELEMENT_COLOR[s.element] or WHITE) .. pad(name, set_w - 3) .. ' ' .. cost .. '\\cr')
			set_color(wdg, state.hovered == wdg.id and C.hover or C.filled)
		else
			wdg.label:text(GREY .. '-\\cr')
			set_color(wdg, C.slot)
		end
	end

	-- Job traits from the set: strength = highest tier reached; "sub" = it comes from your subjob.
	local SHORT_TRAIT = {
		['Double/Triple Attack'] = 'Double/Triple Atk', ['Critical Attack Bonus'] = 'Crit. Attack Bonus',
		['Magic Accuracy Bonus'] = 'Magic Acc. Bonus', ['Magic Attack Bonus'] = 'Magic Atk. Bonus',
		['Magic Defense Bonus'] = 'Magic Def. Bonus', ['Magic Evasion Bonus'] = 'Magic Eva. Bonus',
	}
	local active = {}
	for _, g in ipairs(pages and pages.Traits or {}) do
		local tiers, pts = M.trait_tiers(g.trait)
		local best
		for _, t in ipairs(tiers) do if t.lit then best = t.value end end
		if best ~= nil then active[#active + 1] = {trait = g.trait, value = tostring(best), pts = pts} end
	end
	state.trait_rows = active
	by_id.traithead.label:text(HEAD .. 'Job traits' .. DIM .. string.format('%' .. (set_w - 10) .. 's', #active .. ' active') .. '\\cr')
	by_id.traithead.label:bold(true)
	set_color(by_id.traithead, C.header)
	local lines = state.trait_lines
	for k = 1, lines do
		local wdg, tr = by_id['trait' .. k], active[k]
		if k == lines and #active > lines then
			wdg.label:text(DIM .. '  +' .. (#active - lines + 1) .. ' more on the Traits tab\\cr')
			state.trait_rows[k] = nil
			set_color(wdg, C.slot)
		elseif tr then
			local tail = (tr.pts > 0 and (GOLD .. string.format('%2dpt', tr.pts)) or (DIM .. ' sub'))
			local name = SHORT_TRAIT[tr.trait.name] or tr.trait.name
			wdg.label:text(WHITE .. pad(name, set_w - 9) .. GREEN .. string.format('%4s ', short(tr.value, 4)) .. tail .. '\\cr')
			set_color(wdg, state.hovered == wdg.id and C.hover or C.slot)
		else
			wdg.label:text(k == 1 and (DIM .. '  (none yet)\\cr') or '')
			set_color(wdg, C.slot)
		end
	end

	for k, tab in ipairs(G.PAGES) do
		local wdg = by_id['tab' .. k]
		set_color(wdg, tab == ctx.settings.tab and C.active or (state.hovered == wdg.id and C.hover or C.button))
	end
	by_id.learned.label:text(ctx.settings.learned_only and (WHITE .. 'Learned: on') or (DIM .. 'Learned: off'))
	set_color(by_id.learned, ctx.settings.learned_only and C.active or (state.hovered == 'learned' and C.hover or C.button))

	local list_w, top = chars(COL_W), get_scroll()
	for r = 1, VISIBLE do
		local wdg, row = by_id['row' .. r], state.rows[top + r]
		wdg.visible = row ~= nil
		if row then
			wdg.label:bold(row.kind == 'header')
			local hovered = state.hovered == wdg.id
			if row.kind == 'header' then
				wdg.label:text(header_text(row.group, row.open, list_w))
				set_color(wdg, hovered and C.hover or C.header)
			elseif row.kind == 'load' then
				wdg.label:text(GOLD .. '  > Load this preset\\cr')
				set_color(wdg, hovered and C.hover or C.entry)
			elseif row.kind == 'save' then
				if state.naming then
					local shown = state.naming:sub(-(list_w - 9))
					wdg.label:text(DIM .. 'Title: ' .. WHITE .. shown .. GOLD .. '_\\cr')
					set_color(wdg, C.active)
				else
					wdg.label:text(GREEN .. '+ Save current set as a preset\\cr')
					set_color(wdg, hovered and C.hover or C.header)
				end
			elseif row.kind == 'update' then
				wdg.label:text(GOLD .. '  > Update with current set\\cr')
				set_color(wdg, hovered and C.hover or C.entry)
			elseif row.kind == 'delete' then
				local armed = state.confirm_delete == row.group.preset.path and os.time() - (state.confirm_at or 0) <= 5
				wdg.label:text(RED .. (armed and '  > Click again to delete' or '  > Delete this preset') .. '\\cr')
				set_color(wdg, hovered and C.hover or C.entry)
			else
				wdg.label:text(spell_text(row, list_w))
				set_color(wdg, hovered and C.hover or C.entry)
			end
		end
	end

	-- Scroll bar thumb
	local total, track_h = #state.rows, BODY_ROWS * LINE_H - 1
	local thumb = by_id.thumb
	thumb.visible = total > VISIBLE
	if thumb.visible then
		local h = math.max(12, math.floor(track_h * VISIBLE / total))
		thumb.h = h
		thumb.y = Y_BODY + math.floor((track_h - h) * top / max_scroll())
		thumb.box:size(BAR_W, h)
		local ox, oy = origin()
		thumb.box:pos(ox + thumb.x, oy + thumb.y)
	end

	-- Detail strip: what's under the mouse
	local detail = DIM .. 'Hover a spell or trait for details.'
	if not M.is_blu then detail = RED .. 'Switch to BLU (main or sub) to use bluGuide.'
	elseif state.hovered then
		local slot = state.hovered:match('^slot(%d+)$')
		local tk = state.hovered:match('^trait(%d+)$')
		if tk and state.trait_rows and state.trait_rows[tonumber(tk)] then
			detail = detail_for_trait(state.trait_rows[tonumber(tk)].trait) .. '\n' .. DIM .. 'Click to see it on the Traits tab.'
		end
		local r = state.hovered:match('^row(%d+)$')
		if slot and M.set[tonumber(slot)] then
			detail = detail_for_spell(M.set[tonumber(slot)])
		elseif r then
			local row = state.rows[top + tonumber(r)]
			if row and row.kind == 'save' then
				detail = GOLD .. 'Save your current set' .. '\\cr' .. DIM .. '  (' .. M.used.slots .. ' spells, ' .. M.used.points ..
					' points). Click, type a title, then Enter to save or Esc to cancel.'
			elseif row and row.kind == 'update' then
				detail = DIM .. 'Replace "' .. row.group.preset.name .. '" with your current set (' .. M.used.slots .. ' spells, ' .. M.used.points .. ' points).'
			elseif row and row.kind == 'delete' then
				detail = DIM .. 'Delete your preset "' .. row.group.preset.name .. '". Click twice. Its file is ' .. row.group.preset.file .. ' in data/presets.'
			elseif row and row.kind == 'load' then detail = detail_for_load(row.group.preset)
			elseif row and row.kind == 'spell' and row.spell.entry and (#row.spell.entry.ids > 1 or row.spell.entry.skip_if_sub) then
				-- Explain the list's markers: "+N" = a choice of spells, "*" = left out for some subjobs.
				local e, notes = row.spell.entry, {}
				if #e.ids > 1 then
					notes[#notes + 1] = GOLD .. '+' .. (#e.ids - 1) .. DIM .. ': the guide lets you pick one of these, and bluGuide uses the first you\'ve learned: ' ..
						WHITE .. table.concat(e.names, ', ') .. DIM .. '.'
				end
				if e.skip_if_sub then
					local subs = {}
					for job in pairs(e.skip_if_sub) do subs[#subs + 1] = '/' .. job end
					table.sort(subs)
					notes[#notes + 1] = GOLD .. '*' .. DIM .. ': left out when your subjob is ' .. table.concat(subs, ' or ') ..
						' (the guide uses it only for subjobs without their own Dual Wield).'
				end
				detail = detail_for_spell(row.spell.id) .. '\n' .. table.concat(notes, '  ')
			elseif row and row.kind == 'spell' then detail = detail_for_spell(row.spell.id)
			elseif row and row.group.preset then
				local p = row.group.preset
				detail = GOLD .. p.name .. '\\cr' .. DIM .. (p.user and '  (yours)' or '') .. (p.points_note and ('  needs ' .. p.points_note) or '') ..
					(p.book and ('  macro book ' .. p.book) or '') .. '\n' .. p.description
			elseif row and row.group.trait then detail = detail_for_trait(row.group.trait)
			elseif row then detail = GOLD .. row.group.title .. '\\cr' .. DIM .. '  ' .. #row.group.spells .. ' spells' end
		end
	end
	if state.naming then
		detail = GOLD .. 'Type a title' .. '\\cr' .. DIM .. '  then press ' .. WHITE .. 'Enter' .. DIM .. ' to save or ' .. WHITE .. 'Esc' .. DIM ..
			' to cancel. Using your own preset\'s title replaces it.'
	end
	by_id.detail.label:text(wrap(detail, math.floor((W - 2 * PAD - 8) / (0.82 * ctx.settings.font_size)), 4))

	for _, id in ipairs({'helpbtn', 'close', 'openall', 'closeall'}) do set_color(by_id[id], state.hovered == id and C.hover or C.button) end

	for _, wdg in ipairs(widgets) do
		if is_shown(wdg) then
			wdg.box:show(); if wdg.label then wdg.label:show() end
		else
			wdg.box:hide(); if wdg.label then wdg.label:hide() end
		end
	end
end

--------------------------------------------------------------------------------------------------
-- Open / close
--------------------------------------------------------------------------------------------------
function UI.init(c) ctx = c; layout(ctx.settings) end

-- Re-read the set from the game and redraw. Rebuilds the groups if your BLU level changed.
function UI.refresh()
	M.refresh()
	if M.limits.level ~= built_level then
		pages, built_level = G.build(M.limits.level), M.limits.level
	end
	build_rows()
	if state.open then render() end
end

local presets_loaded = false
function UI.open()
	build()
	if not presets_loaded then presets_loaded = true; UI.load_presets(false) end
	state.open = true
	UI.refresh()
	place_widgets()
	render()
end

function UI.close()
	state.open, state.drag, state.pressed, state.naming = false, nil, false, nil
	for _, wdg in ipairs(widgets) do
		wdg.box:hide(); if wdg.label then wdg.label:hide() end
	end
end

function UI.toggle() if state.open then UI.close() else UI.open() end end

-- Rebuild the window after a size setting changes (columns, rows, opacity).
function UI.rebuild()
	local was_open = state.open
	UI.close()
	for _, wdg in ipairs(widgets) do
		wdg.box:destroy(); if wdg.label then wdg.label:destroy() end
	end
	widgets, by_id, built = {}, {}, false
	if was_open then UI.open() end
end
function UI.is_open() return state.open end
function UI.reset_pos()
	ctx.settings.pos.x, ctx.settings.pos.y = 120, 120
	ctx.settings:save()
	if state.open then place_widgets(); render() end
end
--------------------------------------------------------------------------------------------------
-- Typing a preset title. While the title box is open, keys go to it instead of the game.
--------------------------------------------------------------------------------------------------
local KEYS = {
	[2] = {'1', '!'}, [3] = {'2', '@'}, [4] = {'3', '#'}, [5] = {'4', '$'}, [6] = {'5', '%'}, [7] = {'6', '^'},
	[8] = {'7', '&'}, [9] = {'8', '*'}, [10] = {'9', '('}, [11] = {'0', ')'}, [12] = {'-', '_'}, [13] = {'=', '+'},
	[26] = {'[', '{'}, [27] = {']', '}'}, [39] = {';', ':'}, [40] = {"'", '"'}, [41] = {'`', '~'},
	[51] = {',', '<'}, [52] = {'.', '>'}, [53] = {'/', '?'}, [57] = {' ', ' '},
	[71] = {'7', '7'}, [72] = {'8', '8'}, [73] = {'9', '9'}, [75] = {'4', '4'}, [76] = {'5', '5'}, [77] = {'6', '6'},
	[79] = {'1', '1'}, [80] = {'2', '2'}, [81] = {'3', '3'}, [82] = {'0', '0'},
}
for dik, ch in pairs({[16] = 'q', [17] = 'w', [18] = 'e', [19] = 'r', [20] = 't', [21] = 'y', [22] = 'u', [23] = 'i',
	[24] = 'o', [25] = 'p', [30] = 'a', [31] = 's', [32] = 'd', [33] = 'f', [34] = 'g', [35] = 'h', [36] = 'j', [37] = 'k',
	[38] = 'l', [44] = 'z', [45] = 'x', [46] = 'c', [47] = 'v', [48] = 'b', [49] = 'n', [50] = 'm'}) do
	KEYS[dik] = {ch, ch:upper()}
end

-- Returns true to keep the key from the game.
function UI.keyboard(dik, down)
	if dik == 42 or dik == 54 then state.shift = down end
	if not state.naming or not state.open then return false end
	if not down then return true end
	if dik == 1 then                                  -- Esc
		state.naming = nil
	elseif dik == 28 or dik == 156 then               -- Enter
		local title = state.naming
		state.naming = nil
		if title:match('%S') then UI.save_preset(title) end
	elseif dik == 14 then                             -- Backspace
		state.naming = state.naming:sub(1, -2)
	elseif KEYS[dik] and #state.naming < 40 then
		state.naming = state.naming .. KEYS[dik][state.shift and 2 or 1]
	elseif dik ~= 42 and dik ~= 54 then
		return true
	end
	render()
	return true
end

function UI.state() return state end                                                -- for tests
function UI.rect(id) local w = by_id[id]; local ox, oy = origin(); return w and {ox + w.x + w.w / 2, oy + w.y + w.h / 2} end
function UI.widget(id) return by_id[id] end                                        -- for tests

--------------------------------------------------------------------------------------------------
-- Input
--------------------------------------------------------------------------------------------------
local function inside_window(x, y)
	local ox, oy = origin()
	return x >= ox and x <= ox + W and y >= oy and y <= oy + window_h()
end

local function widget_at(x, y)
	local ox, oy = origin()
	for k = #widgets, 1, -1 do
		local wdg = widgets[k]
		if (wdg.on_click or wdg.on_right) and is_shown(wdg) and x >= ox + wdg.x and x <= ox + wdg.x + wdg.w
			and y >= oy + wdg.y and y <= oy + wdg.y + wdg.h then
			return wdg
		end
	end
	return nil
end

function UI.mouse(kind, x, y, delta)
	if not state.open then return false end

	if kind == 0 then   -- move
		if state.drag then
			ctx.settings.pos.x, ctx.settings.pos.y = x - state.drag.dx, y - state.drag.dy
			place_widgets()
			render()
			return true
		end
		local w = inside_window(x, y) and widget_at(x, y)
		local id = w and w.id or nil
		if id ~= state.hovered then state.hovered = id; render() end
		return false
	end

	if kind == 1 then   -- left down
		if not inside_window(x, y) then return false end
		state.pressed = true
		local ox, oy = origin()
		if y <= oy + ROW_H and not widget_at(x, y) then state.drag = {dx = x - ox, dy = y - oy} end
		return true
	end

	if kind == 2 then   -- left up
		if not state.pressed then return false end
		state.pressed = false
		if state.drag then
			state.drag = nil
			ctx.settings:save()
			return true
		end
		local w = widget_at(x, y)
		if w and w.on_click then w.on_click() end
		return true
	end

	if kind == 4 or kind == 5 then   -- right down / up
		if not inside_window(x, y) then return false end
		if kind == 4 then
			local w = widget_at(x, y)
			if w and w.on_right then w.on_right() end
		end
		return true
	end

	if kind == 10 then   -- wheel
		local ox, oy = origin()
		if inside_window(x, y) and x >= ox + X_LIST and y >= oy + Y_BODY and y < oy + Y_DETAIL then
			set_scroll(get_scroll() + (delta > 0 and -SCROLL_STEP or SCROLL_STEP))
			render()
			return true
		end
	end
	return false
end

return UI
