--!strict
-- Client mirror of server-owned values. Display only; the server decides outcomes.

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

local ClientState = {
	power = Config.Balance.StartPower,
	speedLevel = Config.Balance.StartSpeedLevel,
	bestDistance = 0,
	assist = 0, -- charge-assist bonus added to the meter before the tier is chosen (server applies the same)
	reducedMotion = false,
	shake = true,
	graphics = 3,
	settings = {} :: { [string]: any }, -- last settings the server confirmed (SettingsApply)
	tutorial = { stage = 1, done = false, skipped = false } :: { stage: number, done: boolean, skipped: boolean },
	runCamera = false, -- true while the chase owns the camera (stops flight watchdogs recovering it)
}

return ClientState
