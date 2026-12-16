-- Harmonic tide prediction.
--
-- Pure Lua: shared by the app and by tools/fit.lua, so the fitted constants
-- always match the code that evaluates them.
--
-- Playdate Lua numbers are 32-bit, so absolute times are kept as INTEGER
-- seconds since 2000-01-01 00:00 UTC (a float would only resolve ~64 s), and
-- all trigonometry is done relative to the start of a UTC day.

Tide = {}

local floor <const>, sin <const>, cos <const>, sqrt <const>, atan <const> =
	math.floor, math.sin, math.cos, math.sqrt, math.atan
local RAD <const> = math.pi / 180

Tide.DAY = 86400
Tide.STEP = 900          -- seconds between cached samples
Tide.STEPS = 96          -- samples per day

-- Nodal corrections: return f*cos(u), f*sin(u) given node N and perigee p (radians).
local function fu(f, uDeg)
	return f * cos(uDeg * RAD), f * sin(uDeg * RAD)
end

local nodal = {
	one = function() return 1, 0 end,
	mm = function(N) return 1 - 0.130 * cos(N), 0 end,
	mf = function(N) return fu(1.043 + 0.414 * cos(N), -23.7 * sin(N) + 2.7 * sin(2 * N)) end,
	o1 = function(N) return fu(1.009 + 0.187 * cos(N) - 0.015 * cos(2 * N), 10.8 * sin(N) - 1.3 * sin(2 * N)) end,
	k1 = function(N) return fu(1.006 + 0.115 * cos(N) - 0.009 * cos(2 * N), -8.9 * sin(N) + 0.7 * sin(2 * N)) end,
	j1 = function(N) return fu(1.013 + 0.168 * cos(N) - 0.017 * cos(2 * N), -12.9 * sin(N) + 1.3 * sin(2 * N)) end,
	oo1 = function(N) return fu(1.103 + 0.650 * cos(N) + 0.032 * cos(2 * N), -36.7 * sin(N) + 4.0 * sin(2 * N)) end,
	m1 = function(N, p) return 2 * cos(p) + 0.4 * cos(p - N), sin(p) + 0.2 * sin(p - N) end,
	m2 = function(N) return fu(1 - 0.037 * cos(N), -2.1 * sin(N)) end,
	k2 = function(N) return fu(1.024 + 0.286 * cos(N) + 0.008 * cos(2 * N), -17.7 * sin(N) + 0.7 * sin(2 * N)) end,
	l2 = function(N, p)
		return 1 - 0.2505 * cos(2 * p) - 0.1102 * cos(2 * p - N) - 0.0156 * cos(2 * p - 2 * N) - 0.037 * cos(N),
			-0.2505 * sin(2 * p) - 0.1102 * sin(2 * p - N) - 0.0156 * sin(2 * p - 2 * N) - 0.037 * sin(N)
	end,
}

