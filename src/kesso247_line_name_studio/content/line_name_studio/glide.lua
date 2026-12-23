--- How a long name moves while the mouse is on it: it waits, glides to its end, waits there, and
-- starts over. Plain Lua: the place depends only on the time since the mouse came.
local glide = {}

glide.SPEED = 45 -- pixels per second
glide.WAIT_START = 0.7 -- seconds
glide.WAIT_END = 1.4

--- Pixels the name has moved to the left, for a name that is `distance` pixels too long.
function glide.offset(seconds, distance)
	if distance == nil or distance <= 1 or seconds == nil or seconds <= 0 then return 0 end
	local travel = distance / glide.SPEED
	local t = seconds % (glide.WAIT_START + travel + glide.WAIT_END)
	if t <= glide.WAIT_START then return 0 end
	local x = math.min(distance, (t - glide.WAIT_START) * glide.SPEED)
	return math.floor(x * 2 + 0.5) / 2 -- half pixels: sharp on a 2x screen
end

--- From the measured widths (any unit): the pixels the name is too long, and the pixels it needs.
-- ruler is the measured width of a piece that is rulerPx wide and stands at the name's end.
function glide.measure(view, strip, ruler, rulerPx)
	if not (view and strip and ruler) or view <= 0 or ruler <= 0 or strip < ruler then return nil end
	local unit = ruler / rulerPx
	local full = (strip - ruler) / unit
	return { distance = math.max(0, full - view / unit), full = full, view = view / unit, unit = unit }
end

return glide
