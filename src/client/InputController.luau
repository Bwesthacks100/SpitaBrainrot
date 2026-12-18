--!strict
-- Hold/release for mouse, touch and gamepad through ContextActionService.
-- Emits begin / release(elapsed) / cancel. Cancel never fires release.

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local InputController = {}

local HOLD, CANCEL, MOTION = "SpitHold", "SpitCancel", "SpitReducedMotion"

local holding = false
local startedAt = 0
local onBegin: (() -> ())?
local onRelease: ((elapsed: number) -> ())?
local onCancel: (() -> ())?
local onToggleMotion: (() -> ())?

function InputController.isHolding(): boolean
	return holding
end

function InputController.elapsed(): number
	return if holding then os.clock() - startedAt else 0
end

local function begin()
	if holding then
		return
	end
	holding = true
	startedAt = os.clock()
	if onBegin then
		onBegin()
	end
end

local function cancel()
	if not holding then
		return
	end
	holding = false
	if onCancel then
		onCancel()
	end
end

local function hold(_, state: Enum.UserInputState, _)
	if state == Enum.UserInputState.Begin then
		begin()
	elseif state == Enum.UserInputState.End then
		if holding then
			holding = false
			if onRelease then
				onRelease(os.clock() - startedAt)
			end
		end
	elseif state == Enum.UserInputState.Cancel then
		cancel() -- OS-level interruption (touch lost, focus loss)
	end
	return Enum.ContextActionResult.Pass
end

function InputController.start(handlers: {
	begin: () -> (),
	release: (elapsed: number) -> (),
	cancel: () -> (),
	toggleMotion: () -> (),
})
	onBegin, onRelease, onCancel, onToggleMotion = handlers.begin, handlers.release, handlers.cancel, handlers.toggleMotion

	ContextActionService:BindAction(HOLD, hold, true, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2)
	ContextActionService:SetTitle(HOLD, "Hold / Spit")
	ContextActionService:SetPosition(HOLD, UDim2.new(1, -110, 1, -130))

	ContextActionService:BindAction(CANCEL, function(_, state)
		if state == Enum.UserInputState.Begin then
			cancel()
		end
		return Enum.ContextActionResult.Sink
	end, true, Config.Input.CancelKey, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonX)
	ContextActionService:SetTitle(CANCEL, "Cancel")
	ContextActionService:SetPosition(CANCEL, UDim2.new(1, -200, 1, -80))

	ContextActionService:BindAction(MOTION, function(_, state)
		if state == Enum.UserInputState.Begin and onToggleMotion then
			onToggleMotion()
		end
		return Enum.ContextActionResult.Pass
	end, false, Config.Input.ToggleReducedMotionKey, Enum.KeyCode.ButtonY)
end

-- Forced reset (death, respawn): drop a hold without sending release.
function InputController.reset()
	cancel()
end

return InputController
