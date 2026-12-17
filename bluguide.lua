--[[
bluGuide 2 - pick Blue Magic spells by trait, effect, skillchain or proc, in one compact window.
Reworked by Linktri (MIT License) from bluGuide by Anissa of Cerberus (BSD 3-Clause). See LICENSE.
]]

_addon.name     = 'bluGuide'
_addon.author   = 'Anissa of Cerberus; reworked by Linktri'
_addon.version  = '2.0.0'
_addon.commands = {'bluguide', 'bg'}

local config = require('config')
local M = require('model')
local ui = require('ui')
local timer = require('timer')

local defaults = {
	pos = {x = 120, y = 120},     -- window position (drag the title bar to move it)
	font = 'Consolas',
	font_size = 10,
	show_instructions = true,     -- on-screen help (toggle: [?] button or //bg help toggle)
	learned_only = false,         -- hide spells you haven't learned
	auto_show = false,            -- open the window when you change to BLU main or sub (//bg auto turns it on)
	manual_open = false,          -- one-time switch of auto_show to off (the window now opens only when you ask)
	tab = 'Traits',
	switch_books = true,
	timer = {x = 0, y = 0, show = true}, -- the "Blue Magic in 0:42" countdown (drag it; 0,0 = place it for me)          -- loading a preset switches to its macro book (/macro book N, set 1)
	columns = 4,                  -- list columns side by side (1-4)
	rows = 35,                    -- rows per column (20-60)
	layout2 = false,              -- set once the 4 x 35 layout has been applied
	opacity = 0.7,                -- window background opacity (0.2-1; text stays solid)
	opacity2 = false,             -- set once the 0.7 default has been applied
	collapsed = 'none',           -- groups you've closed (everything else starts open)
	show_button = true,           -- the gold "BLU" One-Touch Button ([Btn] in the title bar or //bg button)
	button = {x = -9999, y = -9999},  -- its spot (-9999 = the starting spot, in the row with Hub, EB2...)
}

local settings
local SYNC_HOLD = 3               -- seconds to wait after your own change before re-reading the game's set
local last_change, need_sync, last_poll = 0, false, 0

local function msg(text, color) windower.add_to_chat(color or 207, '[bluGuide] ' .. text) end

local function open_if_blu(announce)
	M.refresh()
	if M.is_blu then
		ui.open()
	elseif announce then
		msg('Switch to BLU (main or sub) to use bluGuide.')
	end
end

local function on_ready(first_load)
	settings = config.load(defaults)
	-- Move anyone still on the old 3 x 32 default to the new 4 x 35 one (once; your own choice sticks).
	if not settings.layout2 then
		if settings.columns == 3 and settings.rows == 32 then settings.columns, settings.rows = 4, 35 end
		settings.layout2 = true
		settings:save()
	end
	-- Same for the old 0.8 opacity default -> 0.7.
	if not settings.opacity2 then
		if settings.opacity == 0.8 then settings.opacity = 0.7 end
		settings.opacity2 = true
		settings:save()
	end
	-- Older versions saved 'expanded' as text; an empty one reads back as a table and the mismatch
	-- makes Windower print "Mismatched setting types" warnings. Make it a table everywhere.
	if settings.expanded ~= nil and type(settings.expanded) ~= 'table' then
		settings.expanded = T{}
		settings:save()
	end
	ui.init({
		settings = settings,
		msg = msg,
		touched = function() last_change = os.time(); need_sync = true end,
		open = function() open_if_blu(true) end,
	})
	ui.button_refresh()
	M.on_send = function() last_change = os.time(); need_sync = true; timer.start() end
	if settings.timer.x == 0 and settings.timer.y == 0 then
		local ws = windower.get_windower_settings()
		settings.timer.x, settings.timer.y = math.floor(ws.ui_x_res / 2) - 90, math.floor(ws.ui_y_res / 3)
		settings:save()
	end
	timer.init(settings.timer, function() settings:save() end)
	ui.load_presets(false)
	-- The window opens only when you ask (//bg or the button), unless you turned on //bg auto.
	if not settings.manual_open then
		settings.auto_show, settings.manual_open = false, true
		settings:save()
	end
	if settings.auto_show then open_if_blu(false) end
end

local function cmd_help()
	msg('Commands (//bg or //bluguide):')
	msg('  //bg                 open or close the window')
	msg('  show | hide          open or close the window')
	msg('  tab <name>           Traits, Utility, Damage, Procs or Presets')
	msg('  presets              list presets (reloads the presets folder)')
	msg('  preset <name>        load a preset')
	msg('  save <title>         save your current set as a preset')
	msg('  delete <title>       delete one of your presets')
	msg('  books                switch macro book when a preset loads (toggle)')
	msg('  timer                lockout countdown after a spell change (toggle)')
	msg('  timer move           show the timer for a minute so you can drag it')
	msg('  expand | collapse    open or close every group on the current page')
	msg('  learned              show only spells you\'ve learned (toggle)')
	msg('  auto                 open automatically when you change to BLU (toggle; off by default)')
	msg('  refresh              re-read your set from the game')
	msg('  reset                move the window back to the top-left')
	msg('  columns <1-4>        list columns side by side (default 4)')
	msg('  rows <20-60>         rows per column (default 35)')
	msg('  opacity <0.2-1>      window opacity (default 0.7)')
	msg('  help toggle          turn on-screen help on/off')
	msg('  button [on|off|reset]  the gold BLU button that opens this window ([Btn] in the title bar too)')
end

windower.register_event('addon command', function(cmd, ...)
	cmd = cmd and cmd:lower() or ''
	local args = {...}
	if not settings then msg('Log in to a character first.') return end
	if cmd == '' or cmd == 'toggle' then
		if ui.is_open() then ui.close() else open_if_blu(true) end
	elseif cmd == 'show' or cmd == 'open' then open_if_blu(true)
	elseif cmd == 'hide' or cmd == 'close' then ui.close()
	elseif cmd == 'button' then
		local v = (args[1] or ''):lower()
		if v == 'reset' then ui.button_reset(); msg('BLU button moved back to its starting spot.')
		else
			local on = (v == 'on') or (v ~= 'off' and settings.show_button == false)
			ui.set_button(on)
			msg('BLU button ' .. (on and 'on (click it to open bluGuide; drag to move it).' or 'off. //bg still opens the window.'))
		end
	elseif cmd == 'tab' then
		if not ui.set_tab(args[1]) then msg('Tabs: Traits, Utility, Damage, Procs, Presets.') end
	elseif cmd == 'presets' then ui.load_presets(true)
	elseif cmd == 'save' then
		if not M.busy() then M.refresh() end
		ui.save_preset(table.concat(args, ' '))
	elseif cmd == 'delete' then ui.delete_preset_named(table.concat(args, ' '))
	elseif cmd == 'preset' then
		if not M.busy() then M.refresh() end
		ui.load_preset_named(table.concat(args, ' '))
	elseif cmd == 'expand' then ui.set_all(true)
	elseif cmd == 'collapse' then ui.set_all(false)
	elseif cmd == 'learned' then
		ui.toggle_learned()
		msg('Learned only: ' .. (settings.learned_only and 'on' or 'off'))
	elseif cmd == 'auto' then
		settings.auto_show = not settings.auto_show
		settings:save()
		msg('Open automatically on BLU: ' .. (settings.auto_show and 'on' or 'off'))
	elseif cmd == 'timer' then
		local sub = args[1] and args[1]:lower()
		if sub == 'move' or sub == 'test' then
			timer.preview()
			msg('Drag the timer where you want it; its position is saved.')
		elseif sub == 'reset' then
			local ws = windower.get_windower_settings()
			settings.timer.x, settings.timer.y = math.floor(ws.ui_x_res / 2) - 90, math.floor(ws.ui_y_res / 3)
			settings:save()
			timer.init(settings.timer, function() settings:save() end)
			timer.preview()
		else
			settings.timer.show = not settings.timer.show
			settings:save()
			if not settings.timer.show then timer.stop() end
			msg('Blue Magic lockout timer: ' .. (settings.timer.show and 'on' or 'off'))
		end
	elseif cmd == 'books' then
		settings.switch_books = not settings.switch_books
		settings:save()
		msg('Switch macro book when loading a preset: ' .. (settings.switch_books and 'on' or 'off'))
	elseif cmd == 'columns' or cmd == 'rows' or cmd == 'opacity' then
		local v = tonumber(args[1])
		local lo, hi = ({columns = 1, rows = 20, opacity = 0.2})[cmd], ({columns = 4, rows = 60, opacity = 1})[cmd]
		if not v then msg(cmd .. ' is ' .. tostring(settings[cmd]) .. ' (' .. lo .. '-' .. hi .. ').') return end
		v = math.max(lo, math.min(hi, v))
		if cmd ~= 'opacity' then v = math.floor(v) end
		settings[cmd] = v
		settings:save()
		ui.rebuild()
		msg(cmd .. ': ' .. v)
	elseif cmd == 'refresh' then ui.refresh()
	elseif cmd == 'reset' then ui.reset_pos()
	elseif cmd == 'help' and args[1] and args[1]:lower() == 'toggle' then ui.toggle_help()
	else cmd_help() end
end)

windower.register_event('keyboard', function(dik, down, flags, blocked)
	if blocked or not settings then return end
	return ui.keyboard(dik, down)
end)

windower.register_event('mouse', function(kind, x, y, delta, blocked)
	if blocked or not settings then return end
	return ui.mouse(kind, x, y, delta)
end)

windower.register_event('job change', function()
	if not settings then return end
	coroutine.schedule(function()
		M.refresh()
		if not M.is_blu then
			ui.close()
		elseif ui.is_open() then
			ui.refresh()
		elseif settings.auto_show then
			ui.open()
		end
	end, 2)
end)

-- 0x044 carries your job's extra data, including the Blue Magic set. Re-read it when it arrives,
-- but not right after your own clicks (the game's copy can lag behind for a moment).
windower.register_event('incoming chunk', function(id)
	if id == 0x044 then need_sync = true end
end)

-- 0x102 = you changed your Blue Magic set (from bluGuide, the game's menu, or another addon).
-- Each change starts the 60-second lockout on casting Blue Magic.
windower.register_event('outgoing chunk', function(id)
	if id ~= 0x102 or not settings then return end
	local p = windower.ffxi.get_player()
	if p and (p.main_job == 'BLU' or (p.sub_job == 'BLU' and p.main_job ~= 'PUP')) then timer.start() end
end)

windower.register_event('prerender', function()
	if settings then timer.update(M.busy()) end
	if not settings or not ui.is_open() then return end
	local now = os.time()
	if M.busy() or now - last_change < SYNC_HOLD then return end
	if need_sync or now - last_poll > 10 then
		need_sync, last_poll = false, now
		ui.refresh()
	end
end)

windower.register_event('logout', function()
	if settings then ui.close(); timer.stop() end
	settings = nil
end)

windower.register_event('load', function()
	if windower.ffxi.get_info().logged_in then on_ready(true) end
end)
windower.register_event('login', function() coroutine.schedule(function() on_ready(false) end, 2) end)
