-- Standalone: draws a stroke through the real pointer code (MOUSE_FAKE),
-- steps the layer, undoes and redoes, and saves all three ways.
TT = { f = 0 }

function tt_count()
	local n = 0
	for k, v in pairs(M) do
		n = n + 1
	end
	return n
end

-- a fake pointer at screen point (x, y), its ray from the camera
function tt_mouse(x, y, down)
	local v = TT_RAY(x, y)
	MOUSE_FAKE = { x = x, y = y, m1 = down, m2 = false, m3 = false, scroll = 0, vx = v[1], vy = v[2], vz = v[3] }
end

-- the ray through a screen point, from the camera's basis and a 45 degree
-- vertical field of view
function TT_RAY(x, y)
	local a = attr()
	local aspect = a.aspect or (4 / 3)
	local th = 0.41421356
	local fx, fy, fz = C.fx, C.fy, C.fz
	local rx, ry, rz = sin(C.yaw), -cos(C.yaw), 0
	local ux = -sin(C.pitch) * cos(C.yaw)
	local uy = -sin(C.pitch) * sin(C.yaw)
	local uz = cos(C.pitch)
	local sx = (x * 2 - 1) * th * aspect
	local sy = (1 - y * 2) * th
	local dx = fx + rx * sx + ux * sy
	local dy = fy + ry * sx + uy * sy
	local dz = fz + rz * sx + uz * sy
	local l = sqrt(dx * dx + dy * dy + dz * dz)
	return { dx / l, dy / l, dz / l }
end

function TEST_HOOK(dt)
	TT.f = TT.f + 1
	local f = TT.f
	if f == 20 then
		print("TEST start tiles", tt_count(), "layer", AXIS_NAME[AXIS], P[AXIS])
		layer_step(1)
		pal_pick(2)
	end
	if f == 30 then tt_mouse(0.45, 0.55, true) end
	if f >= 31 and f <= 40 then tt_mouse(0.45 + (f - 30) * 0.02, 0.55, true) end
	if f == 41 then tt_mouse(0.65, 0.55, false) end
	if f == 45 then
		MOUSE_FAKE = nil
		print("TEST after stroke", tt_count(), "strokes", #UNDO.done)
	end
	if f == 50 then undo() print("TEST after undo", tt_count()) end
	if f == 55 then redo() print("TEST after redo", tt_count()) end
	if f == 60 then UI.name = "test" print("TEST chunk", save_as("chunk")) end
	if f == 65 then print("TEST tiles png", save_as("tiles")) end
	if f == 70 then print("TEST render png", save_as("render")) end
	if f == 100 then map_preset("HILLS") cam_fit() print("TEST hills", tt_count()) end
	if f == 120 then look_cycle() print("TEST look", T.look) end
end
