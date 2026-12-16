-- Tidal: a crank-driven tide chart.

import "tide"
import "sun"
import "moon"
import "stations"
import "zones"
import "days"
import "format"
import "chart"
import "picker"
import "about"

local SNAP <const> = 600          -- seconds either side of an event that count as "on" it
local SECONDS_PER_DEGREE <const> = 60
local DAY <const> = 86400

local saved = playdate.datastore.read() or {}
local stationIndex = 1
local cursor = 0                  -- UTC seconds at the centre of the display (always an integer)
local live = true                 -- cursor follows the clock
local remainder = 0               -- crank movement too small to have moved the cursor yet
local glide = nil                 -- { from, to, frame, frames }
local idleFrames, heldFrames = 0, 0
local overlay = nil               -- Picker or About while it covers the chart
local selected, dirty = nil, true
local lastMinute
local lastCursor, direction = 0, 1  -- which way the chart last moved

App = { now = function() return (playdate.getSecondsSinceEpoch()) end }

local click = playdate.sound.synth.new(playdate.sound.kWaveTriangle)
click:setADSR(0, 0.03, 0, 0.02)

local function save()
	playdate.datastore.write({ station = Stations[stationIndex].code, feet = Format.feet, sounds = saved.sounds })
end

local function setStation(i)
	stationIndex = i
	Chart.station = Stations[i]
	Format.zone = Zones[Stations[i].tz]
	Days.setStation(Stations[i])
	selected, dirty = nil, true
end

local function glideTo(t, frames)
	live = false
	-- skip the middle of a long trip: every day passed has to be calculated
	if math.abs(t - cursor) > 2 * DAY then
		cursor = t + (t < cursor and 1 or -1) * (DAY + DAY // 2)
	end
	glide = { from = cursor, to = t, frame = 0, frames = frames }
end

local function goToNow()
	glideTo(App.now(), 12)
	glide.live = true
end

local function handleButtons()
	if playdate.buttonJustPressed(playdate.kButtonA) then
		goToNow()
		return
	elseif playdate.buttonJustPressed(playdate.kButtonB) then
		overlay = Picker
		playdate.getCrankTicks(10)  -- discard movement made on the chart
		Picker.open(stationIndex)
		return
	end
	local held = playdate.buttonIsPressed(playdate.kButtonLeft | playdate.kButtonRight | playdate.kButtonUp | playdate.kButtonDown)
	heldFrames = held and heldFrames + 1 or 0
	if heldFrames ~= 1 and not (heldFrames > 14 and heldFrames % 8 == 0) then return end
	local origin = glide and glide.to or cursor
	if playdate.buttonIsPressed(playdate.kButtonLeft) then
		local e = Days.step(origin, -1)
		if e then glideTo(e.t, 8) end
	elseif playdate.buttonIsPressed(playdate.kButtonRight) then
		local e = Days.step(origin, 1)
		if e then glideTo(e.t, 8) end
	elseif playdate.buttonIsPressed(playdate.kButtonUp) then
		glideTo(origin - DAY, 12)
	else
		glideTo(origin + DAY, 12)
	end
end

local function handleCrank()
	local _, change = playdate.getCrankChange()  -- accelerated: spin faster to go further
	if change == 0 then
		idleFrames = idleFrames + 1
		-- once the crank rests near an event, settle exactly on it
		if idleFrames == 12 and not live and not glide and selected and selected.t ~= cursor then
			glideTo(selected.t, 6)
		end
		return
	end
	idleFrames, glide, live = 0, nil, false
	remainder = remainder + change * SECONDS_PER_DEGREE
	local whole = math.floor(remainder)
	remainder = remainder - whole
	cursor = cursor + whole
	dirty = true
end

local function advance()
	if glide then
		glide.frame = glide.frame + 1
		local k = glide.frame / glide.frames
		if k >= 1 then
			cursor, live, glide = glide.to, glide.live or false, nil
		else
			k = 1 - (1 - k) ^ 3
			cursor = glide.from + math.floor((glide.to - glide.from) * k)
		end
		dirty = true
	end
	local now = App.now()
	if now // 60 ~= lastMinute then
		lastMinute, dirty = now // 60, true
	end
	if live then cursor = now end
end

local function draw()
	dirty = false
	local was = selected
	selected = Days.nearest(cursor, SNAP)
	if selected and selected ~= was and not live and saved.sounds ~= false then
		click:playNote(selected.h and 880 or 1320, 0.25, 0.03)
	end
	Chart.draw(cursor, App.now(), selected)
end

function playdate.update()
	if overlay then
		local result = overlay.update()
		if not result then return end
		overlay = nil
		if result == "choose" then
			setStation(Picker.index)
			save()
		end
		playdate.getCrankChange()
		dirty = true
	else
		handleButtons()
		if overlay then return end
		handleCrank()
	end
	advance()
	if cursor ~= lastCursor then
		direction = cursor < lastCursor and -1 or 1
		lastCursor = cursor
	end
	if dirty then draw() else Days.prepare(cursor, direction) end
end

-- The 24-hour preference can change while the app is paused.
function playdate.gameWillResume()
	Format.clock24 = playdate.shouldDisplay24HourTime()
	dirty = overlay == nil
end

local menu = playdate.getSystemMenu()
menu:addOptionsMenuItem("Units", { "metres", "feet" }, saved.feet and "feet" or "metres", function(v)
	Format.feet, dirty = v == "feet", true
	save()
end)
menu:addCheckmarkMenuItem("Clicks", saved.sounds ~= false, function(v)
	saved.sounds = v
	save()
end)
menu:addMenuItem("About", function()
	overlay, glide = About, nil
	About.open()
end)

Format.feet = saved.feet == true
Format.clock24 = playdate.shouldDisplay24HourTime()
for i, s in ipairs(Stations) do
	if s.code == saved.station then stationIndex = i end
end
setStation(stationIndex)
cursor = App.now()
