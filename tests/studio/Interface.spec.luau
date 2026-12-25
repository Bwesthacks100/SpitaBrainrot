--!strict
-- Studio only. Paste into a ModuleScript under ServerScriptService (npm run build:place does it as
-- InterfaceSpec) and run require(game.ServerScriptService.InterfaceSpec)(). Returns the failure count.
-- Runs the REAL UiLayout / TutorialLogic / SettingsLogic / UiService.apply / DataService.migrate.

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local UiLayout = require(RS.Shared.UiLayout)
local TutorialLogic = require(RS.Shared.TutorialLogic)
local SettingsLogic = require(RS.Shared.SettingsLogic)
local DataService = require(SSS.Server.DataService)
local UiService = require(SSS.Server.UiService)

return function(): number
	local failures = 0
	local function check(name: string, cond: boolean)
		if not cond then
			failures += 1
		end
		print((cond and "PASS " or "FAIL ") .. name)
	end

	local devices = {
		{ 667, 375, true, false }, { 844, 390, true, false }, { 390, 844, true, false }, { 1024, 768, true, false },
		{ 1280, 720, false, false }, { 1920, 1080, false, false }, { 1920, 1080, false, true }, { 800, 600, false, false },
	}
	local layoutOk, targetsOk = true, true
	for _, d in devices do
		local l = UiLayout.rects(d[1], d[2], d[3], d[4], 6, 6)
		for _, r in { l.stats, l.left, l.right } do
			if not UiLayout.inside(r, l.designW, l.designH) then
				layoutOk = false
			end
		end
		if UiLayout.overlaps(l.stats, l.left) or UiLayout.overlaps(l.stats, l.right) or UiLayout.overlaps(l.left, l.right) or UiLayout.overlaps(l.left, l.reserved.bottom) or UiLayout.overlaps(l.right, l.reserved.bottom) then
			layoutOk = false
		end
		if l.button * l.scale < Config.Ui.TouchMinPixels - 1e-9 then
			targetsOk = false
		end
	end
	check("device matrix layouts fit and do not overlap", layoutOk)
	check("every rail button is a 44px touch target", targetsOk)
	check("classify", UiLayout.classify(844, 390, true, false) == "phone" and UiLayout.classify(1920, 1080, false, true) == "console")

	local f = { onPad = false, shot = false, won = false, placed = false, collected = false, treadmill = false, trainer = false, speedShop = false, spitShop = false }
	local late = table.clone(f)
	late.placed, late.speedShop = true, true
	check("tutorial starts at 1 and does not skip", TutorialLogic.stageFor(f) == 1 and TutorialLogic.stageFor(late) == 1)
	local upToCollect = { onPad = true, shot = true, won = true, placed = true, collected = true, treadmill = false, trainer = true, speedShop = true, spitShop = true }
	check("tutorial: the treadmill follows collect (ASK-54)", TutorialLogic.stageFor(upToCollect) == 6 and #TutorialLogic.steps == 9 and TutorialLogic.steps[7].target == "Trainer" and TutorialLogic.steps[8].target == "SpeedShop" and TutorialLogic.steps[9].target == "SpitShop")
	local t = TutorialLogic.default()
	local ok1 = TutorialLogic.advance(t, 3)
	local ok2 = TutorialLogic.advance(t, 2)
	check("tutorial refuses out of order, accepts next", not ok1 and ok2 and t.stage == 2)

	check("settings validate", SettingsLogic.validate("music", 5) == 1 and SettingsLogic.validate("shake", 1) == nil and SettingsLogic.validate("x", true) == nil and SettingsLogic.validate("graphics", 1.6) == 2)

	local p: any = DataService.defaultProfile()
	local a, ra = UiService.apply(p, "setting", "music", 0.3)
	local b, rb = UiService.apply(p, "setting", "music", "loud")
	check("UiService.apply stores valid and rejects invalid", a and p.settings.music == 0.3 and not b and rb == "bad_setting")
	check("UiService tutorial actions", UiService.apply(p, "tutorial", "skip", nil) and p.tutorial.done and UiService.apply(p, "tutorial", "restart", nil) and not p.tutorial.done and not UiService.apply(p, "tutorial", "advance", 9) and not UiService.apply(p, "nope", nil, nil))

	-- replay with everything already satisfied is drained one acknowledgement at a time
	local all = { onPad = true, shot = true, won = true, placed = true, collected = true, treadmill = true, trainer = true, speedShop = true, spitShop = true }
	local st = TutorialLogic.default()
	local pending, sentAt, now, sent = 0, -99, 0, 0
	for _ = 1, 100 do
		now += 0.5
		local want = TutorialLogic.nextRequest(st, all, pending, sentAt, now, Config.Tutorial.StepRetrySeconds)
		if want then
			pending, sentAt, sent = want, now, sent + 1
			if TutorialLogic.advance(st, want) then
				pending = 0
			end
		end
	end
	check("guide replay drains to done", st.done and sent == #TutorialLogic.steps)

	local old: any = DataService.migrate({ version = 3, money = 5, inventory = { { id = "a", creature = "x", rarity = "Common", distance = 1, acquired = 0 } }, settings = { reducedCameraMotion = true } })
	check("migrate keeps settings, fills defaults, veteran skips guide", old ~= nil and old.settings.reducedCameraMotion == true and old.settings.music == Config.Settings.MusicDefault and old.tutorial.done)
	local fresh: any = DataService.migrate({ version = 3 })
	check("migrate gives a new player the guide", fresh ~= nil and not fresh.tutorial.done and fresh.tutorial.stage == 1)

	print(failures == 0 and "ALL PASS" or (failures .. " FAILED"))
	return failures
end
