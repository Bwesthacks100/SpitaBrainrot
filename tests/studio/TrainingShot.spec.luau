--!strict
-- Run as a client ModuleScript; verifies visible travel, impact, cleanup and no duplicate sound.
local fx = require(game.Players.LocalPlayer.PlayerScripts.Client.TrainingFx)
local origin = workspace.CurrentCamera.CFrame.Position + workspace.CurrentCamera.CFrame.LookVector * 10
fx.shot({origin = origin, impact = origin + Vector3.new(8, 0, 0), powerLevel = 10, duration = 0.4})
local ball = workspace:FindFirstChild("TrainingSpit") :: BasePart
assert(ball and not ball.CanCollide and not ball.CanTouch and not ball.CanQuery)
assert((ball.Position - origin).Magnitude < 0.01)
local count = 0
for _, p in workspace:GetChildren() do if p.Name == "SpitSoundOrigin" then count += 1 end end
assert(count == 1, "one launch sound")
task.wait(0.15)
assert(ball.Position.X > origin.X and ball.Position.X < origin.X + 8, "visible travel")
task.wait(0.26)
assert(ball.Name == "TrainingImpact", "impact occurs at arrival")
assert((ball.Position - (origin + Vector3.new(8, 0, 0))).Magnitude < 0.01)
task.wait(0.2)
assert(ball.Parent == nil, "cleanup")
return true
