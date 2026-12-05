-- The map: M is every tile the editor knows of ("x,y,z" -> name), and every
-- change goes through W.set, which writes it into the world as well:
--
--   standalone   the editor's own world, with tile()
--   overlay      the app's world, live, with app.chnk(c, x, y, z)
--
-- Keeping M in Lua is what makes undo, the tiles png and the chunk's bounds
-- cheap, and the same code serves both modes.

M = {}
MAP = { n = 0, lx = 0, ly = 0, lz = 0, hx = -1, hy = -1, hz = -1, dirty = false }
-- undo: a list of strokes, each a list of {x, y, z, before, after}
UNDO = { done = {}, undone = {}, cur = nil }
-- overlay: one-cell chunks by name ('' clears), made once each
CELL = {}

function key3(x, y, z)
	return x .. "," .. y .. "," .. z
end

function map_reset()
	M = {}
	MAP.n = 0
	MAP.hx = -1
	MAP.lx = 0
	UNDO.done = {}
	UNDO.undone = {}
	UNDO.cur = nil
end

function map_grow(x, y, z)
	if MAP.hx < MAP.lx then
		MAP.lx = x
		MAP.ly = y
		MAP.lz = z
		MAP.hx = x
		MAP.hy = y
		MAP.hz = z
		return
	end
	if x < MAP.lx then MAP.lx = x end
	if y < MAP.ly then MAP.ly = y end
	if z < MAP.lz then MAP.lz = z end
	if x > MAP.hx then MAP.hx = x end
	if y > MAP.hy then MAP.hy = y end
	if z > MAP.hz then MAP.hz = z end
end

-- The tight box round every tile, worked out again (after erasing, the
-- grown box can be too big). nil when the map is empty.
function map_bounds()
	local first = true
	local lx, ly, lz, hx, hy, hz = 0, 0, 0, 0, 0, 0
	for k, name in pairs(M) do
		local x, y, z = key_split(k)
		if first then
			lx, ly, lz, hx, hy, hz = x, y, z, x, y, z
			first = false
		else
			if x < lx then lx = x end
			if y < ly then ly = y end
			if z < lz then lz = z end
			if x > hx then hx = x end
			if y > hy then hy = y end
			if z > hz then hz = z end
		end
	end
	if first then
		return nil
	end
	return { x = lx, y = ly, z = lz, w = hx - lx + 1, h = hy - ly + 1, d = hz - lz + 1 }
end

function key_split(k)
	local a = string.find(k, ",")
	local b = string.find(k, ",", a + 1)
	return tonumber(string.sub(k, 1, a - 1)), tonumber(string.sub(k, a + 1, b - 1)), tonumber(string.sub(k, b + 1))
end

function map_get(x, y, z)
	return M[key3(x, y, z)]
end

-- Write one cell into the world, nothing else.
function world_put(name, x, y, z)
	if OVERLAY then
		local n = name or ""
		local c = CELL[n]
		if c == nil then
			c = chnk({ n })
			CELL[n] = c
		end
		app.chnk(c, x, y, z)
	elseif name == nil then
		tile(nil, x, y, z)
	else
		tile(name, x, y, z)
	end
end

