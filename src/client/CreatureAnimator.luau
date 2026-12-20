--!strict
-- Idle animations for the creatures displayed on bases (the catalog `idle` key). Purely local:
-- each client moves the models it can see; the server never changes them after placement.
-- Kinds: bob, sway, hop, spin, pulse, wobble. Models farther than Config.World.IdleAnimateDistance are left alone.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))

local CreatureAnimator = {}

type Entry = { model: Model, base: CFrame, kind: string, phase: number }
local tracked: { [Model]: Entry } = {}

function CreatureAnimator.pose(kind: string, t: number): CFrame
	if kind == "bob" then
		return CFrame.new(0, 0.35 * math.sin(t * 2.4), 0)
	elseif kind == "sway" then
		return CFrame.Angles(0, 0, math.rad(8) * math.sin(t * 1.8))
	elseif kind == "hop" then
		return CFrame.new(0, 0.9 * math.abs(math.sin(t * 2.2)), 0)
	elseif kind == "spin" then
		return CFrame.Angles(0, t * 0.9, 0)
	elseif kind == "pulse" then
		return CFrame.new(0, 0.2 + 0.2 * math.sin(t * 3.2), 0) * CFrame.Angles(0, math.rad(12) * math.sin(t * 1.5), 0)
	elseif kind == "wobble" then
		return CFrame.Angles(math.rad(6) * math.sin(t * 2.6), 0, math.rad(6) * math.cos(t * 2.1))
	end
	return CFrame.identity
end

local function register(m: Instance)
	if m:IsA("Model") and m:GetAttribute("Idle") and not tracked[m] then
		tracked[m] = { model = m, base = m:GetPivot(), kind = m:GetAttribute("Idle") :: string, phase = math.random() * 6 }
		m.AncestryChanged:Connect(function()
			if not m:IsDescendantOf(workspace) then
				tracked[m] = nil
			end
		end)
	end
end

function CreatureAnimator.start()
	-- Return models to their resting pose when motion is reduced; newly registered models
	-- already start at their base pose and stay there until the setting is disabled.
	SettingsApply.onChange(function()
		if ClientState.reducedMotion then
			for _, entry in tracked do
				entry.model:PivotTo(entry.base)
			end
		end
	end)
	local bases = workspace:WaitForChild("Bases")
	bases.DescendantAdded:Connect(register)
	for _, d in bases:GetDescendants() do
		register(d)
	end
	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam or ClientState.reducedMotion then
			return
		end
		local t = os.clock()
		for _, e in tracked do
			if (e.base.Position - cam.CFrame.Position).Magnitude <= Config.World.IdleAnimateDistance then
				e.model:PivotTo(e.base * CreatureAnimator.pose(e.kind, t + e.phase))
			end
		end
	end)
end

return CreatureAnimator
