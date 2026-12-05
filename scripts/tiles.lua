-- The standalone editor's own tiles, drawn in code (an overlay ships no
-- assets, and these double as the presets), and the starter maps.
--
-- Tile names are plain words (grass, brick, ...) because they are what a
-- saved chunk stores: a game that loads the chunk draws it with its own
-- textures of those names, or with these if it copies them.

-- Palette presets: eight tiles each. A tile can be in more than one.
TILESETS = {
	{ name = "MEADOW", tiles = { "grass", "dirt", "stone", "sand", "water", "wood", "leaves", "flower" } },
	{ name = "DUNGEON", tiles = { "cobble", "brick", "moss", "plank", "lava", "gold", "dark", "bone" } },
	{ name = "TOWN", tiles = { "path", "redbrick", "roof", "wall", "glass", "hedge", "plank", "metal" } },
	{ name = "WINTER", tiles = { "snow", "ice", "pine", "rock", "frost", "water", "wood", "stone" } },
}

-- Starter maps, built by map_preset() in world.lua's terms (W.set).
MAPS = { "EMPTY", "FLOOR", "ISLAND", "HILLS", "ROOM" }

-- name -> {pattern, base, a, b}: how each tile is drawn (tex_draw)
TILE_LOOK = {
	grass = { "grass", "4f9a3a", "3d7f2d", "6cbf4a" },
	dirt = { "noise", "8a5a34", "6f4527", "a36d42" },
	stone = { "noise", "8a8d91", "6c6f74", "a6a9ad" },
	sand = { "noise", "e0c98a", "cdb271", "efdcaa" },
	water = { "water", "2f6fc0", "2a5fa8", "6aa4e8" },
	wood = { "bark", "7a5230", "5e3d22", "94683e" },
	leaves = { "noise", "2f7a34", "235e28", "4c9a3c" },
	flower = { "flower", "4f9a3a", "e85a8a", "f2d04a" },
	cobble = { "cobble", "6f7378", "50545a", "8d9196" },
	brick = { "brick", "7d7f86", "54565c", "9a9ca2" },
	moss = { "noise", "4e6b3a", "3b542b", "6a8a4a" },
	plank = { "plank", "a87a48", "7d5832", "c09060" },
	lava = { "lava", "d8481c", "a82c10", "ffb52a" },
	gold = { "metal", "d8aa2a", "a8801a", "fbe27a" },
	dark = { "noise", "2a2a33", "1e1e25", "3a3a46" },
	bone = { "noise", "e6dfc8", "c9c0a4", "f6f1e0" },
	path = { "cobble", "b59f7a", "93805e", "cfbb96" },
	redbrick = { "brick", "b0482f", "e2d6c0", "c85a3c" },
	roof = { "roof", "8a3a32", "6a2a24", "a8504a" },
	wall = { "noise", "e8e2d4", "d6cfbe", "f6f2e8" },
	glass = { "glass", "9fd2e8", "5f9ab8", "eaf8ff" },
	hedge = { "noise", "3a7a30", "2a5e22", "58a044" },
	metal = { "metal", "8e98a2", "6a737c", "c4ccd4" },
	snow = { "noise", "f2f6fa", "dfe7ef", "ffffff" },
	ice = { "glass", "a8d8f0", "7ab8dc", "e8f8ff" },
	pine = { "noise", "1f5a3a", "164a2e", "2f7a4e" },
	rock = { "cobble", "5d6168", "44474d", "7a7e85" },
	frost = { "noise", "c4dcea", "a8c6d8", "e2f0f8" },
}

-- A tiny seeded random, so the tiles look the same every run.
RNG = { s = 1 }
function rnd_seed(n)
	RNG.s = n
end
function rnd_int(n)
	RNG.s = (RNG.s * 1103515245 + 12345) % 2147483648
	return math.floor(RNG.s / 65536) % n
end

function name_seed(name)
	local h = 7
	for i = 1, #name do
		h = (h * 31 + string.byte(name, i)) % 1000003
	end
	return h
end