-- Set (or with nil, clear) a cell: the map, the world and the open stroke.
function W_set(name, x, y, z)
	local k = key3(x, y, z)
	local before = M[k]
	if before == name then
		return false
	end
	M[k] = name
	if before == nil then
		MAP.n = MAP.n + 1
	elseif name == nil then
		MAP.n = MAP.n - 1
	end
	if name ~= nil then
		map_grow(x, y, z)
	end
	world_put(name, x, y, z)
	MAP.dirty = true
	if UNDO.cur ~= nil then
		local s = UNDO.cur
		s[#s + 1] = { x, y, z, before, name }
	end
	return true
end

-- A stroke is one undo step, however many cells it touches.
function stroke_begin()
	if UNDO.cur == nil then
		UNDO.cur = {}
	end
end

function stroke_end()
	local s = UNDO.cur
	UNDO.cur = nil
	if s ~= nil and #s > 0 then
		UNDO.done[#UNDO.done + 1] = s
		UNDO.undone = {}
		if #UNDO.done > 200 then
			table.remove(UNDO.done, 1)
		end
	end
end

function undo()
	stroke_end()
	local s = UNDO.done[#UNDO.done]
	if s == nil then
		say("NOTHING TO UNDO")
		return
	end
	UNDO.done[#UNDO.done] = nil
	for i = #s, 1, -1 do
		local c = s[i]
		W_set(c[4], c[1], c[2], c[3])
	end
	UNDO.undone[#UNDO.undone + 1] = s
	say("UNDO")
end

function redo()
	stroke_end()
	local s = UNDO.undone[#UNDO.undone]
	if s == nil then
		say("NOTHING TO REDO")
		return
	end
	UNDO.undone[#UNDO.undone] = nil
	for i = 1, #s do
		local c = s[i]
		W_set(c[5], c[1], c[2], c[3])
	end
	UNDO.done[#UNDO.done + 1] = s
	say("REDO")
end

-- Overlay: start from the tiles the app has placed right now.
function map_from_app()
	map_reset()
	local c = app.chnk()
	if c == nil then
		return 0
	end
	local cells = c:list()
	for i = 1, #cells do
		local t = cells[i]
		local x, y, z = c.x + t.x, c.y + t.y, c.z + t.z
		M[key3(x, y, z)] = t.name
		MAP.n = MAP.n + 1
		map_grow(x, y, z)
	end
	MAP.dirty = false
	return MAP.n
end

-- Everything on the map as one chunk: the tight box, empty cells cleared, so
-- placing it puts back exactly this. nil for an empty map.
function map_chunk()
	local b = map_bounds()
	if b == nil then
		return nil, nil
	end
	-- rows as the region table chnk() takes: layers[z][y][x]
	local layers = {}
	for z = 1, b.d do
		local rows = {}
		for y = 1, b.h do
			local row = {}
			for x = 1, b.w do
				local n = M[key3(b.x + x - 1, b.y + y - 1, b.z + z - 1)]
				if n == nil then
					n = ""
				end
				row[x] = n
			end
			rows[y] = row
		end
		layers[z] = rows
	end
	return chnk(layers), b
end

-- Fill the 2D region of the draw plane that's 4-connected to (x, y, z) and
-- holds the same tile as it, with `name`, inside the grid's window.
function flood(name, x, y, z, ax, lo1, hi1, lo2, hi2)
	local target = map_get(x, y, z)
	if target == name then
		return 0
	end
	local a1, a2 = plane_axes(ax)
	local start = { x, y, z }
	local seen = {}
	local queue = { start }
	local qi = 1
	local n = 0
	while qi <= #queue and n < 4096 do
		local c = queue[qi]
		qi = qi + 1
		local k = key3(c[1], c[2], c[3])
		if not seen[k] and M[k] == target and c[a1] >= lo1 and c[a1] <= hi1 and c[a2] >= lo2 and c[a2] <= hi2 then
			seen[k] = true
			W_set(name, c[1], c[2], c[3])
			n = n + 1
			for d = 1, 4 do
				local nc = { c[1], c[2], c[3] }
				if d == 1 then nc[a1] = nc[a1] + 1 end
				if d == 2 then nc[a1] = nc[a1] - 1 end
				if d == 3 then nc[a2] = nc[a2] + 1 end
				if d == 4 then nc[a2] = nc[a2] - 1 end
				queue[#queue + 1] = nc
			end
		end
	end
	return n
end

-- Clear every tile (into the open stroke, so it can be undone).
function map_clear()
	local keys = {}
	for k, name in pairs(M) do
		keys[#keys + 1] = k
	end
	for i = 1, #keys do
		local x, y, z = key_split(keys[i])
		W_set(nil, x, y, z)
	end
end

-- The i-th palette tile, wrapping round a short palette.
function pal_at(i)
	local pal = PAL.names
	return pal[((i - 1) % #pal) + 1]
end

-- The starter maps (standalone). They replace what's there and can be undone.
function map_preset(which)
	stroke_begin()
	map_clear()
	local p = pal_at
	if which == "FLOOR" then
		for y = -8, 7 do
			for x = -8, 7 do
				W_set(p(1), x, y, 0)
			end
		end
	elseif which == "ISLAND" then
		for y = -10, 9 do
			for x = -10, 9 do
				local d = math.sqrt((x + 0.5) * (x + 0.5) + (y + 0.5) * (y + 0.5))
				if d < 5 then
					W_set(p(1), x, y, 0)
					W_set(p(2), x, y, -1)
				elseif d < 7 then
					W_set(p(4), x, y, -1)
				elseif d < 10 then
					W_set(p(5), x, y, -1)
				end
			end
		end
		W_set(p(6), 0, 0, 1)
		W_set(p(6), 0, 0, 2)
		W_set(p(7), 0, 0, 3)
		W_set(p(7), 1, 0, 3)
		W_set(p(7), -1, 0, 3)
		W_set(p(7), 0, 1, 3)
		W_set(p(7), 0, -1, 3)
		W_set(p(7), 0, 0, 4)
	elseif which == "HILLS" then
		for y = -10, 9 do
			for x = -10, 9 do
				local h = math.floor(2.2 + 1.6 * sin(x * 0.45) + 1.4 * cos(y * 0.38 + x * 0.1))
				for z = 0, h do
					local n = p(2)
					if z == h then
						n = p(1)
					end
					if z < h - 2 then
						n = p(3)
					end
					W_set(n, x, y, z)
				end
			end
		end
	elseif which == "ROOM" then
		for y = -5, 5 do
			for x = -6, 6 do
				W_set(p(4), x, y, 0)
				local edge = x == -6 or x == 6 or y == -5 or y == 5
				if edge then
					for z = 1, 3 do
						if not (y == -5 and x == 0 and z < 3) then
							W_set(p(2), x, y, z)
						end
					end
				end
			end
		end
	end
	stroke_end()
	MAP.dirty = false
	say(which .. " MAP")
end
