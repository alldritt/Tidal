-- Station-local time and unit formatting.

Format = { zone = nil, feet = false, clock24 = false }

local WEEKDAYS <const> = { "Sat", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri" }
local MONTHS <const> = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

-- Convert UTC seconds to station-local seconds.
function Format.toLocal(t)
	local z = Format.zone
	local i = 1
	while z[i + 2] and t >= z[i + 2] do i = i + 2 end
	return t + z[i + 1]
end

function Format.weekday(t)
	return WEEKDAYS[Format.toLocal(t) // 86400 % 7 + 1]
end

function Format.date(t)
	-- civil-from-days, counted from 2000-03-01
	local z = Format.toLocal(t) // 86400 - 60
	local era = z // 146097
	local doe = z - era * 146097
	local yoe = (doe - doe // 1460 + doe // 36524 - doe // 146096) // 365
	local doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
	local mp = (5 * doy + 2) // 153
	local month = mp < 10 and mp + 3 or mp - 9
	return ("%s, %s %d"):format(Format.weekday(t), MONTHS[month], doy - (153 * mp + 2) // 5 + 1)
end

function Format.time(t)
	local m = (Format.toLocal(t) % 86400) // 60
	local h = m // 60
	if Format.clock24 then return ("%02d:%02d"):format(h, m % 60) end
	return ("%d:%02d %s"):format((h + 11) % 12 + 1, m % 60, h < 12 and "AM" or "PM")
end

function Format.hour(t)
	local h = (Format.toLocal(t) % 86400) // 3600
	if Format.clock24 then return ("%02d"):format(h) end
	return ("%d %s"):format((h + 11) % 12 + 1, h < 12 and "AM" or "PM")
end

function Format.relative(t, now)
	local m = math.abs(t // 60 - now // 60)
	if m == 0 then return "Now" end
	local s
	if m < 60 then s = m .. " min"
	elseif m < 1440 then s = ("%d h %d min"):format(m // 60, m % 60)
	else s = ("%d d %d h"):format(m // 1440, m % 1440 // 60) end
	return t > now and "in " .. s or s .. " ago"
end

function Format.height(metres, suffix)
	if Format.feet then return ("%.1f ft%s"):format(metres / 0.3048, suffix or "") end
	return ("%.2f m%s"):format(metres, suffix or "")
end
