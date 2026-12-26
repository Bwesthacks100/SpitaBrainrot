--!strict
-- Single place that declares remotes. Server creates them; client waits for them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	"ChargeBegin", -- client -> server
	"ChargeRelease", -- client -> server (claimedElapsed: number)
	"ChargeCancel", -- client -> server
	"ShotResult", -- server -> clients (ShotResult)
	"ShotRejected", -- server -> shooter (reason: string)
	"ProfileSync", -- server -> client (bestDistance, settings)
	"SetSetting", -- client -> server (key: string, value: boolean)
	"RunState", -- server -> clients (Types.RunState); Reveal/Countdown go to the runner only
	"RunSync", -- server -> runner (Types.RunSync), wall position every Config.Chase.SyncInterval
	"PlaceCreature", -- client -> server (itemId: string); validated against the inventory
	"PlaceResult", -- server -> client (itemId: string, ok: boolean, reason: string?); "base_full" offers Equip best
	"RunFinishClaim", -- client -> server (runId: number); the server re-samples, the claim proves nothing
	"EconomyRequest", -- client -> server (action: string, a: any, b: any); every action is validated and rate-limited
	"EconomyReply", -- server -> client (action: string, ok: boolean, reason: string?, data: table?)
	"EconomySync", -- server -> client (snapshot table from EconomyLogic.snapshot); display only
	"ShopOpen", -- server -> client (kind: string); a stand prompt was triggered near the player
	"ProgressionRequest", -- client -> server (action: string, a: any, b: any); previews, confirmations, perks, titles, machine, fusion
	"ProgressionReply", -- server -> client (action: string, ok: boolean, reason: string?, data: table?)
	"ProgressionSync", -- server -> client (ProgressionLogic.snapshot); display only
	"UiRequest", -- client -> server (action: "sync" | "setting" | "tutorial", a: any, b: any); validated and rate-limited
	"SocialRequest", -- client -> server (action: string, a: any, b: any); invitations, offers, approvals, gifts, mailbox, visits, boards
	"SocialReply", -- server -> client (action: string, ok: boolean, reason: string?, data: table?)
	"SocialSync", -- server -> client (SocialService snapshot); display only
	"SocialAnnounce", -- server -> clients (kind: string, text: string, data: table?); rare finds, achievements, server and global alerts
	"EventsRequest", -- client -> server (action: string, a: any); chest, login, playtime, mission, calendar, returning, sync
	"EventsReply", -- server -> client (action: string, ok: boolean, reason: string?, data: table?)
	"EventsSync", -- server -> client (EventsService snapshot); display only
	"StoreRequest", -- client -> server (action: "sync" | "prompt", key: string); a prompt only opens for an available product, nothing is granted by a client
	"StoreReply", -- server -> client (action: string, ok: boolean, reason: string?)
	"StoreSync", -- server -> client (StoreLogic.snapshot); display only
	"UiSync", -- server -> client ({ settings = Types.Settings, tutorial = Types.Tutorial }); display only
	"TunnelBreach", -- server -> clients (at: Vector3); a spit blew a hole in the Crystal Caves roof; display only
	"TrainingRequest", -- client -> server (action: "sync" | "hitBegin" | "hitRelease" | "hitCancel" | "buy", track: string?); timed, placed and priced by the server
	"TrainingReply", -- server -> client (action: string, ok: boolean, reason: string?, data: table?)
	"TrainingSync", -- server -> client (TrainingLogic.snapshot); display only
	"TrainingShot", -- server -> clients: accepted training shot, cosmetic only
	"TrainingGain", -- server -> client (track: string, added: number, total: number, chargeTier: string?); the "+N" popup
}

local Remotes = {}
Remotes.Names = NAMES

local function folder(): Folder
	local f = ReplicatedStorage:FindFirstChild("Remotes")
	if f then
		return f :: Folder
	end
	if RunService:IsServer() then
		local nf = Instance.new("Folder")
		nf.Name = "Remotes"
		nf.Parent = ReplicatedStorage
		return nf
	end
	return ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Remotes.init()
	assert(RunService:IsServer(), "Remotes.init is server only")
	local f = folder()
	for _, name in NAMES do
		if not f:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = f
		end
	end
end

function Remotes.get(name: string): RemoteEvent
	return folder():WaitForChild(name) :: RemoteEvent
end

return Remotes
