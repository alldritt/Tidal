-- Main screen drawing: header, scrolling tide chart, callout panel.

import "CoreLibs/graphics"

local gfx <const> = playdate.graphics
local DAY <const> = 86400
local CX <const> = 200
local SPP <const> = 180          -- seconds per pixel: 20 px per hour, 20 h on screen
local TOP <const>, BOTTOM <const> = 42, 180
local CREST <const>, TROUGH <const> = 78, 140

local big <const> = gfx.font.new("fonts/Roobert-24-Medium")
local title <const> = gfx.font.new("fonts/Roobert-20-Medium")
local text <const> = gfx.font.new("fonts/Roobert-11-Medium")
local bold <const> = gfx.font.new("fonts/Roobert-11-Bold")
local small <const> = gfx.font.new("fonts/Roobert-10-Bold")

Chart = { small = small, text = text, bold = bold, title = title }

local L <const>, C <const>, R <const> = kTextAlignment.left, kTextAlignment.center, kTextAlignment.right
local BLACK <const>, WHITE <const> = gfx.kColorBlack, gfx.kColorWhite

local NAMES <const> = {
	high = "High Tide", low = "Low Tide", sunrise = "Sunrise", sunset = "Sunset",
	firstlight = "First Light", lastlight = "Last Light",
	newmoon = "New Moon", firstquarter = "First Quarter", fullmoon = "Full Moon", lastquarter = "Last Quarter",
}
-- angle from new moon, chart label, and the tides that phase brings
local PHASES <const> = {
	newmoon = { 0, "NEW", "spring tides" }, firstquarter = { 90, "1ST QTR", "neap tides" },
	fullmoon = { 180, "FULL", "spring tides" }, lastquarter = { 270, "LAST QTR", "neap tides" },
}

-- Moon disc with its lit part white, as seen from the northern hemisphere.
local function drawMoon(x, y, r, angle)
	gfx.setColor(WHITE)
	gfx.fillCircleAtPoint(x, y, r + 2)
	gfx.setColor(BLACK)
	gfx.fillCircleAtPoint(x, y, r)
	gfx.setColor(WHITE)
	local k, inner = math.cos(math.rad(angle)), r - 1
	for dy = -inner, inner do
		local half = math.sqrt(inner * inner - dy * dy)
		local a, b = k * half, half
		if angle > 180 then a, b = -half, -k * half end
		local x0, x1 = math.floor(x + a + 0.5), math.floor(x + b + 0.5)
		if x1 > x0 then gfx.fillRect(x0, y + dy, x1 - x0, 1) end
	end
	gfx.setColor(BLACK)
end

-- A 32x32 icon centred on x, y.
local function icon(kind, x, y)
	if PHASES[kind] then return drawMoon(x, y, 14, PHASES[kind][1]) end
	gfx.setColor(BLACK)
	gfx.setLineWidth(2)
	local up = kind == "high" or kind == "sunrise" or kind == "firstlight" or kind == "rising"
	if kind == "high" or kind == "low" or kind == "rising" or kind == "falling" then
		local s = up and -1 or 1
		gfx.drawLine(x, y - 7 - s * 8, x, y - 7 + s * 7)
		gfx.fillTriangle(x - 7, y - 7 + s, x + 7, y - 7 + s, x, y - 7 + s * 9)
		for row = 0, (kind == "high" or kind == "low") and 1 or 0 do
			gfx.drawSineWave(x - 16, y + 8 + row * 6, x + 16, y + 8 + row * 6, 2, 2, 11)
		end
	else
		local hy = y + 8
		gfx.drawLine(x - 16, hy, x + 16, hy)
		gfx.setClipRect(x - 16, y - 18, 32, hy - y + 17)
		if kind == "sunrise" or kind == "sunset" then
			gfx.fillCircleAtPoint(x, hy, 9)
			for a = -60, 60, 30 do
				local dx, dy = math.sin(math.rad(a)), -math.cos(math.rad(a))
				gfx.drawLine(x + dx * 12, hy + dy * 12, x + dx * 17, hy + dy * 17)
			end
		else
			gfx.drawCircleAtPoint(x, hy, 8)
			gfx.drawCircleAtPoint(x, hy, 14)
		end
		gfx.clearClipRect()
		local s = up and -1 or 1
		gfx.fillTriangle(x - 5, hy + 6 - s * 2, x + 5, hy + 6 - s * 2, x, hy + 6 + s * 4)
	end
	gfx.setLineWidth(1)
