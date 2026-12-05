-- The draw plane's grid and the cursor, as line meshes (mod's line form).
--
-- One grid model per axis, G cells square, rebuilt only when G changes
-- (zooming out widens it); the entity is moved to follow the camera's
-- target on the plane. The cursor is a box the brush's size, one model per
-- axis, size and tool, made the first time it's needed.

GRID = { dirty = true, moved = true, g = 0, ent = nil, cur = nil, cur_name = "", hidden = false }
HIDE = -100000
-- line meshes are built this much larger and the entity shrunk to match, for
-- finer vertex precision (model vertices pack at 1/16 unit)
LS = 4

-- A tiny palette texture the lines take their colours from.
UI_COLORS = { "6a7280", "c8d0dc", "ffd23f", "ff5a4a", "5ad1ff", "8bff7a" }
function ui_tex_init()
	local im = img(8, 1, "000000")
	for i = 1, #UI_COLORS do
		im:pixel(i - 1, 0, UI_COLORS[i])
	end
	tex("tc_ui", im)
end
function ui_uv(i)
	return { (i - 0.5) / 8, 0.5 }
end

-- A point in the plane's (u, v, w) coordinates as world (x, y, z), for axis ax.
function plane_pt(ax, u, v, w)
	if ax == 1 then
		return { w * LS, u * LS, v * LS }
	elseif ax == 2 then
		return { u * LS, w * LS, v * LS }
	end
	return { u * LS, v * LS, w * LS }
end

function grid_model(ax, g)
	local l, lu = {}, {}
	for i = 0, g do
		local c = 1
		if i % 8 == 0 then
			c = 2
		end
		l[#l + 1] = plane_pt(ax, i, 0, 0)
		l[#l + 1] = plane_pt(ax, i, g, 0)
		lu[#lu + 1] = ui_uv(c)
		l[#l + 1] = plane_pt(ax, 0, i, 0)
		l[#l + 1] = plane_pt(ax, g, i, 0)
		lu[#lu + 1] = ui_uv(c)
	end
	mod("tc_grid" .. ax, { l = l, lu = lu, lw = 0.025 * LS, t = "tc_ui" })
end

-- A wire box n x n cells across the plane and one deep, in colour c.
function cursor_model(name, ax, n, c)
	local e = 0.04
	local lo, hi = -e, n + e
	local dlo, dhi = -e, 1 + e
	local corners = {}
	for i = 0, 7 do
		local u, v, w = lo, lo, dlo
		if i % 2 == 1 then u = hi end
		if math.floor(i / 2) % 2 == 1 then v = hi end
		if math.floor(i / 4) == 1 then w = dhi end
		corners[i] = plane_pt(ax, u, v, w)
	end
	local edges = { { 0, 1 }, { 2, 3 }, { 4, 5 }, { 6, 7 }, { 0, 2 }, { 1, 3 }, { 4, 6 }, { 5, 7 }, { 0, 4 }, { 1, 5 }, { 2, 6 }, { 3, 7 } }
	local l, lu = {}, {}
	for i = 1, #edges do
		l[#l + 1] = corners[edges[i][1]]
		l[#l + 1] = corners[edges[i][2]]
		lu[#lu + 1] = ui_uv(c)
	end
	mod(name, { l = l, lu = lu, lw = 0.05 * LS, t = "tc_ui" })
end

CURSOR_MADE = {}
function cursor_asset(ax, n, erase)
	local c, tag = 3, "d"
	if erase then
		c, tag = 4, "e"
	end
	local name = "tc_cur" .. tag .. ax .. n
	if not CURSOR_MADE[name] then
		cursor_model(name, ax, n, c)
		CURSOR_MADE[name] = true
	end
	return name
end

-- (Re)make the entities and models: at start, and on wake (a reload of the
-- app under an overlay drops every model).
function grid_init()
	ui_tex_init()
	CURSOR_MADE = {}
	GRID.g = 0
	GRID.dirty = true
	GRID.cur_name = ""
	if GRID.ent == nil then
		GRID.ent = make("tc_ui", 0, 0, HIDE, 1 / LS)
		GRID.cur = make("tc_ui", 0, 0, HIDE, 1 / LS)
		GRID.ent.unlit = true
		GRID.cur.unlit = true
	end
end

-- Size the grid to the zoom, and keep it under the camera's target.
function grid_tick()
	if GRID.hidden then
		GRID.ent.z = HIDE
		GRID.cur.z = HIDE
		return
	end
	local g = math.floor(C.dist * 1.2 / 8 + 1) * 8
	if g < 16 then g = 16 end
	if g > 96 then g = 96 end
	if g ~= GRID.g then
		GRID.g = g
		for ax = 1, 3 do
			grid_model(ax, g)
		end
		GRID.dirty = true
	end
	if GRID.dirty or GRID.moved then
		local a1, a2 = plane_axes(AXIS)
		local t = { C.tx, C.ty, C.tz }
		local o = { 0, 0, 0 }
		o[a1] = math.floor(t[a1]) - g / 2
		o[a2] = math.floor(t[a2]) - g / 2
		o[AXIS] = plane_at()
		GRID.o1 = o[a1]
		GRID.o2 = o[a2]
		local e = GRID.ent
		if GRID.dirty then
			e.asset = "tc_grid" .. AXIS
		end
		e.x = o[1]
		e.y = o[2]
		e.z = o[3]
		GRID.dirty = false
		GRID.moved = false
	end
end

-- The grid's window on the plane: cells lo..hi on its two axes (fill stays
-- inside it).
function grid_window()
	return GRID.o1, GRID.o1 + GRID.g - 1, GRID.o2, GRID.o2 + GRID.g - 1
end

-- The brush's cells round a centre cell: n x n on the plane.
function brush_cells(c, n)
	local a1, a2 = plane_axes(AXIS)
	local out = {}
	local back = math.floor((n - 1) / 2)
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local k = { c[1], c[2], c[3] }
			k[a1] = k[a1] + i - back
			k[a2] = k[a2] + j - back
			out[#out + 1] = k
		end
	end
	return out
end

function cursor_show(c, n, erase)
	local e = GRID.cur
	if c == nil or GRID.hidden then
		e.z = HIDE
		return
	end
	local name = cursor_asset(AXIS, n, erase)
	if name ~= GRID.cur_name then
		e.asset = name
		GRID.cur_name = name
	end
	local a1, a2 = plane_axes(AXIS)
	local back = math.floor((n - 1) / 2)
	local p = { c[1], c[2], c[3] }
	p[a1] = p[a1] - back
	p[a2] = p[a2] - back
	e.x = p[1]
	e.y = p[2]
	e.z = p[3]
end
