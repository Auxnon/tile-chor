-- Over tests/game: reads its tiles, paints a row into its world, checks the
-- game's world has it (app.chnk), saves into its assets/ and undoes.
TT = { f = 0 }

function TEST_HOOK(dt)
	TT.f = TT.f + 1
	local f = TT.f
	if f == 5 then
		print("TEST overlay", OVERLAY, "tiles", MAP.n, "palette", #PAL.names)
	end
	if f == 10 then
		pal_select_name("lamp")
		stroke_begin()
		for x = -4, 4 do
			W_set("lamp", x, -2, 1)
		end
		stroke_end()
	end
	if f == 20 then
		local c = app.chnk(-4, -2, 1, 9, 1, 1)
		print("TEST the game has the row", #c:list(), "of 9")
	end
	if f == 30 then UI.name = "level" print("TEST chunk", save_as("chunk")) end
	if f == 40 then print("TEST tiles png", save_as("tiles")) end
	if f == 50 then print("TEST render png", save_as("render")) end
	if f == 80 then
		undo()
		print("TEST after undo the game has", #app.chnk(-4, -2, 1, 9, 1, 1):list())
	end
end
