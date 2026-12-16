-- Clicks through the window with Windower mocked out. Run from the repo root: python3 tests/run.py tests/ui_smoke.lua
package.path = './?.lua;' .. package.path
dofile('tests/harness.lua')
local sent = {}
windower = {addon_path = './', add_to_chat = function() end, send_command = function(c) sent[#sent + 1] = c end,
  get_dir = function(d) if d == './presets/' then local t = {} for f in io.popen('ls presets'):lines() do t[#t + 1] = f end return t end return {} end,
  create_dir = function() end,
  ffxi = {get_player = function() return {main_job = 'BLU', sub_job = 'WAR', main_job_level = 99, merits = {assimilation = 5}, job_points = {blu = {jp_spent = 2100, blue_magic_point_bonus = 20}}} end,
    get_mjob_data = function() local id = next(require('res/spellinfo')); return {spells = {[1] = id}} end, get_spells = function() return setmetatable({}, {__index = function() return true end}) end,
    set_blue_magic_spell = function() end, remove_blue_magic_spell = function() end}}
local saved = 0
local settings = {pos = {x = 50, y = 40}, font = 'Consolas', font_size = 10, show_instructions = true, learned_only = false,
  tab = 'Traits', switch_books = false, columns = 4, rows = 35, opacity = 0.7, collapsed = 'none'}
function settings:save() saved = saved + 1 end
local UI = require('ui')
UI.init({settings = settings, msg = function() end})
local fails = 0
local function check(c, w) if not c then fails = fails + 1 print('FAIL: ' .. w) else print('ok   ' .. w) end end
local function click(id, right) local r = UI.rect(id); UI.mouse(0, r[1], r[2]); if right then UI.mouse(4, r[1], r[2]); UI.mouse(5, r[1], r[2]) else UI.mouse(1, r[1], r[2]); UI.mouse(2, r[1], r[2]) end end
local ok, err = pcall(UI.open)
check(ok, 'open ' .. tostring(err))
check(UI.is_open() and UI.widget('row1').box._shown and UI.widget('help').box._shown, 'rows and help shown')
check(UI.widget('bg').box._alpha == math.floor(225 * 0.7 + 0.5), 'opacity applied to boxes')
local r = UI.rect('row3'); UI.mouse(0, r[1], r[2])
check(UI.widget('detail').label._text ~= '', 'hover fills detail strip')
local before = UI.widget('row2').label._text
click('row1')   -- header: close group
check(settings.collapsed ~= 'none', 'clicking a header closes the group')
click('row1')
check(settings.collapsed == 'none', 'clicking again opens it')
local t = UI.widget('thumb')
UI.mouse(10, r[1], r[2], -1)
check(UI.state().rows and #UI.state().rows > 0, 'rows built')
local wheel_ok = UI.widget('row1').label._text ~= before or not t.visible
check(wheel_ok, 'wheel scrolls the list (or nothing to scroll)')
click('helpbtn')
check(not settings.show_instructions and not UI.widget('help').box._shown, 'help toggles off')
UI.mouse(1, 70, 45); UI.mouse(0, 90, 65); UI.mouse(2, 90, 65)
check(settings.pos.x == 70 and settings.pos.y == 60 and saved > 0, 'drag moves and saves')
-- naming a preset: go to Presets tab, click the save row, type, Esc
for k = 1, 6 do local w = UI.widget('tab' .. k); if w and w.label._text:find('Presets') then click('tab' .. k) end end
check(settings.tab == 'Presets', 'presets tab')
-- set needs a spell to allow saving; skip if none
local save_row
for k = 1, 140 do local w = UI.widget('row' .. k); if w and w.box._shown and w.label._text:find('Save') then save_row = 'row' .. k break end end
if save_row then
  click(save_row)
  UI.keyboard(30, true); UI.keyboard(48, true)
  check(UI.state().naming == 'ab', 'typing a preset title')
  UI.keyboard(1, true)
  check(UI.state().naming == nil, 'esc cancels naming')
end
check(UI.keyboard(30, true) == false, 'keys go to the game when not naming')
local ok2, err2 = pcall(UI.rebuild)
check(ok2 and UI.widget('row1').box._shown, 'rebuild ' .. tostring(err2))
click('close')
check(not UI.is_open() and not UI.widget('row1').box._shown, 'close hides')

-- One-Touch Button ("BLU") and the [Btn] toggle
do
  local DOCK = '../linkui_buttons.txt'   -- next to the addon folder (addon_path is ./ here)
  local function dock() local f = io.open(DOCK); if not f then return '' end; local t = f:read('*a'); f:close(); return t end
  windower.ffxi = windower.ffxi or {}
  local old_info = windower.ffxi.get_info
  windower.ffxi.get_info = function() return {logged_in = true} end
  windower.get_windower_settings = windower.get_windower_settings or function() return {ui_y_res = 1080} end
  local opened = 0
  local c = UI.ctx and UI.ctx() or nil
  settings.show_button = true; settings.button = {x = -9999, y = -9999}
  UI.button_refresh()
  local b = UI.button.win:get('b')
  check(UI.button:is_shown() and b.label._text:find('BLU'), 'BLU button shown')
  check(settings.button.x == 410 and b.w == 46 and b.h == 20 and b.center, 'starts at x 410, 46x20, centered')
  check(dock():find('\nBLU 410 '), 'in the button dock')
  if UI.is_open() then UI.close() end
  UI.mouse(0, 420, settings.button.y + 5); UI.mouse(1, 420, settings.button.y + 5); UI.mouse(2, 420, settings.button.y + 5)
  check(UI.is_open(), 'clicking the BLU button opens the window')
  UI.mouse(1, 420, settings.button.y + 5); UI.mouse(2, 420, settings.button.y + 5)
  check(not UI.is_open(), 'clicking again closes it')
  UI.open()
  local ob, lb = UI.widget('otbtn'), UI.widget('learned')
  check(ob and ob.label._text:find('Btn'), '[Btn] in the title bar')
  check(lb.x + lb.w <= ob.x - 4, '[Btn] does not overlap the learned toggle')
  local hb = UI.widget('helpbtn'); check(ob.x + ob.w <= hb.x, '[Btn] left of [?]')
  local r = {UI.button and 0}
  local bx, by = ob.x + 5 + 50, ob.y + 5 + 40
  UI.set_button(false)
  check(settings.show_button == false and not UI.button:is_shown() and not dock():find('\nBLU '), 'turning it off hides it and leaves the dock')
  check(ob.label._text:find('150,158,172'), '[Btn] dim while off')
  UI.set_button(true)
  check(UI.button:is_shown() and ob.label._text:find('255,215,120'), 'back on, [Btn] gold')
  windower.ffxi.get_info = old_info
  os.remove(DOCK)
end
print(fails == 0 and 'ALL PASS' or fails .. ' FAILED')
