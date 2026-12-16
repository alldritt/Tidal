-- Desktop checks of the pure modules against official data.
-- Run from the project root:  lua tests/test.lua
for _, m in ipairs { "tide", "sun", "moon", "stations", "zones" } do dofile("source/" .. m .. ".lua") end

local failed = false
local function check(ok, msg) if not ok then failed = true; print("FAIL " .. msg) end end

-- Highs and lows vs. the official table for December 2026
for _, st in ipairs(Stations) do
	local mine = {}
	for d = 9830, 9864 do
		local m = Tide.dayModel(st, d)
		for _, e in ipairs(Tide.extremes(m, d, Tide.samples(m))) do mine[#mine + 1] = e end
	end
	for i = 2, #mine do check(mine[i].kind ~= mine[i - 1].kind, st.name .. ": highs and lows must alternate") end
	local n, st2, sh, wt, wh = 0, 0, 0, 0, 0
	for line in io.lines("tools/cache/" .. st.code .. ".hilo") do
		local secs, metres = line:match("(%d+) (%S+)")
		local t, v = tonumber(secs), tonumber(metres)
		local best
		for _, e in ipairs(mine) do
			if not best or math.abs(e.t - t) < math.abs(best.t - t) then best = e end
		end
		local dt, dh = math.abs(best.t - t) / 60, math.abs(best.h - v) * 100
		n, st2, sh, wt, wh = n + 1, st2 + dt, sh + dh, math.max(wt, dt), math.max(wh, dh)
	end
	print(("%-16s %3d tides  time avg %4.1f max %5.1f min   height avg %.1f max %.1f cm"):format(st.name, n, st2 / n, wt, sh / n, wh))
	check(sh / n < 5, st.name .. ": heights are off")
	check(st2 / n < 10, st.name .. ": times are off")
end

-- Sun at Vancouver, 2026-12-16 (UTC-7)
for _, e in ipairs((Sun.events(9846, 49.2863, -123.0997))) do
	local s = e.t - 9846 * 86400 - 7 * 3600
	print(("%-11s %02d:%02d"):format(e.kind, s // 3600, s % 3600 // 60))
end
-- Moon phases vs. the US Naval Observatory (tools/cache/moon.txt: "unixtime-2000 kind")
local count, worst = 0, 0
for line in io.lines("tools/cache/moon.txt") do
	local secs, kind = line:match("(%d+) (%a+)")
	local t = math.tointeger(tonumber(secs))
	local best
	for d = t // 86400 - 1, t // 86400 + 1 do best = best or Moon.event(d) end
	check(best and best.kind == kind, "moon phase missing: " .. line)
	if best then
		worst = math.max(worst, math.abs(best.t - t) / 60)
		local a = ({ newmoon = 0, firstquarter = 90, fullmoon = 180, lastquarter = 270 })[kind]
		local drift = (Moon.angle(t // 86400) + (t % 86400) / 86400 * 12.19 - a + 180) % 360 - 180
		check(math.abs(drift) < 3, "moon angle: " .. line .. " " .. drift)
	end
	count = count + 1
end
check(count > 0 and worst < 3, "moon phase times are off")
print(("moon: %d phases, worst %.1f min"):format(count, worst))

print(failed and "FAILED" or "ok")
os.exit(not failed)
