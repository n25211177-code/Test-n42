-- BloxStrike HvH Compact (Delta Executor)
local Config = {
    Aimbot = {
        Enabled = true,
        SilentAim = true,
        AutoShoot = true,
        FOV = 180,
        Radius = 500,
        TargetPart = "Head", -- "Head", "Torso", "Auto"
        SwitchToTorsoHP = 50,
        TeamCheck = true,
    },
    AntiAim = {
        Enabled = true,
        Spinbot = true,
        SpinSpeed = 10,
        Jitter = false,
        JitterAngle = 45,
        Pitch = "Down", -- "Down", "Up", "None"
        PitchAngle = 80,
    },
    Visuals = {
        Enabled = true,
        BoxESP = true,
        HealthBar = true,
        TeamCheck = true,
        MaxDistance = 1000,
    },
    Misc = {
        NoRecoil = true,
        NoSpread = true,
        BunnyHop = true,
        BunnyHopKey = "Space",
    }
}

-- Services
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local UIS = game:GetService("UserInputService")
local VIM = game:GetService("VirtualInputManager")

local Heartbeat = RunService.Heartbeat
local RenderStepped = RunService.RenderStepped

-- Utility: get closest enemy
local function getClosestEnemy()
    local closest = nil
    local shortest = Config.Aimbot.Radius
    local localTeam = LocalPlayer.Team
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") then
            if not (Config.Aimbot.TeamCheck and plr.Team == localTeam) then
                local root = plr.Character.HumanoidRootPart
                local dist = (Camera.CFrame.Position - root.Position).Magnitude
                if dist <= shortest then
                    local screenPos, onScreen = Camera:WorldToViewportPoint(root.Position)
                    if onScreen then
                        local center = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
                        local screenDist = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
                        local maxFOV = (Config.Aimbot.FOV/2) * (Camera.ViewportSize.Y/2) / math.tan(math.rad(Camera.FieldOfView/2))
                        if screenDist <= maxFOV then
                            closest = plr
                            shortest = dist
                        end
                    elseif Config.Aimbot.FOV >= 180 then
                        closest = plr
                        shortest = dist
                    end
                end
            end
        end
    end
    return closest
end

-- Utility: get target part
local function getTargetPart(character)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local partName = Config.Aimbot.TargetPart
    if partName == "Auto" and humanoid and humanoid.Health <= Config.Aimbot.SwitchToTorsoHP then
        partName = "Torso"
    end
    return character:FindFirstChild(partName) or character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Head")
end

-- Silent Aim hook
if Config.Aimbot.SilentAim then
    local oldNamecall
    oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        local args = {...}
        local method = getnamecallmethod()
        if method == "FireServer" and tostring(self) == "RemoteEvent" then
            local parent = self.Parent
            if parent and (parent.Name:lower():find("shoot") or parent.Name:lower():find("fire")) then
                if Config.Aimbot.Enabled then
                    local target = getClosestEnemy()
                    if target and target.Character then
                        local part = getTargetPart(target.Character)
                        if part then
                            local newDir = (part.Position - Camera.CFrame.Position).Unit
                            return oldNamecall(self, newDir, unpack(args, 2))
                        end
                    end
                end
            end
        end
        return oldNamecall(self, ...)
    end))
end

-- Anti-Aim
local function applyAntiAim(dt)
    if not Config.AntiAim.Enabled then return end
    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return end
    local root = char.HumanoidRootPart
    local cf = root.CFrame
    if Config.AntiAim.Spinbot then
        cf = cf * CFrame.Angles(0, math.rad(Config.AntiAim.SpinSpeed * 360 * dt), 0)
    end
    if Config.AntiAim.Jitter then
        local sign = math.random(0,1) == 0 and 1 or -1
        cf = cf * CFrame.Angles(0, sign * math.rad(Config.AntiAim.JitterAngle), 0)
    end
    root.CFrame = cf
    if Config.AntiAim.Pitch ~= "None" and char:FindFirstChild("Head") then
        local angle = math.rad(Config.AntiAim.PitchAngle)
        if Config.AntiAim.Pitch == "Down" then
            char.Head.CFrame = char.Head.CFrame * CFrame.Angles(-angle, 0, 0)
        elseif Config.AntiAim.Pitch == "Up" then
            char.Head.CFrame = char.Head.CFrame * CFrame.Angles(angle, 0, 0)
        end
    end
end