-- name, Doodson multipliers of (tau, s, h, p, p1), then nodal terms.
-- Constant phase offsets are omitted: they are absorbed by the fitted phases.
local C = {
	{ "SA", 0, 0, 1, 0, 0, "one" },     { "SSA", 0, 0, 2, 0, 0, "one" },
	{ "MSM", 0, 1, -2, 1, 0, "mm" },    { "MM", 0, 1, 0, -1, 0, "mm" },
	{ "MSF", 0, 2, -2, 0, 0, "m2" },    { "MF", 0, 2, 0, 0, 0, "mf" },
	{ "2Q1", 1, -3, 0, 2, 0, "o1" },    { "SIG1", 1, -3, 2, 0, 0, "o1" },
	{ "Q1", 1, -2, 0, 1, 0, "o1" },     { "RHO1", 1, -2, 2, -1, 0, "o1" },
	{ "O1", 1, -1, 0, 0, 0, "o1" },     { "TAU1", 1, -1, 2, 0, 0, "one" },
	{ "M1", 1, 0, 0, 0, 0, "m1" },      { "CHI1", 1, 0, 2, -1, 0, "j1" },
	{ "PI1", 1, 1, -3, 0, 1, "one" },   { "P1", 1, 1, -2, 0, 0, "one" },
	{ "S1", 1, 1, -1, 0, 0, "one" },    { "K1", 1, 1, 0, 0, 0, "k1" },
	{ "PSI1", 1, 1, 1, 0, -1, "one" },  { "PHI1", 1, 1, 2, 0, 0, "one" },
	{ "THE1", 1, 2, -2, 1, 0, "j1" },   { "J1", 1, 2, 0, -1, 0, "j1" },
	{ "SO1", 1, 3, -2, 0, 0, "o1" },    { "OO1", 1, 3, 0, 0, 0, "oo1" },
	{ "UPS1", 1, 4, 0, -1, 0, "oo1" },
	{ "EPS2", 2, -3, 2, 1, 0, "m2" },   { "2N2", 2, -2, 0, 2, 0, "m2" },
	{ "MU2", 2, -2, 2, 0, 0, "m2" },    { "N2", 2, -1, 0, 1, 0, "m2" },
	{ "NU2", 2, -1, 2, -1, 0, "m2" },   { "H1", 2, 0, -1, 0, 1, "m2" },
	{ "M2", 2, 0, 0, 0, 0, "m2" },      { "H2", 2, 0, 1, 0, -1, "m2" },
	{ "MKS2", 2, 0, 2, 0, 0, "m2", "k2" }, { "LAM2", 2, 1, -2, 1, 0, "m2" },
	{ "L2", 2, 1, 0, -1, 0, "l2" },     { "T2", 2, 2, -3, 0, 1, "one" },
	{ "S2", 2, 2, -2, 0, 0, "one" },    { "R2", 2, 2, -1, 0, -1, "one" },
	{ "K2", 2, 2, 0, 0, 0, "k2" },      { "MSN2", 2, 3, -2, -1, 0, "m2", "m2" },
	{ "ETA2", 2, 3, 0, -1, 0, "k2" },   { "2SM2", 2, 4, -4, 0, 0, "m2" },
	{ "MO3", 3, -1, 0, 0, 0, "m2", "o1" }, { "M3", 3, 0, 0, 0, 0, "m2" },
	{ "SO3", 3, 1, -2, 0, 0, "o1" },    { "MK3", 3, 1, 0, 0, 0, "m2", "k1" },
	{ "SP3", 3, 3, -4, 0, 0, "one" },   { "SK3", 3, 3, -2, 0, 0, "k1" },
	{ "MN4", 4, -1, 0, 1, 0, "m2", "m2" }, { "M4", 4, 0, 0, 0, 0, "m2", "m2" },
	{ "SN4", 4, 1, -2, 1, 0, "m2" },    { "MS4", 4, 2, -2, 0, 0, "m2" },
	{ "MK4", 4, 2, 0, 0, 0, "m2", "k2" }, { "S4", 4, 4, -4, 0, 0, "one" },
	{ "SK4", 4, 4, -2, 0, 0, "k2" },    { "2MK5", 5, 1, 0, 0, 0, "m2", "m2", "k1" },
	{ "2MN6", 6, -1, 0, 1, 0, "m2", "m2", "m2" }, { "M6", 6, 0, 0, 0, 0, "m2", "m2", "m2" },
	{ "2MS6", 6, 2, -2, 0, 0, "m2", "m2" }, { "2MK6", 6, 2, 0, 0, 0, "m2", "m2", "k2" },
	{ "2SM6", 6, 4, -4, 0, 0, "m2" },   { "MSK6", 6, 4, -2, 0, 0, "m2", "k2" },
	{ "M8", 8, 0, 0, 0, 0, "m2", "m2", "m2", "m2" },
}
Tide.constituents = C
Tide.index = {}

local S_RATE <const>, H_RATE <const>, P_RATE <const> = 13.17639647, 0.98564736, 0.11140353
for i, c in ipairs(C) do
	Tide.index[c[1]] = i
	-- radians per hour; the solar part (15 deg/h) and the slow part stay separate
	-- until here so the constant is as exact as a 32-bit float allows
	c.speed = (c[2] * 15 + (c[2] * (H_RATE - S_RATE) + c[3] * S_RATE + c[4] * H_RATE + c[5] * P_RATE) / 24) * RAD
end

