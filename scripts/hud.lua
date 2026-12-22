-- The HUD, drawn on the gui raster every frame: tool buttons flowing along
-- the top, the layer controls down the right, the palette along the bottom,
-- a status line, and the modal dialogs (presets, save, leave).
--
-- Every button is a record {x, y, w, h, label, on, act}; hud_hit finds the
-- one under a gui point, and a click calls its act. Keys and tests call the
-- same functions the acts do.

UI = { buttons = {}, msg = "", msg_t = 0, dialog = nil, name = "map", hover = nil, last_cell = nil }
GW, GH = 320, 240
VW, VH = 320, 240
BH = 14 -- button height; bigger on a touchscreen
SW = 16 -- palette swatch size

COL = {
	panel = "15181fd8",
	shadow = "00000060",
	btn = "2c323ef0",
	btn_on = "ffd23f",
	btn_hot = "434b5c",
	ink = "e8ecf2",
	ink_on = "1a1a1a",
	dim = "8a93a3",
	warn = "ff7a5a",
}

function say(msg)
	UI.msg = msg
	UI.msg_t = 180
end

function hud_screen()
	local a = attr()
	if a ~= nil and a.gw ~= nil then
		GW, GH = a.gw, a.gh
		-- the window in gui pixels, which a crisp gui can hang off by part of one
		VW, VH = GW, GH
		if a.gui_scale ~= nil and a.gui_scale == math.floor(a.gui_scale) then
			VW, VH = a.w / a.gui_scale, a.h / a.gui_scale
		end
	end
	if TOUCH then
		BH = 20
	end
end

