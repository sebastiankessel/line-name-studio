--- Work a timer of the Line Manager wants done on the next step. The game refuses to tell the place of a node from
-- a timer ("API is currently restricted", seen in the game), and a step of its own in every row would run on
-- each frame. So the timers leave their work here, and the one step the mod always has (button.script.lua) does it.
local looks = {}

local waiting = {}

function looks.add(fn) waiting[#waiting + 1] = fn end

function looks.run()
	if #waiting == 0 then return end
	local now = waiting
	waiting = {}
	for _i, fn in ipairs(now) do pcall(fn) end
end

return looks
