--------------------------------------------------------------------------------------------------
-- timer.lua - "Blue Magic locked" countdown after you change your set.
-- By Linktri. MIT License.
--
-- Changing your Blue Magic spells stops you casting Blue Magic for 60 seconds. This shows the time
-- left, in EnemyBar2's text style (Grammara 12, bold, outlined, no background). Drag it anywhere;
-- the position is saved. Each change restarts the minute.
--------------------------------------------------------------------------------------------------
local texts = require('texts')

local T = {}

local LOCKOUT = 60       -- seconds
local READY_FOR = 3      -- show "ready" this long after the countdown ends

local cfg, save           -- settings.timer and a save function
local text
local started             -- os.time() when the last change happened
local preview = false

local function style()
	return {
		pos = {x = cfg.x, y = cfg.y},
		text = {font = 'Grammara', size = 12, stroke = {width = 2, alpha = 180, red = 50, green = 50, blue = 50}},
		flags = {bold = true, draggable = true, italic = false},
		bg = {visible = false},
	}
end

function T.init(timer_settings, save_fn)
	cfg, save = timer_settings, save_fn
	if text then text:destroy() end
	text = texts.new('', style())
	text:hide()
end

-- A set change happened: start (or restart) the minute.
function T.start()
	if not cfg or not cfg.show then return end
	started, preview = os.time(), false
end

-- Show it for a minute so you can drag it where you want (//bg timer move).
function T.preview()
	if not cfg then return end
	started, preview = os.time(), true
end

function T.stop() started = nil; if text then text:hide() end end

-- Called every frame. `busy` = bluGuide is still sending spell changes: hold until the last one,
-- then count the minute from it (each change restarts the lockout, so only the last one counts).
function T.update(busy)
	if not text then return end
	-- Save a new position once you've stopped dragging it (not every frame of the drag).
	local x, y = text:pos()
	if x and (x ~= cfg.x or y ~= cfg.y) then
		cfg.x, cfg.y = x, y
		T.moved_at = os.time()
	elseif T.moved_at and os.time() - T.moved_at >= 1 then
		T.moved_at = nil
		save()
	end
	if not started then return end
	if busy and not preview then
		text:text('\\cs(255,255,255)Setting spells...\\cr')
		text:show()
		return
	end
	local left = LOCKOUT - (os.time() - started)
	if left > 0 then
		local secs = math.ceil(left)
		text:text(('\\cs(255,255,255)Blue Magic %s\\cs(255,210,110)%d:%02d\\cr'):format(preview and '(drag me)  ' or 'in ', math.floor(secs / 60), secs % 60))
		text:show()
	elseif left > -READY_FOR then
		text:text('\\cs(110,255,110)Blue Magic ready\\cr')
		text:show()
	else
		started, preview = nil, false
		text:hide()
	end
end

function T.running() return started ~= nil end

return T