function button(x, y, label, on, act, w)
	local b = { x = x, y = y, w = w or (#label * 8 + 8), h = BH, label = label, on = on, act = act }
	UI.buttons[#UI.buttons + 1] = b
	return b
end

function draw_button(b)
	local fill = COL.btn
	local ink = COL.ink
	if b.on then
		fill = COL.btn_on
		ink = COL.ink_on
	elseif UI.hover == b then
		fill = COL.btn_hot
	end
	gui:rrect(b.x + 1, b.y + 2, b.w, b.h, 3, COL.shadow)
	gui:rrect(b.x, b.y, b.w, b.h, 3, fill)
	local ty = b.y + math.floor((b.h - 7) / 2)
	gui:text(b.label, b.x + math.floor((b.w - #b.label * 8) / 2) + 1, ty, ink)
end

function hud_hit(gx, gy)
	for i = #UI.buttons, 1, -1 do
		local b = UI.buttons[i]
		if gx >= b.x and gx < b.x + b.w and gy >= b.y and gy < b.y + b.h then
			return b
		end
	end
	return nil
end

-- Lay the buttons out left to right, wrapping, from (x, y) up to x_max.
-- Returns the y below the last row.
function flow(items, x, y, x_max)
	local cx, cy = x, y
	for i = 1, #items do
		local it = items[i]
		local w = #it[1] * 8 + 8
		if cx + w > x_max and cx > x then
			cx = x
			cy = cy + BH + 3
		end
		button(cx, cy, it[1], it[2], it[3], w)
		cx = cx + w + 3
	end
	return cy + BH + 3
end

TOOL_LABEL = { draw = "DRAW", erase = "ERASE", fill = "FILL", pick = "PICK", move = "MOVE" }

function tool_set(t)
	T.tool = t
	say(TOOL_LABEL[t])
end

function hud_build()
	UI.buttons = {}
	local tools = {
		{ "DRAW", T.tool == "draw", function() tool_set("draw") end },
		{ "ERASE", T.tool == "erase", function() tool_set("erase") end },
		{ "FILL", T.tool == "fill", function() tool_set("fill") end },
		{ "PICK", T.tool == "pick", function() tool_set("pick") end },
	}
	if TOUCH then
		tools[#tools + 1] = { "MOVE", T.tool == "move", function() tool_set("move") end }
	end
	tools[#tools + 1] = { "SIZE " .. T.size, false, brush_cycle }
	tools[#tools + 1] = { "UNDO", false, undo }
	tools[#tools + 1] = { "REDO", false, redo }
	if not OVERLAY then
		tools[#tools + 1] = { T.look, T.look == "SMOOTH", look_cycle }
		tools[#tools + 1] = { "PRESETS", UI.dialog == "presets", function() dialog_open("presets") end }
	end
	tools[#tools + 1] = { "SAVE", UI.dialog == "save", function() dialog_open("save") end }
	if OVERLAY then
		tools[#tools + 1] = { "DONE", false, leave_ask }
	end
	-- the right column is about 5 characters wide
	local rx = GW - 50
	UI.top = flow(tools, 4, 4, rx - 4)

	-- layer controls down the right
	local y = 4
	button(rx, y, "UP", false, function() layer_step(1) end, 46)
	y = y + BH + 3
	UI.layer_y = y
	y = y + 11
	button(rx, y, "DOWN", false, function() layer_step(-1) end, 46)
	y = y + BH + 8
	button(rx, y, "+", false, function() cam_zoom(0.8) end, 21)
	button(rx + 25, y, "-", false, function() cam_zoom(1.25) end, 21)
	y = y + BH + 3
	button(rx, y, "FIT", false, cam_fit, 46)

	-- the palette along the bottom, wrapping upward if it doesn't fit
	local per = math.floor((GW - 8) / (SW + 2))
	if per < 1 then per = 1 end
	local rows = math.floor((#PAL.names + per - 1) / per)
	if rows > 3 then rows = 3 end
	UI.pal_y = GH - 4 - rows * (SW + 2)
	UI.pal_per = per
	UI.pal_rows = rows
	for i = 1, #PAL.names do
		local r = math.floor((i - 1) / per)
		if r < rows then
			local c = (i - 1) % per
			local idx = i
			local b = button(4 + c * (SW + 2), UI.pal_y + r * (SW + 2), "", PAL.sel == i,
				function() pal_pick(idx) end, SW)
			b.h = SW
			b.swatch = i
		end
	end

	if UI.dialog ~= nil then
		dialog_build()
	end
end

function hud_draw()
	gui:clr()
	for i = 1, #UI.buttons do
		local b = UI.buttons[i]
		if b.swatch ~= nil then
			local im = PAL.imgs[b.swatch]
			if b.on then
				gui:rect(b.x - 2, b.y - 2, b.w + 4, b.h + 4, COL.btn_on)
			end
			if im ~= nil then
				gui:blit(im, b.x, b.y)
			end
		elseif not b.dlg then
			draw_button(b)
		end
	end
	-- the layer, between UP and DOWN
	local rx = GW - 50
	local label = AXIS_NAME[AXIS] .. " " .. P[AXIS]
	gui:rrect(rx, UI.layer_y - 1, 46, 11, 2, COL.panel)
	gui:text(label, rx + math.floor((46 - #label * 8) / 2) + 1, UI.layer_y + 1, COL.btn_on)

	-- status: the cursor and the tile, then a message
	local y = UI.pal_y - 11
	local name = PAL.names[PAL.sel] or ""
	local s = string.upper(name)
	if UI.last_cell ~= nil then
		local c = UI.last_cell
		s = s .. "  " .. c[1] .. " " .. c[2] .. " " .. c[3]
	end
	gui:text(s, 5, y, COL.dim)
	if UI.msg_t > 0 then
		gui:text(UI.msg, 5, y - 10, COL.ink)
	end
	if OVERLAY and INFO.packed then
		gui:text("PACKED APP: SAVES REFUSED", 5, y - 20, COL.warn)
	end

	if UI.dialog ~= nil then
		dialog_draw()
	end
end

-- -------------------------------------------------------------- dialogs

function dialog_open(which)
	if UI.dialog == which then
		UI.dialog = nil
		return
	end
	UI.dialog = which
end

function dialog_close()
	UI.dialog = nil
end

-- The dialog's box: centred, w x h.
function dialog_box(w, h)
	local x = math.floor((GW - w) / 2)
	local y = math.floor((GH - h) / 2)
	return x, y
end

function dbutton(x, y, label, act, w)
	local b = button(x, y, label, false, act, w)
	b.dlg = true
	return b
end

function dialog_build()
	local d = UI.dialog
	if d == "presets" then
		local w, h = 232, 40 + (#TILESETS + 1) * (BH + 3)
		if #MAPS > #TILESETS then
			h = 40 + (#MAPS + 1) * (BH + 3)
		end
		local x, y = dialog_box(w, h)
		UI.dlg = { x = x, y = y, w = w, h = h, kind = d }
		for i = 1, #TILESETS do
			local idx = i
			dbutton(x + 8, y + 22 + (i - 1) * (BH + 3), TILESETS[i].name, function()
				pal_set(TILESETS[idx].tiles)
				PAL.set = idx
				say(TILESETS[idx].name .. " TILES")
			end, 100)
		end
		for i = 1, #MAPS do
			local which = MAPS[i]
			dbutton(x + 124, y + 22 + (i - 1) * (BH + 3), which, function()
				map_preset(which)
				cam_fit()
				dialog_close()
			end, 100)
		end
		dbutton(x + w - 60, y + h - BH - 6, "CLOSE", dialog_close, 52)
	elseif d == "save" then
		local w, h = 248, 50 + 3 * (BH + 4) + BH
		local x, y = dialog_box(w, h)
		UI.dlg = { x = x, y = y, w = w, h = h, kind = d }
		local by = y + 34
		dbutton(x + 8, by, "CHUNK", function() save_as("chunk") end, w - 16)
		dbutton(x + 8, by + BH + 4, "TILES PNG", function() save_as("tiles") end, w - 16)
		dbutton(x + 8, by + 2 * (BH + 4), "RENDER PNG", function() save_as("render") end, w - 16)
		dbutton(x + w - 68, y + h - BH - 6, "CANCEL", dialog_close, 60)
	elseif d == "leave" then
		local w, h = 248, 34 + BH + 10
		local x, y = dialog_box(w, h)
		UI.dlg = { x = x, y = y, w = w, h = h, kind = d }
		local by = y + h - BH - 6
		dbutton(x + 8, by, "SAVE", function()
			if save_as("chunk") then
				app.close()
			end
		end, 72)
		dbutton(x + 88, by, "DISCARD", function() app.close() end, 72)
		dbutton(x + 168, by, "STAY", function()
			dialog_close()
			app.stay()
		end, 72)
	end
end

function dialog_draw()
	local b = UI.dlg
	-- opened this frame, after the layout: drawn from the next one
	if b == nil or b.kind ~= UI.dialog then
		return
	end
	gui:rrect(b.x + 2, b.y + 3, b.w, b.h, 4, COL.shadow)
	gui:rrect(b.x, b.y, b.w, b.h, 4, "1d222cf4")
	local d = UI.dialog
	if d == "presets" then
		gui:text("TILES", b.x + 8, b.y + 8, COL.dim)
		gui:text("MAP", b.x + 124, b.y + 8, COL.dim)
	elseif d == "save" then
		local cursor = ""
		if math.floor(FRAME / 20) % 2 == 0 then
			cursor = "_"
		end
		gui:text("NAME " .. string.upper(UI.name) .. cursor, b.x + 8, b.y + 8, COL.ink)
		gui:text("INTO " .. save_dir_label(), b.x + 8, b.y + 20, COL.dim)
	elseif d == "leave" then
		gui:text("THE TILES AREN'T SAVED", b.x + 8, b.y + 8, COL.ink)
		gui:text("SAVE THEM AS A CHUNK?", b.x + 8, b.y + 20, COL.dim)
	end
	for i = 1, #UI.buttons do
		local bt = UI.buttons[i]
		if bt.dlg then
			draw_button(bt)
		end
	end
end

-- Typing the save name: letters, digits, - and _, backspace.
NAME_KEYS = "abcdefghijklmnopqrstuvwxyz0123456789-_"
function name_keys()
	local typed = string.lower(cin(true))
	for i = 1, #typed do
		local ch = string.sub(typed, i, i)
		if string.find(NAME_KEYS, ch, 1, true) ~= nil and #UI.name < 20 then
			UI.name = UI.name .. ch
		end
	end
	if key("back", true) and #UI.name > 0 then
		UI.name = string.sub(UI.name, 1, #UI.name - 1)
	end
	if key("return", true) then
		save_as("chunk")
	end
end
