-- tile-chor: a tile editor for Petrichor64.
--
--   chor path/to/tile-chor       standalone: a canvas of tiles
--   Ctrl+T over a running app    overlay: the app's own tiles, live
--
-- You draw on one layer of cells at a time. The layer is a plane across the
-- world axis the camera looks most along: look down and you paint the
-- ground at one height, look sideways and you paint a wall. UP / DOWN (or
-- [ ] and PgUp / PgDn) move the layer one cell along that axis.
--
-- Mouse: left draws with the tool, right drag orbits, middle drag (or
-- shift + right) pans, the wheel zooms.
-- Keys: b draw  e erase  f fill  i pick  1-9 tile  q / w brush size
--       [ ] layer  = - zoom  home fit  ctrl+z undo  ctrl+y redo
--       ctrl+s save  tab block / smooth (standalone)  esc close (overlay)
-- Touch: one finger draws (MOVE makes it orbit instead); two fingers pinch
--        to zoom and drag to pan.

T = { tool = "draw", size = 1, look = "BLOCK" }
PAL = { names = {}, imgs = {}, sel = 1, set = 1 }
INFO = { packed = false, dir = "" }
OVERLAY = false
TOUCH = false
FRAME = 0
PTR = { m1 = false, m2 = false, m3 = false, x = 0, y = 0, ui = false, stroke = false, last = nil, mode = nil }
GEST = nil

function main()
	OVERLAY = app ~= nil
	local a = attr()
	if a ~= nil and (a.os == "droid" or a.os == "ios" or a.touch == true) then
		TOUCH = true
	end
	hud_screen()
	if OVERLAY then
		attr({ front = true })
		app.pause(true)
		local info = app.info()
		if info ~= nil then
			INFO = info
		end
		UI.name = "tiles"
		map_from_app()
		pal_from_app()
		cam_apply()
	else
		attr({ title = "tile-chor", modernize = 1, crisp = true })
		gui_fit()
		sky_paint()
		tiles_init()
		pal_set(TILESETS[1].tiles)
		map_preset("FLOOR")
		-- the starter map isn't a step to undo
		UNDO.done = {}
		cam_fit()
	end
	grid_init()
	if OVERLAY then
		say(MAP.n .. " TILES IN THE APP")
	elseif TOUCH then
		say("DRAW WITH A FINGER, TWO TO MOVE")
	else
		say("LEFT DRAWS, RIGHT ORBITS, [ ] LAYER")
	end
end

-- Standalone: a gui with the window's shape, about 240 pixels on its short
-- side, so a phone held upright isn't a squashed 320x240. (Not over an app:
-- gui_px is the whole engine's, and the app's gui would change with it.)
GUI_PX = 0
function gui_fit()
	local a = attr()
	if a == nil or a.w == nil or a.h == nil then
		return
	end
	local s = a.scale or 1
	if s <= 0 then s = 1 end
	local short = a.w
	if a.h < short then short = a.h end
	local px = math.floor(short / s / 240 * 4) / 4
	if px < 1 then px = 1 end
	if px ~= GUI_PX then
		GUI_PX = px
		attr({ gui_px = px })
	end
end

function sky_paint()
	sky:fill("1b2130")
	local h = sky.h
	for y = 0, h - 1, 4 do
		local t = y / h
		local r = math.floor(27 + 40 * t)
		local g = math.floor(33 + 50 * t)
		local b = math.floor(48 + 60 * t)
		sky:rect(0, y, sky.w, 4, string.format("%02x%02x%02x", r, g, b))
	end
end

-- On every resize, which hands back an empty sky.
function draw()
	if app == nil then
		sky_paint()
	end
end

function loop(dt)
	FRAME = FRAME + 1
	-- Take the view on the first frame, not in main(): opened with the app
	-- (--overlay), main() runs before the app has set its camera.
	if OVERLAY and FRAME == 1 then
		cam_from_app()
		app.drive(true)
	end
	if FRAME % 10 == 1 then
		if not OVERLAY and FRAME % 30 == 1 then
			gui_fit()
		end
		hud_screen()
	end
	if UI.msg_t > 0 then
		UI.msg_t = UI.msg_t - 1
	end
	hud_build()
	if UI.dialog == "save" then
		name_keys()
		if key("escape", true) then
			dialog_close()
		end
	elseif UI.dialog ~= nil then
		if key("escape", true) then
			if UI.dialog == "leave" then
				app.stay()
			end
			dialog_close()
		end
	else
		keys()
	end
	local m = mus()
	if MOUSE_FAKE ~= nil then
		m = MOUSE_FAKE
	end
	if not gesture(m) then
		pointer(m)
	end
	grid_tick()
	save_tick()
	hud_draw()
	if TEST_HOOK ~= nil then
		TEST_HOOK(dt)
	end
