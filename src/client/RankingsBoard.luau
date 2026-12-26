--!strict
-- The plaza Rankings board (ASK-54, Config.RankingsBoard). The server writes the title and the top-100 rows; this only
-- scrolls the list locally. It waits at the top, scrolls down while the camera is
-- within RankBoardViewDistance, waits at the bottom and starts over. A new board (title change) starts at the top.
-- Reduced motion keeps it at the top; nothing here changes what the board says.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local R = Config.RankingsBoard
local RankingsBoard = {}

-- The scroll offset `t` seconds into a cycle over a list `range` pixels taller than its window: pause, scroll, pause.
function RankingsBoard.offsetAt(t: number, range: number): number
	if range <= 0 then
		return 0
	end
	-- A title change resets the timer. Speed up long lists so the last rank gets its pause too.
	local available = Config.Social.BoardDisplaySeconds - 2 * R.RankBoardPauseSeconds
	local speed = math.max(R.RankBoardScrollPx, range / available)
	local scroll = range / speed
	local cycle = R.RankBoardPauseSeconds * 2 + scroll
	local u = t % cycle
	if u < R.RankBoardPauseSeconds then
		return 0
	end
	return math.min(range, (u - R.RankBoardPauseSeconds) * speed)
end

function RankingsBoard.start()
	local lobby = workspace:WaitForChild("Lobby", 30)
	local board = lobby and lobby:WaitForChild("RankingsBoard", 30)
	if not board or not board:IsA("BasePart") then
		return
	end
	local gui = board:WaitForChild("Gui", 10)
	local list = gui and gui:WaitForChild("List", 10) :: ScrollingFrame?
	local title = gui and gui:FindFirstChild("Title") :: TextLabel?
	if not list then
		return
	end
	local started = os.clock()
	if title then
		title:GetPropertyChangedSignal("Text"):Connect(function()
			started = os.clock()
		end)
	end
	RunService.Heartbeat:Connect(function()
		local cam = workspace.CurrentCamera
		local near = cam ~= nil and (cam.CFrame.Position - board.Position).Magnitude <= R.RankBoardViewDistance
		if ClientState.reducedMotion then
			list.CanvasPosition = Vector2.zero
			return
		end
		if not near then
			return
		end
		local range = list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y
		list.CanvasPosition = Vector2.new(0, RankingsBoard.offsetAt(os.clock() - started, range))
	end)
end

return RankingsBoard