-- ESP
local ESPCache = {}
local function updateESP()
    if not Config.Visuals.Enabled then return end
    local localTeam = LocalPlayer.Team
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") then
            local char = plr.Character
            local root = char.HumanoidRootPart
            local dist = (Camera.CFrame.Position - root.Position).Magnitude
            if dist > Config.Visuals.MaxDistance or (Config.Visuals.TeamCheck and plr.Team == localTeam) then
                if ESPCache[plr] then
                    for _, d in pairs(ESPCache[plr]) do d:Remove() end
                    ESPCache[plr] = nil
                end
                continue
            end
            local pos, onScreen = Camera:WorldToViewportPoint(root.Position)
            if not onScreen then
                if ESPCache[plr] then
                    for _, d in pairs(ESPCache[plr]) do d:Remove() end
                    ESPCache[plr] = nil
                end
                continue
            end
            local esp = ESPCache[plr]
            if not esp then
                esp = {
                    Box = Drawing.new("Square"),
                    Health = Drawing.new("Square"),
                    Name = Drawing.new("Text"),
                }
                esp.Box.Thickness = 2
                esp.Box.Color = Color3.fromRGB(255,255,255)
                esp.Box.Filled = false
                esp.Health.Filled = true
                esp.Name.Center = true
                esp.Name.Outline = true
                esp.Name.Color = Color3.fromRGB(255,255,255)
                esp.Name.Size = 14
                ESPCache[plr] = esp
            end
            local humanoid = char:FindFirstChildOfClass("Humanoid")
            local scale = 1000 / dist
            local boxW = 40 * scale
            local boxH = 60 * scale
            local headPos = Camera:WorldToViewportPoint((char:FindFirstChild("Head") or root).Position)
            local footPos = Camera:WorldToViewportPoint(root.Position - Vector3.new(0,3,0))
            local topY = headPos.Y
            local bottomY = footPos.Y
            local leftX = pos.X - boxW/2
            esp.Box.Position = Vector2.new(leftX, topY)
            esp.Box.Size = Vector2.new(boxW, bottomY - topY)
            esp.Box.Visible = true
            if humanoid then
                local hp = humanoid.Health / humanoid.MaxHealth
                esp.Health.Position = Vector2.new(leftX, topY - 6)
                esp.Health.Size = Vector2.new(boxW * hp, 4)
                esp.Health.Color = Color3.fromHSV(hp * 0.3, 1, 1)
                esp.Health.Visible = true
            end
            esp.Name.Text = plr.Name
            esp.Name.Position = Vector2.new(pos.X, topY - 20)
            esp.Name.Visible = true
        else
            if ESPCache[plr] then
                for _, d in pairs(ESPCache[plr]) do d:Remove() end
                ESPCache[plr] = nil
            end
        end
    end
end

-- No Recoil/Spread
local function applyNoRecoilSpread()
    if not Config.Misc.NoRecoil and not Config.Misc.NoSpread then return end
    local char = LocalPlayer.Character
    if not char then return end
    local tool = char:FindFirstChildOfClass("Tool") or (LocalPlayer.Backpack and LocalPlayer.Backpack:FindFirstChildOfClass("Tool"))
    if not tool then return end
    for _, v in ipairs(tool:GetDescendants()) do
        if v:IsA("NumberValue") or v:IsA("IntValue") or v:IsA("Vector3Value") then
            local name = v.Name:lower()
            if Config.Misc.NoRecoil and name:find("recoil") then
                if v:IsA("Vector3Value") then v.Value = Vector3.new(0,0,0) else v.Value = 0 end
            end
            if Config.Misc.NoSpread and name:find("spread") then
                if v:IsA("Vector3Value") then v.Value = Vector3.new(0,0,0) else v.Value = 0 end
            end
        end
    end
end

-- BunnyHop
local function checkBunnyHop()
    if not Config.Misc.BunnyHop then return end
    local key = Enum.KeyCode[Config.Misc.BunnyHopKey] or Enum.KeyCode.Space
    if UIS:IsKeyDown(key) then
        local char = LocalPlayer.Character
        local humanoid = char and char:FindFirstChildOfClass("Humanoid")
        if humanoid and humanoid.FloorMaterial ~= Enum.Material.Air then
            humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end

-- Main loops
Heartbeat:Connect(function(dt)
    if Config.AntiAim.Enabled then applyAntiAim(dt) end
    if Config.Aimbot.Enabled and Config.Aimbot.AutoShoot then
        local target = getClosestEnemy()
        if target and target.Character then
            local part = getTargetPart(target.Character)
            if part then
                -- Try to fire remote
                local char = LocalPlayer.Character
                if char then
                    local tool = char:FindFirstChildOfClass("Tool") or (LocalPlayer.Backpack and LocalPlayer.Backpack:FindFirstChildOfClass("Tool"))
                    if tool then
                        local remote = tool:FindFirstChild("FireServer") or tool:FindFirstChild("ShootRemote") or tool:FindFirstChild("RemoteEvent")
                        if remote and remote:IsA("RemoteEvent") then
                            remote:FireServer((part.Position - Camera.CFrame.Position).Unit)
                        else
                            VIM:SendMouseButtonEvent(0, 0, 0, true, game, 0)
                            task.wait(0.05)
                            VIM:SendMouseButtonEvent(0, 0, 0, false, game, 0)
                        end
                    end
                end
            end
        end
    end
    checkBunnyHop()
    task.spawn(function()
        task.wait(1)
        applyNoRecoilSpread()
    end)
end)

RenderStepped:Connect(updateESP)

-- Initial apply
task.spawn(applyNoRecoilSpread)

print("Compact HvH loaded")
