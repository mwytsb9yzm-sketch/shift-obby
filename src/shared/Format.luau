-- Format: short numbers (1.2K, 3.4M) and countdown times.
local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

function Format.short(n: number): string
	n = math.floor(n or 0)
	local negative = n < 0
	n = math.abs(n)
	local i = 1
	local value = n
	while value >= 1000 and i < #SUFFIXES do
		value /= 1000
		i += 1
	end
	local text
	if i == 1 then
		text = tostring(math.floor(value))
	elseif value < 10 then
		text = string.format("%.2f", math.floor(value * 100) / 100) .. SUFFIXES[i]
	elseif value < 100 then
		text = string.format("%.1f", math.floor(value * 10) / 10) .. SUFFIXES[i]
	else
		text = tostring(math.floor(value)) .. SUFFIXES[i]
	end
	return (negative and "-" or "") .. text
end

function Format.time(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h = math.floor(seconds / 3600)
	local m = math.floor((seconds % 3600) / 60)
	local s = seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

return Format
