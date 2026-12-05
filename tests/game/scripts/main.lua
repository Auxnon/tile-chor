function main()
	attr({ title = "game", modernize = 1 })
	sky:fill("6a8cc0")
	tex("rock", img(16, 16, "7a7a80"))
	local m = img(16, 16, "3f8a3a")
	m:rect(0, 0, 8, 8, "2f6a2a")
	m:rect(8, 8, 8, 8, "2f6a2a")
	tex("moss", m)
	tex("lamp", img(16, 16, "ffd040"))
	local floor = {}
	for y = 1, 12 do
		floor[y] = {}
		for x = 1, 12 do floor[y][x] = "moss" end
	end
	tile(floor, -6, -6, 0)
	for z = 1, 3 do
		for x = -6, 5 do tile("rock", x, 5, z) end
	end
	tile("lamp", 0, 0, 1)
	cam({ pos = { -10, -12, 9 }, rot = { 0.85, -0.5 } })
end
function loop() end
