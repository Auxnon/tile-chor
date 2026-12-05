-- The orbit camera and the draw plane.
--
-- The camera orbits a target point. Whichever world axis it looks most
-- along is the draw axis: the plane you paint on is the layer of cells at
-- the cursor's coordinate on that axis (P), and UP / DOWN move P along it.
-- Look down at the ground (along -z) and UP / DOWN step through heights;
-- look along x and they step through x slices.

C = { tx = 0, ty = 0, tz = 0, yaw = -2.2, pitch = -0.75, dist = 22, x = 0, y = 0, z = 0, fx = 0, fy = 0, fz = 0 }
-- the cursor cell: its coordinate on the draw axis is the layer drawn on
P = { 0, 0, 0 }
AXIS = 3 -- 1 x, 2 y, 3 z
AXIS_NAME = { "X", "Y", "Z" }
DIST_MIN = 3
DIST_MAX = 160

function cam_apply()
	if C.pitch > 1.55 then C.pitch = 1.55 end
	if C.pitch < -1.55 then C.pitch = -1.55 end
	if C.dist < DIST_MIN then C.dist = DIST_MIN end
	if C.dist > DIST_MAX then C.dist = DIST_MAX end
	local cp = cos(C.pitch)
	C.fx = cp * cos(C.yaw)
	C.fy = cp * sin(C.yaw)
	C.fz = sin(C.pitch)
	C.x = C.tx - C.fx * C.dist
	C.y = C.ty - C.fy * C.dist
	C.z = C.tz - C.fz * C.dist
	cam({ pos = { C.x, C.y, C.z }, rot = { C.yaw, C.pitch } })
	-- the axis the view runs most along
	local ax, ay, az = abs(C.fx), abs(C.fy), abs(C.fz)
	local a = 3
	if ax > ay and ax > az then
		a = 1
	elseif ay > az then
		a = 2
	end
	if a ~= AXIS then
		AXIS = a
		GRID.dirty = true
	end
	GRID.moved = true
end

-- The view's direction along the draw axis: -1 looking toward lower
-- coordinates (down at the ground), 1 toward higher.
function axis_sign()
	local f = C.fz
	if AXIS == 1 then
		f = C.fx
	elseif AXIS == 2 then
		f = C.fy
	end
	if f < 0 then
		return -1
	end
	return 1
end

-- The other two axes of the plane, in order.
function plane_axes(ax)
	if ax == 1 then
		return 2, 3
	elseif ax == 2 then
		return 1, 3
	end
	return 1, 2
end

-- Where the grid sits along the draw axis: the far face of the layer, so a
-- painted tile stands on it as seen from the camera.
function plane_at()
	if axis_sign() < 0 then
		return P[AXIS]
	end
	return P[AXIS] + 1
end

-- The cell of the draw layer under a ray from the camera, or nil.
function plane_cell(dx, dy, dz)
	local o = { C.x, C.y, C.z }
	local d = { dx, dy, dz }
	if abs(d[AXIS]) < 0.0001 then
		return nil
	end
	local t = (plane_at() - o[AXIS]) / d[AXIS]
	if t <= 0 then
		return nil
	end
	local c = { 0, 0, 0 }
	for i = 1, 3 do
		c[i] = math.floor(o[i] + d[i] * t)
	end
	c[AXIS] = P[AXIS]
	return c
end

-- Step the draw layer along its axis: +1 up (toward higher coordinates).
function layer_step(n)
	P[AXIS] = P[AXIS] + n
	-- the camera follows, so the layer stays where it was on screen
	if AXIS == 1 then
		C.tx = C.tx + n
	elseif AXIS == 2 then
		C.ty = C.ty + n
	else
		C.tz = C.tz + n
	end
	cam_apply()
	GRID.dirty = true
	say("LAYER " .. AXIS_NAME[AXIS] .. " " .. P[AXIS])
end

function cam_orbit(dx, dy)
	C.yaw = C.yaw - dx * 4
	C.pitch = C.pitch + dy * 3
	cam_apply()
end

-- Pan in the screen plane, by a fraction of the screen.
function cam_pan(dx, dy)
	local s = C.dist * 0.9
	-- the view's right (forward x up) and up vectors; the scene follows the
	-- finger, so the target moves against the drag
	local rx, ry = sin(C.yaw), -cos(C.yaw)
	local ux = -sin(C.pitch) * cos(C.yaw)
	local uy = -sin(C.pitch) * sin(C.yaw)
	local uz = cos(C.pitch)
	C.tx = C.tx - rx * dx * s + ux * dy * s
	C.ty = C.ty - ry * dx * s + uy * dy * s
	C.tz = C.tz + uz * dy * s
	cam_apply()
end

function cam_zoom(f)
	C.dist = C.dist * f
	cam_apply()
end

-- Look at the map: its middle, far enough back to see it whole.
function cam_fit()
	local b = map_bounds()
	if b == nil then
		C.tx = P[1] + 0.5
		C.ty = P[2] + 0.5
		C.tz = P[3]
		C.dist = 22
	else
		C.tx = b.x + b.w / 2
		C.ty = b.y + b.h / 2
		C.tz = b.z + b.d / 2
		local r = b.w
		if b.h > r then r = b.h end
		if b.d > r then r = b.d end
		C.dist = r * 1.6 + 6
	end
	-- held upright, the view is narrow: back off so the width still fits
	local a = attr()
	if a ~= nil and a.aspect ~= nil and a.aspect > 0 and a.aspect < 1 then
		C.dist = C.dist / a.aspect
	end
	cam_apply()
end

-- Overlay: start from the app's camera, orbiting a point ahead of it.
function cam_from_app()
	local v = app.view()
	if v == nil then
		cam_apply()
		return
	end
	C.yaw = v.yaw
	C.pitch = v.pitch
	C.dist = 14
	local cp = cos(v.pitch)
	C.tx = v.x + cp * cos(v.yaw) * C.dist
	C.ty = v.y + cp * sin(v.yaw) * C.dist
	C.tz = v.z + sin(v.pitch) * C.dist
	cam_apply()
	-- the cursor starts on the ground under the target, or on the map
	P[1] = math.floor(C.tx)
	P[2] = math.floor(C.ty)
	P[3] = math.floor(C.tz)
	if MAP.n > 0 then
		P[3] = MAP.hz
	end
end
