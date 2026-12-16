-- Station list.

import "CoreLibs/crank"

local gfx <const> = playdate.graphics
local ROW <const>, ROWS <const>, TOP <const> = 28, 7, 38

Picker = { index = 1 }

function Picker.open(index)
	Picker.index = index
	Picker.draw()
end

-- Returns "choose" or "cancel" when finished.
function Picker.update()
	local move = playdate.getCrankTicks(10)
	if playdate.buttonJustPressed(playdate.kButtonDown) then move = move + 1 end
	if playdate.buttonJustPressed(playdate.kButtonUp) then move = move - 1 end
	if playdate.buttonJustPressed(playdate.kButtonA) then return "choose" end
	if playdate.buttonJustPressed(playdate.kButtonB) then return "cancel" end
	if move ~= 0 then
		Picker.index = math.max(1, math.min(#Stations, Picker.index + move))
		Picker.draw()
	end
end

function Picker.draw()
	gfx.clear(gfx.kColorWhite)
	Chart.title:drawText("Stations", 12, 6)
	Chart.text:drawTextAligned("A choose   B cancel", 388, 12, kTextAlignment.right)
	gfx.setColor(gfx.kColorBlack)
	gfx.drawLine(0, TOP - 2, 400, TOP - 2)
	local first = math.max(1, math.min(Picker.index - ROWS // 2, #Stations - ROWS + 1))
	for i = first, math.min(#Stations, first + ROWS - 1) do
		local y, s = TOP + (i - first) * ROW, Stations[i]
		if i == Picker.index then
			gfx.fillRoundRect(6, y + 1, 380, ROW - 2, 5)
			gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
		end
		Chart.bold:drawText(s.name, 18, y + 6)
		Chart.text:drawTextAligned(s.region, 374, y + 6, kTextAlignment.right)
		gfx.setImageDrawMode(gfx.kDrawModeCopy)
	end
	local track = ROWS * ROW
	gfx.fillRoundRect(391, TOP + track * (first - 1) // #Stations, 4, track * ROWS // #Stations, 2)
end