-- Draw one 16x16 tile picture.
function tex_draw(name)
	local look = TILE_LOOK[name]
	local im = img(16, 16, look[2])
	rnd_seed(name_seed(name))
	local kind, base, a, b = look[1], look[2], look[3], look[4]
	if kind == "noise" or kind == "grass" or kind == "flower" then
		for i = 1, 60 do
			im:pixel(rnd_int(16), rnd_int(16), a)
		end
		for i = 1, 30 do
			im:pixel(rnd_int(16), rnd_int(16), b)
		end
		if kind == "grass" then
			-- blades along the top edge
			for x = 0, 15 do
				if rnd_int(3) == 0 then
					im:pixel(x, 0, b)
					im:pixel(x, 1, b)
				end
			end
		elseif kind == "flower" then
			for i = 1, 5 do
				local x, y = 1 + rnd_int(13), 1 + rnd_int(13)
				local c = a
				if i % 2 == 0 then
					c = b
				end
				im:rect(x, y, 2, 2, c)
				im:pixel(x + 1, y + 1, "ffffff")
			end
		end
	elseif kind == "water" then
		for i = 1, 40 do
			im:pixel(rnd_int(16), rnd_int(16), a)
		end
		for y = 2, 14, 5 do
			local off = rnd_int(6)
			im:line(off, y, off + 5, y, b)
			im:line(off + 8, y + 2, off + 12, y + 2, b)
		end
	elseif kind == "brick" then
		im:fill(a)
		for row = 0, 3 do
			local y = row * 4
			local off = 0
			if row % 2 == 1 then
				off = 4
			end
			for col = -1, 2 do
				local x = col * 8 + off
				im:rect(x + 1, y + 1, 7, 3, base)
				im:pixel(x + 2, y + 1, b)
			end
		end
	elseif kind == "plank" or kind == "bark" then
		for y = 0, 15 do
			if (kind == "plank" and y % 4 == 3) then
				im:line(0, y, 15, y, a)
			end
		end
		for i = 1, 24 do
			local x, y = rnd_int(16), rnd_int(16)
			if kind == "bark" then
				im:line(x, y, x, y + 3, a)
			else
				im:line(x, y, x + 3, y, b)
			end
		end
		if kind == "plank" then
			for row = 0, 3 do
				im:pixel((row * 7 + 3) % 16, row * 4 + 1, a)
			end
		end
	elseif kind == "cobble" then
		im:fill(a)
		local stones = { { 0, 0, 6, 5 }, { 7, 0, 8, 4 }, { 0, 6, 4, 5 }, { 5, 5, 6, 6 }, { 12, 5, 4, 5 },
			{ 0, 12, 7, 4 }, { 8, 12, 8, 4 }, { 12, 0, 4, 4 } }
		for i = 1, #stones do
			local s = stones[i]
			im:rrect(s[1], s[2], s[3], s[4], 1, base)
			im:pixel(s[1] + 1, s[2] + 1, b)
		end
	elseif kind == "lava" then
		for i = 1, 70 do
			im:pixel(rnd_int(16), rnd_int(16), a)
		end
		for i = 1, 6 do
			local x, y = rnd_int(14), rnd_int(14)
			im:rect(x, y, 2 + rnd_int(2), 2, b)
		end
	elseif kind == "metal" then
		im:rect(0, 0, 16, 1, b)
		im:rect(0, 0, 1, 16, b)
		im:rect(0, 15, 16, 1, a)
		im:rect(15, 0, 1, 16, a)
		for i = 1, 4 do
			local x, y = 3, 3
			if i == 2 or i == 4 then
				x = 12
			end
			if i > 2 then
				y = 12
			end
			im:pixel(x, y, a)
			im:pixel(x - 1, y - 1, b)
		end
	elseif kind == "roof" then
		for row = 0, 3 do
			local y = row * 4
			local off = 0
			if row % 2 == 1 then
				off = 2
			end
			for col = 0, 4 do
				local x = col * 4 + off - 2
				im:rect(x, y + 3, 4, 1, a)
				im:pixel(x, y + 2, a)
				im:pixel(x + 1, y + 1, b)
			end
		end
	elseif kind == "glass" then
		im:rect(0, 0, 16, 16, a)
		im:rect(1, 1, 14, 14, base)
		im:line(3, 10, 10, 3, b)
		im:line(4, 12, 12, 4, b)
	end
	tex(name, im)
	return im
end

-- Every preset tile as a texture, and its colour for the tiles png at small
-- sizes. Once, at start.
function tiles_init()
	for name, look in pairs(TILE_LOOK) do
		tex_draw(name)
		TILE_COLOR[name] = look[2]
	end
end
TILE_COLOR = {}
