--!strict
-- The supplied Golden Kingdom water texture scrolls locally; no physics or server writes.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local WaterMotion = {}
local started = false
function WaterMotion.start()
 if started then return end
 started = true
 local zones = workspace:WaitForChild("Alley"):WaitForChild("Zones")
 local floor
 while not floor do
  for _, zone in zones:GetChildren() do
   if zone:GetAttribute("Theme") == "Golden Kingdom" then
    local group = zone:FindFirstChild("ImportedStaticVisuals")
    floor = group and group:FindFirstChild("SuppliedFloor")
    if floor then break end
   end
  end
  if not floor then task.wait(0.2) end
 end
 local texture = floor:FindFirstChildOfClass("Texture")
 if not texture then return end
 local elapsed = 0
 RunService.Heartbeat:Connect(function(dt)
  if not floor.Parent or not texture.Parent then return end
  local character = Players.LocalPlayer.Character
  local root = character and character:FindFirstChild("HumanoidRootPart")
  if ClientState.reducedMotion or ClientState.graphics < 2 or not root
   or (root.Position - floor.Position).Magnitude > 180 then
   elapsed = 0
   return
  end
  elapsed += math.min(dt, 0.1)
  if elapsed >= 1 / 20 then
   texture.OffsetStudsU = (texture.OffsetStudsU + elapsed * 1.5) % math.max(texture.StudsPerTileU, 0.1)
   elapsed = 0
  end
 end)
end
return WaterMotion
