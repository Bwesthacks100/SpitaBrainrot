--!strict
-- The supplied Golden Kingdom water texture scrolls locally on the floor and the wall shells; no physics
-- or server writes.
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
 -- The chase walls wear shells of the same source part (MovingTexture); their textures scroll too.
 local textures = { texture }
 local walls = floor.Parent and floor.Parent:WaitForChild("MovingWalls", 5)
 for _, shell in if walls then walls:GetChildren() else {} do
  if shell:GetAttribute("MovingTexture") then
   for _, t in shell:GetChildren() do
    if t:IsA("Texture") then table.insert(textures, t) end
   end
  end
 end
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
   for _, t in textures do
    t.OffsetStudsU = (t.OffsetStudsU + elapsed * 1.5) % math.max(t.StudsPerTileU, 0.1)
   end
   elapsed = 0
  end
 end)
end
return WaterMotion
