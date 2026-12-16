-- Sunrise, sunset and civil twilight (pure Lua, safe in 32-bit floats).

Sun = {}

local sin <const>, cos <const>, RAD <const> = math.sin, math.cos, math.pi / 180

-- Declination (radians) and equation of time (minutes) at `d` days since 2000-01-01 00:00 UTC.
local function position(d)
	local n = d - 0.5
	local g = ((357.528 + 0.9856003 * n) % 360) * RAD
	local L = (280.460 + 0.9856474 * n) % 360
	local lam = (L + 1.915 * sin(g) + 0.020 * sin(2 * g)) * RAD
	local eps = 23.437 * RAD
	local ra = math.atan(cos(eps) * sin(lam), cos(lam)) / RAD
	local eq = (L - ra + 180) % 360 - 180
	return math.asin(sin(eps) * sin(lam)), eq * 4
end

-- Seconds relative to 00:00 UTC of day d at which the sun crosses `altitude`
-- degrees, on the rising (dir=-1) or setting (dir=1) side of that day's local
-- solar noon. nil when it never does.
local function crossing(d, lat, lon, altitude, dir)
	local hours = 12 - lon / 15
	local phi = lat * RAD
	local dec, eq, H
	for _ = 1, 3 do
		dec, eq = position(d + hours / 24)
		local c = (sin(altitude * RAD) - sin(phi) * sin(dec)) / (cos(phi) * cos(dec))
		if c < -1 or c > 1 then return nil, c end
		H = math.acos(c) / RAD
		hours = 12 - lon / 15 - eq / 60 + dir * H / 15
	end
	return math.floor(hours * 3600 + 0.5)
end

-- Events belonging to the local solar day containing UTC day d's solar noon.
-- The second result is true when the sun never sets that day.
function Sun.events(d, lat, lon)
	local out, base = {}, d * 86400
	local function add(kind, altitude, dir)
		local s = crossing(d, lat, lon, altitude, dir)
		if s then out[#out + 1] = { t = base + s, kind = kind } end
	end
	add("firstlight", -6, -1)
	add("sunrise", -0.833, -1)
	add("sunset", -0.833, 1)
	add("lastlight", -6, 1)
	local _, c = crossing(d, lat, lon, -0.833, -1)
	return out, c ~= nil and c < -1
end
