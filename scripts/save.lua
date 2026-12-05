-- Saving, three ways:
--
--   CHUNK       the map as a .chunk file (chnk:save), which a game loads
--               with chnk('name') and places with tile(c, x, y, z)
--   TILES PNG   a picture of the tiles themselves: the map seen straight
--               down the draw axis, each cell its tile's texture
--   RENDER PNG  the scene as the camera sees it, without the HUD, grid or
--               cursor (snap)
--
-- Standalone, files go in the editor's own folder: chunks in assets/ (so
-- they load as chnk('name') next time), pictures in exports/. As an
-- overlay everything goes in the app's assets/, where the app loads it.

SAVE = { snap_at = -1, snap_path = nil, restore_at = nil }

function save_dir_label()
	if OVERLAY then
		return "THE APP'S ASSETS"
	end
	return "ASSETS/ AND EXPORTS/"
end

function save_name()
	if UI.name == "" then
		UI.name = "map"
	end
	return UI.name
end

-- Returns whether it was written (or, for a render, queued).
function save_as(kind)
	local name = save_name()
	local ok, where = false, ""
	if kind == "chunk" then
		ok, where = save_chunk(name)
	elseif kind == "tiles" then
		ok, where = save_tiles_png(name)
	elseif kind == "render" then
		ok, where = save_render(name)
	end
	if ok then
		dialog_close()
		say("SAVED " .. string.upper(where))
	elseif where ~= "" then
		say(where)
	else
		say("COULDN'T SAVE")
	end
	return ok
end

function save_chunk(name)
	local c, b = map_chunk()
	if c == nil then
		return false, "NOTHING TO SAVE"
	end
	local path = "assets/" .. name .. ".chunk"
	local ok
	if OVERLAY then
		ok = app.chnk(c, path)
	else
		ok = c:save(path)
	end
	if ok then
		MAP.dirty = false
		SAVE.last = { name = name, x = b.x, y = b.y, z = b.z }
		print("tile-chor: saved " .. path .. " at " .. b.x .. " " .. b.y .. " " .. b.z)
		return ok, path .. " AT " .. b.x .. " " .. b.y .. " " .. b.z
	end
	return ok, path
end

-- The cell seen first along the draw axis from the camera's side, for each
-- column of the map's box: a top-down picture when looking at the ground.
function tiles_picture()
	local b = map_bounds()
	if b == nil then
		return nil
	end
	local lo = { b.x, b.y, b.z }
	local size = { b.w, b.h, b.d }
	local a1, a2 = plane_axes(AXIS)
	local w, h = size[a1], size[a2]
	local depth = size[AXIS]
	local from_high = axis_sign() < 0
	-- each cell 16 pixels, smaller for a big map so the png stays under 2048
	local px = 16
	while (w * px > 2048 or h * px > 2048) and px > 1 do
		px = math.floor(px / 2)
	end
	local im = img(w * px, h * px, "00000000")
	local thumbs = {}
	for i = 0, w - 1 do
		for j = 0, h - 1 do
			local found = nil
			for k = 0, depth - 1 do
				local d = k
				if from_high then
					d = depth - 1 - k
				end
				local c = { 0, 0, 0 }
				c[a1] = lo[a1] + i
				c[a2] = lo[a2] + j
				c[AXIS] = lo[AXIS] + d
				found = map_get(c[1], c[2], c[3])
				if found ~= nil then
					break
				end
			end
			if found ~= nil then
				-- higher v is up the picture, as on the ground seen from above
				local x, y = i * px, (h - 1 - j) * px
				if px == 16 then
					local t = thumbs[found]
					if t == nil then
						t = tile_thumb(found)
						thumbs[found] = t
					end
					im:blit(t, x, y)
				else
					im:rect(x, y, px, px, tile_color(found))
				end
			end
		end
	end
	return im
end

function save_tiles_png(name)
	local im = tiles_picture()
	if im == nil then
		return false, "NOTHING TO SAVE"
	end
	tex("tc_export", im)
	local path
	local ok
	if OVERLAY then
		path = "assets/" .. name .. "_tiles.png"
		ok = app.png("tc_export", path)
	else
		path = "exports/" .. name .. "_tiles.png"
		ok = io.png("tc_export", path)
	end
	return ok, path
end

-- A render: hide the grid and cursor this frame, take the picture on the
-- next (snap saves the frame after it's called, without the gui), and bring
-- them back a few frames after that (save_tick).
function save_render(name)
	if OVERLAY and INFO.packed then
		return false, "PACKED APP: NOWHERE TO SAVE"
	end
	local path
	if OVERLAY then
		path = "assets/" .. name .. ".png"
	else
		path = "exports/" .. name .. ".png"
	end
	GRID.hidden = true
	grid_tick()
	SAVE.snap_path = path
	SAVE.snap_at = FRAME + 1
	return true, path
end

function save_tick()
	if SAVE.snap_path ~= nil and FRAME >= SAVE.snap_at then
		local path = SAVE.snap_path
		SAVE.snap_path = nil
		local ok
		if OVERLAY then
			ok = app.snap(path)
		else
			ok = snap(path)
		end
		if not ok then
			say("COULDN'T SAVE " .. string.upper(path))
		end
		SAVE.restore_at = FRAME + 3
	end
	if SAVE.restore_at ~= nil and FRAME >= SAVE.restore_at then
		SAVE.restore_at = nil
		GRID.hidden = false
		GRID.moved = true
	end
end
