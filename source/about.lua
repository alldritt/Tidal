-- About screen: credits and the notice required by the Canadian Hydrographic
-- Service licence (https://tides.gc.ca/en/licence-agreement). Keep its wording.

local gfx <const> = playdate.graphics
local TOP <const>, MARGIN <const>, WIDTH <const> = 38, 12, 368
local VIEW <const> = 240 - TOP

About = {}

local SECTIONS <const> = {
	{ "Not for navigation", "This product is not to be used for navigation. Heights are astronomical predictions and leave out the effects of weather." },
	{ "Canadian stations", "This product was made by or for the User Late Night Software and contains intellectual property (Data) of the Canadian Hydrographic Service of the Department of Fisheries and Oceans. The copyrights in the Data are and remain the property of His Majesty the King in Right of Canada and shall not be sold, licensed, leased, assigned or given to a third party. The incorporation of the Data in this product does not constitute an endorsement or an approval of this product by the Canadian Hydrographic Service, the Department of Fisheries and Oceans or His Majesty the King in Right of Canada." },
	{ "US stations", "Derived from tide predictions published by NOAA." },
	{ "Fonts", "Roobert, from the Playdate SDK by Panic, licensed under CC BY 4.0." },
}

local page, pageHeight, offset, dirty

local function layout()
	local y, items = 8, {}
	for _, s in ipairs(SECTIONS) do
		local _, h = gfx.getTextSizeForMaxWidth(s[2], WIDTH, nil, Chart.text)
		items[#items + 1] = { s, y, h }
		y = y + 20 + h + 12
	end
	pageHeight = y
	page = gfx.image.new(WIDTH, pageHeight, gfx.kColorWhite)
	gfx.pushContext(page)
	for _, item in ipairs(items) do
		local s, top, h = table.unpack(item)
		Chart.bold:drawText(s[1], 0, top)
		gfx.drawTextInRect(s[2], 0, top + 20, WIDTH, h + 4, nil, nil, nil, Chart.text)
	end
	gfx.popContext()
end

function About.open()
	if not page then layout() end
	offset, dirty = 0, true
end

local function draw()
	gfx.clear(gfx.kColorWhite)
	page:draw(MARGIN, TOP - offset // 1)
	gfx.setColor(gfx.kColorWhite)
	gfx.fillRect(0, 0, 400, TOP - 2)
	gfx.setColor(gfx.kColorBlack)
	gfx.drawLine(0, TOP - 2, 400, TOP - 2)
	Chart.title:drawText("Tidal " .. playdate.metadata.version, MARGIN, 6)
	Chart.text:drawTextAligned("B back", 388, 12, kTextAlignment.right)
	gfx.fillRoundRect(391, TOP + VIEW * offset // pageHeight, 4, VIEW * VIEW // pageHeight, 2)
end

-- Returns "cancel" when finished.
function About.update()
	if playdate.buttonJustPressed(playdate.kButtonA) or playdate.buttonJustPressed(playdate.kButtonB) then
		return "cancel"
	end
	local move = playdate.getCrankChange()
	if playdate.buttonIsPressed(playdate.kButtonDown) then move = move + 6 end
	if playdate.buttonIsPressed(playdate.kButtonUp) then move = move - 6 end
	local to = math.max(0, math.min(pageHeight - VIEW, offset + move))
	if to ~= offset then offset, dirty = to, true end
	if dirty then
		dirty = false
		draw()
	end
end
