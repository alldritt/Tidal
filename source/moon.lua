-- Moon phases (pure Lua, safe in 32-bit floats).

Moon = {}

local sin <const>, RAD <const> = math.sin, math.pi / 180
local floor <const> = math.floor
local KINDS <const> = { [0] = "newmoon", "firstquarter", "fullmoon", "lastquarter" }

-- UTC seconds of quarter-phase q, counted from the new moon of 2000-01-06
-- (Meeus, Astronomical Algorithms, ch. 49, larger terms only).
local function phaseTime(q)
	local k, phase = q / 4, q % 4
	-- whole turns are dropped from these rates, so add back the quarter turns
	local turn = 90 * phase
	local M = (2.5534 + 29.1053567 * k) % 360 * RAD
	local Mp = (201.5643 + turn + 25.81693528 * k) % 360 * RAD
	local F = (160.7108 + turn + 30.67050284 * k) % 360 * RAD
	local O = (124.7746 - 1.56375588 * k) % 360 * RAD
	local c
	if phase % 2 == 0 then
		local full = phase == 2
		c = (full and -0.40614 or -0.40720) * sin(Mp) + (full and 0.17302 or 0.17241) * sin(M)
			+ 0.01610 * sin(2 * Mp) + 0.01040 * sin(2 * F)
			+ 0.00737 * sin(Mp - M) - 0.00515 * sin(Mp + M) + 0.00208 * sin(2 * M)
			- 0.00111 * sin(Mp - 2 * F) - 0.00057 * sin(Mp + 2 * F)
			+ 0.00056 * sin(2 * Mp + M) - 0.00042 * sin(3 * Mp)
			+ 0.00042 * sin(M + 2 * F) + 0.00038 * sin(M - 2 * F) - 0.00024 * sin(2 * Mp - M)
	else
		c = -0.62801 * sin(Mp) + 0.17172 * sin(M) - 0.01183 * sin(Mp + M)
			+ 0.00862 * sin(2 * Mp) + 0.00804 * sin(2 * F) + 0.00454 * sin(Mp - M)
			+ 0.00204 * sin(2 * M) - 0.00180 * sin(Mp - 2 * F) - 0.00070 * sin(Mp + 2 * F)
			- 0.00040 * sin(3 * Mp) - 0.00034 * sin(2 * Mp - M)
			+ 0.00032 * sin(M + 2 * F) + 0.00032 * sin(M - 2 * F) - 0.00028 * sin(Mp + 2 * M)
		local w = 0.00306 - 0.00038 * math.cos(M) + 0.00026 * math.cos(Mp)
		c = c + (phase == 1 and w or -w)
	end
	c = c - 0.00017 * sin(O)
	-- 7.375 q is exact in a float; everything left over is small
	local whole = 7.375 * q
	local day = floor(whole)
	local rest = (whole - day) + 5.59766 - 0.0008 + 0.030588861 * k + c
	return day * 86400 + floor(rest * 86400 + 0.5)
end

-- The phase event inside UTC day d, or nil.
function Moon.event(d)
	local q = floor((d - 5.6) / 7.38264722)
	for i = q - 1, q + 2 do
		local t = phaseTime(i)
		if t // 86400 == d then return { t = t, kind = KINDS[i % 4] } end
	end
end

-- Angle from new moon in degrees (0 new, 90 first quarter, 180 full) at 00:00 UTC of day d.
function Moon.angle(d)
	local a, b = d // 1000, d % 1000
	local D = (291.7542 + a * 310.74911 + b * 12.19074911) % 360
	local Mp = (128.4304 + a * 104.99295 + b * 13.06499295) % 360 * RAD
	local M = (357.0363 + a * 265.60028 + b * 0.98560028) % 360 * RAD
	local r = D * RAD
	return (D + 6.289 * sin(Mp) - 2.1 * sin(M) + 1.274 * sin(2 * r - Mp) + 0.658 * sin(2 * r)) % 360
end