end
Chart.icon = icon

local function drawText(font, s, x, y, align, white)
	gfx.setImageDrawMode(white and gfx.kDrawModeFillWhite or gfx.kDrawModeCopy)
	font:drawTextAligned(s, x, y, align)
	gfx.setImageDrawMode(gfx.kDrawModeCopy)
end

-- Text that repeats from frame to frame is rendered once and kept as an image,
-- which draws many times faster. Returns the label's left edge and width.
local labels, labelCount = {}, 0
local function drawLabel(font, s, x, y, align, white)
	local key = (white and "w" or "b") .. (font == small and "s" or font == bold and "b" or font == title and "t" or "m") .. s
	local label = labels[key]
	if not label then
		if labelCount >= 150 then labels, labelCount = {}, 0 end
		local w = font:getTextWidth(s)
		local image = gfx.image.new(math.max(w, 1), font:getHeight())
		gfx.pushContext(image)
		drawText(font, s, 0, 0, L, white)
		gfx.popContext()
		label = { image = image, w = w }
		labels[key], labelCount = label, labelCount + 1
	end
	if align == C then x = x - label.w // 2 elseif align == R then x = x - label.w end
	label.image:draw(x, y)
	return x, label.w
end

-- White sky, lightly dithered at twilight and more heavily at night.
local function drawSky(cursor, d0, d1)
	local function band(a, b, transparency)
		local x0 = math.max(0, CX + (a - cursor) // SPP)
		local x1 = math.min(400, CX + (b - cursor) // SPP)
		if x1 > x0 then
			gfx.setColor(WHITE)
			gfx.fillRect(x0, TOP, x1 - x0, BOTTOM - TOP)
			if transparency then
				gfx.setColor(BLACK)
				gfx.setDitherPattern(transparency, gfx.image.kDitherTypeBayer8x8)
				gfx.fillRect(x0, TOP, x1 - x0, BOTTOM - TOP)
			end
		end
	end
	band(d0 * DAY, (d1 + 1) * DAY, 0.7)
	for d = d0 - 1, d1 + 1 do
		local day, at = Days.get(d), {}
		for _, e in ipairs(day.sun) do at[e.kind] = e.t end
		if at.firstlight and at.lastlight then band(at.firstlight, at.lastlight, 0.88) end
		if at.sunrise and at.sunset then band(at.sunrise, at.sunset) end
		if day.alwaysDay then
			local noon = d * DAY + DAY // 2 - math.floor(Chart.station.lon * 240)
			band(noon - DAY // 2, noon + DAY // 2)
		end
	end
	gfx.setColor(BLACK)
end

local function yFor(h)
	local s = Chart.station
	return TROUGH - (h - s.lo) / (s.hi - s.lo) * (TROUGH - CREST)
end

local function drawWater(cursor, left, right)
	local pts, n = { 0, BOTTOM }, 2
	local step = Tide.STEP
	local t = left // step * step
	local x
	while true do
		local day = Days.get(t // DAY)
		x = CX + (t - cursor) / SPP
		pts[n + 1], pts[n + 2] = x, yFor(day.samples[t % DAY // step])
		n = n + 2
		if t >= right then break end
		t = t + step
	end
	pts[1] = pts[3]
	pts[n + 1], pts[n + 2] = x, BOTTOM
	gfx.setColor(BLACK)
	gfx.fillPolygon(table.unpack(pts))
end

local function drawAxis(left, right, cursor)
	local t = left - Format.toLocal(left) % 3600
	while t <= right + 3600 do
		local hour = Format.toLocal(t) % DAY // 3600
		local x = CX + (t - cursor) // SPP
		gfx.setColor(WHITE)
		if hour % 3 == 0 then
			gfx.drawLine(x, BOTTOM - 4, x, BOTTOM - 1)
			local s = hour == 0 and Format.weekday(t):upper() or Format.hour(t)
			drawLabel(small, s, x, BOTTOM - 18, C, true)
		else
			gfx.drawLine(x, BOTTOM - 2, x, BOTTOM - 1)
		end
		t = t + 3600
	end
end

local function drawRing(x, y)
	gfx.setColor(WHITE)
	gfx.fillCircleAtPoint(x, y, 4)
	gfx.setColor(BLACK)
	gfx.drawCircleAtPoint(x, y, 4)
end

-- Rings on the curve at each high and low water.
local function drawRings(cursor, left, right)
	for d = (left - 7200) // DAY, (right + 7200) // DAY do
		for _, e in ipairs(Days.get(d).tides) do
			drawRing(CX + (e.t - cursor) // SPP, yFor(e.h) // 1)
		end
	end
end

-- One moon per night, at solar midnight, unless an exact phase is marked nearby.
local function drawNightMoons(cursor, left, right)
	for d = left // DAY - 1, right // DAY + 1 do
		local t = d * DAY - math.floor(Chart.station.lon * 240)
		local x = CX + (t - cursor) // SPP
		if x > -12 and x < 412 and not Days.get(d).alwaysDay then
			local clear = true
			for k = t // DAY - 1, t // DAY + 1 do
				for _, e in ipairs(Days.events(k)) do
					if PHASES[e.kind] and math.abs(e.t - t) < 5 * 3600 then clear = false end
				end
			end
			if clear then drawMoon(x, TOP + 11, 7, Moon.angle(t // DAY)) end
		end
	end
end

local function drawEvents(cursor, left, right, selected)
	for d = (left - 7200) // DAY, (right + 7200) // DAY do
		for _, e in ipairs(Days.events(d)) do
			local x = CX + (e.t - cursor) // SPP
			if x > -50 and x < 450 then
				if e.h then
					if e ~= selected then
						local y = yFor(e.h) // 1
						local s = Format.time(e.t)
						local w = small:getTextWidth(s)
						if e.kind == "high" then
							gfx.setColor(WHITE)
							gfx.fillRoundRect(x - w // 2 - 3, y - 22, w + 6, 14, 3)
							drawLabel(small, s, x, y - 21, C)
						else
							gfx.setColor(BLACK)
							gfx.fillRect(x - w // 2 - 3, y + 7, w + 6, 13)
							drawLabel(small, s, x, y + 8, C, true)
						end
					end
				elseif e.kind == "sunrise" or e.kind == "sunset" then
					gfx.setColor(WHITE)
					gfx.fillCircleAtPoint(x, TOP + 10, 8)
					gfx.setColor(BLACK)
					gfx.drawCircleAtPoint(x, TOP + 10, 6)
					gfx.setClipRect(0, e.kind == "sunrise" and TOP or TOP + 10, 400, 10)
					gfx.fillCircleAtPoint(x, TOP + 10, 6)
					gfx.clearClipRect()
				elseif PHASES[e.kind] then
					local phase = PHASES[e.kind]
					if e ~= selected then
						local w = small:getTextWidth(phase[2])
						-- keep the label clear of a sunrise or sunset just to the right
						local lx = x + 12
						for _, s in ipairs({ Days.step(e.t, 1, "sunrise") or false, Days.step(e.t, 1, "sunset") or false }) do
							if s and (s.t - e.t) // SPP < w + 22 then lx = x - 12 - w end
						end
						gfx.setColor(WHITE)
						gfx.fillRoundRect(lx - 3, TOP + 4, w + 6, 14, 3)
						drawLabel(small, phase[2], lx, TOP + 5, L)
					end
					drawMoon(x, TOP + 11, 7, phase[1])
				end
			end
		end
	end
end

local function drawNow(now, cursor)
	local x = CX + (now - cursor) // SPP
	if math.abs(x - CX) < 3 or x < -20 or x > 420 then return end
	local y = yFor((Days.height(now))) // 1
	gfx.setColor(WHITE)
	gfx.fillRoundRect(x - 20, TOP + 1, 40, 20, 5)
	gfx.setColor(BLACK)
	gfx.fillRoundRect(x - 17, TOP + 4, 34, 14, 3)
	drawLabel(small, "NOW", x, TOP + 5, C, true)
	gfx.drawLine(x, TOP + 18, x, y)
	drawRing(x, y)
end

local function drawCursor(height)
	local y = yFor(height) // 1
	gfx.setColor(BLACK)
	gfx.fillRect(CX - 1, TOP, 2, y - TOP)
	gfx.setColor(WHITE)
	gfx.fillRect(CX - 1, y, 2, BOTTOM - 20 - y)
	gfx.fillCircleAtPoint(CX, y, 8)
	gfx.setColor(BLACK)
	gfx.fillCircleAtPoint(CX, y, 6)
	gfx.setColor(WHITE)
	gfx.fillCircleAtPoint(CX, y, 2)
end

local function drawCallout(cursor, selected, height, slope)
	local kind, name, line, right, note
	if selected then
		kind, name, line = selected.kind, NAMES[selected.kind], Format.weekday(selected.t) .. " at " .. Format.time(selected.t)
		right = Format.height(selected.h or (Days.height(selected.t)))
		if selected.h then
			local before = Days.step(selected.t, -1, kind == "high" and "low" or "high")
			if before then
				note = (kind == "high" and "up " or "down ") .. Format.height(math.abs(selected.h - before.h))
			end
		elseif PHASES[kind] then
			note = PHASES[kind][3]
		else
			note = slope > 0 and "rising" or "falling"
		end
	else
		kind = slope > 0 and "rising" or "falling"
		name = slope > 0 and "Rising" or "Falling"
		local nxt = Days.step(cursor, 1, slope > 0 and "high" or "low")
		if nxt then
			line = ("%s %s at %s"):format(slope > 0 and "High" or "Low", Format.height(nxt.h), Format.time(nxt.t))
		end
		right = Format.height(height)
		note = Format.height(math.abs(slope), "/h")
	end

	gfx.setColor(WHITE)
	gfx.fillRect(0, BOTTOM, 400, 240 - BOTTOM)
	if selected then
		-- a bubble whose tail points at the cursor
		gfx.fillRoundRect(4, BOTTOM + 3, 392, 55, 7)
		gfx.setColor(BLACK)
		gfx.setLineWidth(2)
		gfx.drawRoundRect(4, BOTTOM + 3, 392, 55, 7)
		gfx.setLineWidth(1)
		gfx.setColor(WHITE)
		gfx.fillTriangle(CX - 11, BOTTOM + 5, CX + 11, BOTTOM + 5, CX, BOTTOM - 7)
	end
	icon(kind, 30, BOTTOM + 30)
	drawLabel(title, name, 56, BOTTOM + 6, L)
	if line then drawLabel(text, line, 56, BOTTOM + 36, L) end
	drawText(title, right, 384, BOTTOM + 6, R)
	if note then drawText(text, note, 384, BOTTOM + 36, R) end
end

function Chart.draw(cursor, now, selected)
	local left, right = cursor - CX * SPP, cursor + CX * SPP
	local height, slope = Days.height(cursor)
	gfx.clear(WHITE)

	drawSky(cursor, left // DAY, right // DAY)
	drawWater(cursor, left, right)
	drawAxis(left, right, cursor)
	drawNightMoons(cursor, left, right)
	drawRings(cursor, left, right)
	drawCursor(height)
	drawEvents(cursor, left, right, selected)
	drawNow(now, cursor)

	gfx.setColor(BLACK)
	gfx.drawLine(0, TOP - 1, 400, TOP - 1)
	drawText(big, Format.time(cursor), CX, 5, C)
	drawLabel(bold, Format.date(cursor), 6, 3, L)
	drawText(text, Format.relative(cursor, now), 6, 21, L)
	drawLabel(bold, Chart.station.name, 394, 3, R)
	drawLabel(text, Chart.station.region, 394, 21, R)

	drawCallout(cursor, selected, height, slope)
end