-- Mean longitude at 00:00 UTC on integer day d (days since 2000-01-01), degrees.
-- Splitting d keeps the products small enough for 32-bit floats.
local function longitude(d, base, perDay, per1000)
	return (base + (d // 1000) * per1000 + (d % 1000) * perDay) % 360
end

-- Per-constituent x = f cos(V+u), y = f sin(V+u) at 00:00 UTC of day d.
function Tide.basis(d)
	local s = longitude(d, 211.7279, S_RATE, 216.39647)
	local h = longitude(d, 279.9737, H_RATE, 265.64736)
	local p = longitude(d, 83.2975, P_RATE, 111.40353)
	local N = longitude(d, 125.0711, -0.05295377, -52.95377) * RAD
	local pr = p * RAD
	local terms = {}
	for name, fn in pairs(nodal) do
		local a, b = fn(N, pr)
		terms[name] = { a, b }
	end
	local X, Y = {}, {}
	for i = 1, #C do
		local c = C[i]
		local v = ((c[2] * (h - s) + c[3] * s + c[4] * h + c[5] * p + c[6] * 282.94) % 360) * RAD
		local x, y = cos(v), sin(v)
		for k = 7, #c do
			local t = terms[c[k]]
			x, y = x * t[1] - y * t[2], x * t[2] + y * t[1]
		end
		X[i], Y[i] = x, y
	end
	return X, Y
end

-- A station carries z0 and a flat list { index, a, b, ... } where its height is
--   z0 + sum( a * f cos(V+u) + b * f sin(V+u) )
-- Returns a "day model": three parallel arrays (cos part, sin part, speed).
function Tide.dayModel(station, d)
	local X, Y = Tide.basis(d)
	local A, B, W, h = {}, {}, {}, station.harmonics
	local n = 0
	for i = 1, #h, 3 do
		local k, a, b = h[i], h[i + 1], h[i + 2]
		n = n + 1
		A[n] = a * X[k] + b * Y[k]
		B[n] = b * X[k] - a * Y[k]
		W[n] = C[k].speed
	end
	return { z0 = station.z0, A = A, B = B, W = W, n = n }
end

-- Height, first and second derivative at `hours` into the model's day.
function Tide.eval(m, hours)
	local A, B, W = m.A, m.B, m.W
	local z, dz, ddz = m.z0, 0, 0
	for i = 1, m.n do
		local w = W[i]
		local c, s = cos(w * hours), sin(w * hours)
		local v = A[i] * c + B[i] * s
		z = z + v
		dz = dz + w * (B[i] * c - A[i] * s)
		ddz = ddz - w * w * v
	end
	return z, dz, ddz
end

-- Quarter-hour weights for cubic interpolation between hourly heights.
local WEIGHTS = {}
for q = 1, 3 do
	local x = q / 4
	WEIGHTS[q] = { -x * (x - 1) * (x - 2) / 6, (x + 1) * (x - 1) * (x - 2) / 2,
		-(x + 1) * x * (x - 2) / 2, (x + 1) * x * (x - 1) / 6 }
end

-- Samples at STEP intervals; index 0 is 00:00 UTC, index STEPS is the next
-- midnight, with one extra sample at each end. Only hourly heights are summed
-- from the harmonics, which is slow on the device. Interpolating between them
-- is accurate to a few millimetres.
function Tide.samples(m)
	local raw = {}
	for j = -2, 26 do raw[j] = m.z0 end
	for i = 1, m.n do
		local w = m.W[i]
		local cw, sw = cos(w), sin(w)
		local c, s = cos(2 * w), -sin(2 * w)
		local a, b = m.A[i] * c + m.B[i] * s, m.B[i] * c - m.A[i] * s
		for j = -2, 26 do
			raw[j] = raw[j] + a
			a, b = a * cw + b * sw, b * cw - a * sw
		end
	end
	local out = {}
	for hour = -1, 24 do
		local p0, p1, p2, p3 = raw[hour - 1], raw[hour], raw[hour + 1], raw[hour + 2]
		out[hour * 4] = p1
		for q = 1, 3 do
			local k = WEIGHTS[q]
			out[hour * 4 + q] = p0 * k[1] + p1 * k[2] + p2 * k[3] + p3 * k[4]
		end
	end
	return out
end

-- High and low waters within the day: { {t=, h=, kind="high"|"low"}, ... }
function Tide.extremes(m, d, samples)
	local out, dt = {}, Tide.STEP / 3600
	for j = 0, Tide.STEPS do
		local rise, nextRise = samples[j] - samples[j - 1], samples[j + 1] - samples[j]
		local high = rise > 0 and nextRise <= 0
		if high or (rise < 0 and nextRise >= 0) then
			-- start from the parabola through the three samples, then polish
			-- against the harmonics themselves
			local x = (j - (rise + nextRise) / (2 * (nextRise - rise))) * dt
			local z, dz, ddz, move
			for _ = 1, 4 do
				z, dz, ddz = Tide.eval(m, x)
				move = ddz ~= 0 and math.max(-dt, math.min(dt, -dz / ddz)) or 0
				x = x + move
				if math.abs(move) < 0.03 then break end
			end
			local secs = floor(x * 3600 + 0.5)
			if secs >= 0 and secs < Tide.DAY then
				out[#out + 1] = { t = d * Tide.DAY + secs, h = z + dz * move / 2, kind = high and "high" or "low" }
			end
		end
	end
	return out
end
