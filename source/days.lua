-- Cached tide, sun and moon data, organised by UTC day, for the selected station.

Days = {}

local DAY <const> = 86400
local station, cache, count

function Days.setStation(s)
	station, cache, count = s, {}, 0
end

local function get(d)
	local day = cache[d]
	if day then return day end
	if count >= 24 then
		-- keep the neighbourhood so scrolling never has to rebuild it all at once
		for k in pairs(cache) do
			if math.abs(k - d) > 6 then cache[k], count = nil, count - 1 end
		end
	end
	local model = Tide.dayModel(station, d)
	local samples = Tide.samples(model)
	local sun, alwaysDay = Sun.events(d, station.lat, station.lon)
	day = { model = model, samples = samples, tides = Tide.extremes(model, d, samples), sun = sun, alwaysDay = alwaysDay }
	cache[d], count = day, count + 1
	return day
end
Days.get = get

function Days.height(t)
	local z, dz = Tide.eval(get(t // DAY).model, (t % DAY) / 3600)
	return z, dz
end

-- All events inside UTC day d, in time order. Sun events are computed per local
-- solar day, which can spill into the neighbouring UTC day.
local function events(d)
	local day = get(d)
	if not day.events then
		local list = {}
		for _, e in ipairs(day.tides) do list[#list + 1] = e end
		for k = d - 1, d + 1 do
			for _, e in ipairs(get(k).sun) do
				if e.t // DAY == d then list[#list + 1] = e end
			end
		end
		list[#list + 1] = Moon.event(d)
		table.sort(list, function(a, b) return a.t < b.t end)
		day.events = list
	end
	return day.events
end
Days.events = events

-- Prepare at most one missing day near t, so that scrolling finds it ready.
-- dir is the direction of travel.
function Days.prepare(t, dir)
	local d = t // DAY
	for k = 0, 3 do
		for _, n in ipairs({ d + k * dir, d - k * dir }) do
			if not cache[n] then
				get(n)
				return
			end
		end
	end
end

-- The first event strictly after (dir=1) or before (dir=-1) t, optionally of one kind.
function Days.step(t, dir, kind)
	local d = t // DAY
	for k = 0, 4 do
		local list = events(d + k * dir)
		local from, to = 1, #list
		if dir < 0 then from, to = to, from end
		for i = from, to, dir do
			local e = list[i]
			if (e.t - t) * dir > 0 and (kind == nil or e.kind == kind) then return e end
		end
	end
end

-- The event closest to t, if one lies within `window` seconds.
function Days.nearest(t, window)
	local best, gap = nil, window + 1
	for _, e in ipairs({ Days.step(t - 1, 1) or false, Days.step(t + 1, -1) or false }) do
		if e and math.abs(e.t - t) < gap then best, gap = e, math.abs(e.t - t) end
	end
	return best
end