end

-- The app reloaded under the overlay (its models are gone) or the overlay
-- woke from sleep: build ours again and read the app's tiles afresh.
function wake()
	grid_init()
	if OVERLAY then
		-- the app may have run (and changed its tiles) while this slept
		local dirty = MAP.dirty
		map_from_app()
		MAP.dirty = dirty
		pal_from_app()
		app.drive(true)
		cam_apply()
	end
end

-- The engine is about to leave the app: ask first if there are edits.
function close()
	if OVERLAY and MAP.dirty and not INFO.packed then
		UI.dialog = "leave"
		return false
	end
	return true
end

function leave_ask()
	if MAP.dirty and not INFO.packed then
		UI.dialog = "leave"
	else
		app.close()
	end
end

-- ------------------------------------------------------------- palette

function pal_set(names)
	PAL.names = {}
	PAL.imgs = {}
	for i = 1, #names do
		PAL.names[i] = names[i]
		PAL.imgs[i] = tile_thumb(names[i])
	end
	if PAL.sel > #PAL.names then
		PAL.sel = 1
	end
	tset_update()
end

-- Overlay: the app's textures, the ones its tiles use first.
function pal_from_app()
	local used, order = {}, {}
	for k, name in pairs(M) do
		if not used[name] then
			used[name] = true
			order[#order + 1] = name
		end
	end
	table.sort(order)
	local n = app.names()
	if n ~= nil then
		for i = 1, #n.tex do
			local t = n.tex[i]
			if not used[t] and string.sub(t, 1, 3) ~= "tc_" then
				used[t] = true
				order[#order + 1] = t
			end
		end
	end
	pal_set(order)
end

function pal_pick(i)
	if PAL.names[i] ~= nil then
		PAL.sel = i
		if T.tool ~= "draw" and T.tool ~= "fill" then
			T.tool = "draw"
		end
		say(string.upper(PAL.names[i]))
	end
end

function pal_select_name(name)
	for i = 1, #PAL.names do
		if PAL.names[i] == name then
			PAL.sel = i
			return
		end
	end
	PAL.names[#PAL.names + 1] = name
	PAL.imgs[#PAL.imgs + 1] = tile_thumb(name)
	PAL.sel = #PAL.names
end

-- A 16x16 picture of a tile's texture, for the palette and the tiles png.
function tile_thumb(name)
	local src = tex(name)
	if src == nil then
		return img(16, 16, "ff00ff")
	end
	if src.w == 16 and src.h == 16 then
		return src
	end
	local im = img(16, 16)
	for y = 0, 15 do
		for x = 0, 15 do
			local c = src:get(math.floor(x * src.w / 16), math.floor(y * src.h / 16))
			if c ~= nil then
				im:pixel(x, y, c)
			end
		end
	end
	return im
end

function tile_color(name)
	local c = TILE_COLOR[name]
	if c ~= nil then
		return c
	end
	local src = tex(name)
	if src ~= nil then
		c = src:get(math.floor(src.w / 2), math.floor(src.h / 2))
	end
	if c == nil then
		c = "808080"
	end
	TILE_COLOR[name] = c
	return c
end

-- BLOCK draws each tile as its cube; SMOOTH meshes the palette's tiles
-- together with marching cubes (tset), slopes and corners. Standalone only:
-- over an app, the app's own tset decides how its tiles look.
function look_cycle()
	if T.look == "BLOCK" then
		T.look = "SMOOTH"
	else
		T.look = "BLOCK"
	end
	tset_update()
	say(T.look .. " TILES")
end

function tset_update()
	if OVERLAY then
		return
	end
	if T.look == "SMOOTH" then
		local all = {}
		for name, look in pairs(TILE_LOOK) do
			all[#all + 1] = name
		end
		tset("tc", all, { look = "smooth" })
	else
		tset("tc")
	end
end

function brush_cycle()
	T.size = T.size % 3 + 1
	say("BRUSH " .. T.size)
end

-- ---------------------------------------------------------------- keys

function keys()
	local ctrl = key("ctrl")
	local shift = key("shift")
	if ctrl then
		if key("z", true) then
			if shift then redo() else undo() end
		elseif key("y", true) then
			redo()
		elseif key("s", true) then
			dialog_open("save")
		end
		return
	end
	if key("b", true) or key("d", true) then tool_set("draw") end
	if key("e", true) then tool_set("erase") end
	if key("f", true) then tool_set("fill") end
	if key("i", true) then tool_set("pick") end
	if key("q", true) then
		T.size = T.size - 1
		if T.size < 1 then T.size = 1 end
		say("BRUSH " .. T.size)
	end
	if key("w", true) then
		T.size = T.size + 1
		if T.size > 3 then T.size = 3 end
		say("BRUSH " .. T.size)
	end
	for i = 1, 9 do
		if key(tostring(i), true) then
			pal_pick(i)
		end
	end
	if key("rbracket", true) or key("pageup", true) then layer_step(1) end
	if key("lbracket", true) or key("pagedown", true) then layer_step(-1) end
	if key("=", true) or key("+", true) then cam_zoom(0.8) end
	if key("-", true) then cam_zoom(1.25) end
	if key("home", true) then cam_fit() end
	if key("tab", true) and not OVERLAY then look_cycle() end
	if key("up", true) then cam_orbit(0, 0.03) end
	if key("down", true) then cam_orbit(0, -0.03) end
	if key("left", true) then cam_orbit(-0.03, 0) end
	if key("right", true) then cam_orbit(0.03, 0) end
	if key("escape", true) and OVERLAY then
		leave_ask()
	end
end

-- ------------------------------------------------------------- pointer

-- The first tile along a ray from the camera (the cell, its name), walking
-- the grid cell by cell (Amanatides-Woo).
function ray_first(dx, dy, dz)
	local o = { C.x, C.y, C.z }
	local d = { dx, dy, dz }
	local c = { math.floor(o[1]), math.floor(o[2]), math.floor(o[3]) }
	local step, tmax, tdelta = { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }
	for i = 1, 3 do
		if d[i] > 0 then
			step[i] = 1
			tmax[i] = (c[i] + 1 - o[i]) / d[i]
			tdelta[i] = 1 / d[i]
		elseif d[i] < 0 then
			step[i] = -1
			tmax[i] = (o[i] - c[i]) / -d[i]
			tdelta[i] = -1 / d[i]
		else
			tmax[i] = 1000000
			tdelta[i] = 1000000
		end
	end
	for n = 1, 400 do
		local name = map_get(c[1], c[2], c[3])
		if name ~= nil then
			return c, name
		end
		local i = 1
		if tmax[2] < tmax[i] then i = 2 end
		if tmax[3] < tmax[i] then i = 3 end
		c[i] = c[i] + step[i]
		tmax[i] = tmax[i] + tdelta[i]
	end
	return nil, nil
end

-- Paint the brush at a cell with the tool (draw or erase).
function paint_at(c)
	local name = nil
	if T.tool == "draw" then
		name = PAL.names[PAL.sel]
		if name == nil then
			return
		end
	end
	local cells = brush_cells(c, T.size)
	for i = 1, #cells do
		local k = cells[i]
		W_set(name, k[1], k[2], k[3])
	end
end

-- Paint every cell on the line from a to b in the plane, so a fast stroke
-- has no gaps.
function paint_line(a, b)
	local a1, a2 = plane_axes(AXIS)
	local du, dv = b[a1] - a[a1], b[a2] - a[a2]
	local n = abs(du)
	if abs(dv) > n then n = abs(dv) end
	if n == 0 then
		paint_at(b)
		return
	end
	for i = 1, n do
		local c = { a[1], a[2], a[3] }
		c[a1] = a[a1] + math.floor(du * i / n + 0.5)
		c[a2] = a[a2] + math.floor(dv * i / n + 0.5)
		paint_at(c)
	end
end

-- One press, drag and release of the pointer. Called every frame.
function pointer(m)
	local gx, gy = m.x * VW, m.y * VH
	local press1 = m.m1 and not PTR.m1
	local press2 = m.m2 and not PTR.m2
	local press3 = m.m3 and not PTR.m3
	local over = hud_hit(gx, gy)
	if UI.dialog ~= nil and over ~= nil and not over.dlg then
		over = nil
	end
	UI.hover = over

	if press1 then
		PTR.ui = over ~= nil or UI.dialog ~= nil
		if over ~= nil then
			over.act()
		end
	end

	-- the camera: right drag orbits, middle (or shift + right) pans, wheel zooms
	local dx, dy = m.x - PTR.x, m.y - PTR.y
	if PTR.mode == nil then
		if press2 and over == nil then
			PTR.mode = "orbit"
			if key("shift") then PTR.mode = "pan" end
		elseif press3 and over == nil then
			PTR.mode = "pan"
		elseif press1 and not PTR.ui and T.tool == "move" then
			PTR.mode = "orbit1"
		end
	end
	if PTR.mode == "orbit" and m.m2 or PTR.mode == "orbit1" and m.m1 then
		if dx ~= 0 or dy ~= 0 then cam_orbit(dx, dy) end
	elseif PTR.mode == "pan" and (m.m3 or m.m2) then
		if dx ~= 0 or dy ~= 0 then cam_pan(dx, dy) end
	else
		PTR.mode = nil
	end
	if m.scroll ~= nil and m.scroll ~= 0 and UI.dialog == nil then
		cam_zoom(pow(0.88, m.scroll))
	end

	-- the cell under the pointer, on the draw layer
	local cell = nil
	if over == nil and UI.dialog == nil and m.vx ~= nil then
		cell = plane_cell(m.vx, m.vy, m.vz)
	end
	UI.last_cell = cell

	-- the tool
	if press1 and not PTR.ui and PTR.mode == nil then
		local t = T.tool
		if t == "draw" or t == "erase" then
			stroke_begin()
			PTR.stroke = true
			PTR.last = cell
			if cell ~= nil then paint_at(cell) end
		elseif t == "fill" and cell ~= nil then
			local name = PAL.names[PAL.sel]
			local lo1, hi1, lo2, hi2 = grid_window()
			stroke_begin()
			local n = flood(name, cell[1], cell[2], cell[3], AXIS, lo1, hi1, lo2, hi2)
			stroke_end()
			say("FILLED " .. n)
		elseif t == "pick" then
			pick_at(m)
		end
	elseif PTR.stroke and m.m1 then
		if cell ~= nil then
			if PTR.last == nil then
				paint_at(cell)
			elseif cell[1] ~= PTR.last[1] or cell[2] ~= PTR.last[2] or cell[3] ~= PTR.last[3] then
				paint_line(PTR.last, cell)
			end
			PTR.last = cell
		end
	end
	if PTR.stroke and not m.m1 then
		PTR.stroke = false
		PTR.last = nil
		stroke_end()
	end

	local show = cell
	if T.tool == "pick" or T.tool == "move" or PTR.mode ~= nil then
		show = nil
	end
	local n = T.size
	if T.tool == "fill" then n = 1 end
	cursor_show(show, n, T.tool == "erase")

	PTR.m1 = m.m1
	PTR.m2 = m.m2
	PTR.m3 = m.m3
	PTR.x = m.x
	PTR.y = m.y
end

-- PICK: the tile the pointer is on becomes the brush, and the draw layer
-- moves to it.
function pick_at(m)
	if m.vx == nil then
		return
	end
	local c, name = ray_first(m.vx, m.vy, m.vz)
	if c == nil then
		say("NO TILE THERE")
		return
	end
	pal_select_name(name)
	P[AXIS] = c[AXIS]
	GRID.dirty = true
	T.tool = "draw"
	say("PICKED " .. string.upper(name))
end

-- Two fingers: pinch to zoom, drag together to pan. True while they own the
-- input (a stroke the first finger began is ended).
function gesture(m)
	local t = touches()
	if TOUCH_FAKE ~= nil then
		t = TOUCH_FAKE
	end
	if t == nil or #t < 2 then
		if GEST ~= nil then
			GEST = nil
			-- the first finger is still the mouse: wait for it to lift
			PTR.m1 = true
		end
		return false
	end
	local cx, cy = (t[1].x + t[2].x) / 2, (t[1].y + t[2].y) / 2
	local d = sqrt((t[1].x - t[2].x) * (t[1].x - t[2].x) + (t[1].y - t[2].y) * (t[1].y - t[2].y))
	if GEST == nil then
		if PTR.stroke then
			PTR.stroke = false
			PTR.last = nil
			stroke_end()
		end
		cursor_show(nil, 1, false)
	else
		if d > 0.01 then
			cam_zoom(GEST.d / d)
		end
		cam_pan(cx - GEST.cx, cy - GEST.cy)
	end
	GEST = { cx = cx, cy = cy, d = d }
	return true
end
