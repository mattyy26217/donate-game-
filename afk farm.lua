local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "@buriedinplainview | donate game (best version)",
    LoadingTitle = "Donate Game Autofarm",
    LoadingSubtitle = "by mattyy <3",
    Theme = "Default",
    ToggleUIKeybind = "v",
    DisableRayfieldPrompts = true,
    DisableBuildWarnings = true,
    KeySystem = false,
})

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")
local LocalPlayer = Players.LocalPlayer

-- State / defaults
local antiAfkEnabled = true
local antiLagEmittersOnly = true
local autoClaimEnabled = false
local autoClaimRunning = false
local claimAttempts = 3
local claimDelay = 1
local serverHopDelay = 20 -- minutes
local currentTrack = nil

-- Utility: safe character retrieval
local function safeCharacter()
    return LocalPlayer and (LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait())
end

-- Anti-AFK
Players.LocalPlayer.Idled:Connect(function()
    if not antiAfkEnabled then return end
    pcall(function()
        VirtualUser:CaptureController()
        if VirtualUser.Button2Down and VirtualUser.Button2Up then
            VirtualUser:Button2Down(Vector2.new(0,0))
            task.wait(0.06)
            VirtualUser:Button2Up(Vector2.new(0,0))
        elseif VirtualUser.ClickButton2 then
            VirtualUser:ClickButton2(Vector2.new(0,0))
        end
    end)
end)

-- Anti-lag: disable emitters/trails only
local function disableEmittersOnly()
    for _, obj in ipairs(workspace:GetDescendants()) do
        pcall(function()
            if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
                obj.Enabled = false
            end
        end)
    end
end

-- Equip helpers
local function equipFromBackpack(name)
    local player = LocalPlayer
    if not player then return end
    local backpack = player:FindFirstChildOfClass("Backpack") or player:WaitForChild("Backpack", 5)
    if not backpack then return end
    local tool = backpack:FindFirstChild(name)
    if tool and player.Character and player.Character:FindFirstChild("Humanoid") then
        pcall(function() player.Character.Humanoid:EquipTool(tool) end)
    end
end
local function equipDonationSign() equipFromBackpack("Donation Sign") end
local function equipButtonsSign() equipFromBackpack("Buttons Sign") end

-- Server hop (pagination)
local function ServerHop(minPlayers, maxPlayers)
    minPlayers = minPlayers or 20
    maxPlayers = maxPlayers or 28
    local placeId = game.PlaceId
    local jobId = game.JobId
    local cursor = ""
    local candidates = {}
    while true do
        local url = "https://games.roblox.com/v1/games/"..placeId.."/servers/Public?sortOrder=2&limit=100"..(cursor ~= "" and "&cursor="..cursor or "")
        local ok, res = pcall(function() return game:HttpGet(url) end)
        if not ok or not res then break end
        local ok2, data = pcall(function() return HttpService:JSONDecode(res) end)
        if not ok2 or not data or not data.data then break end
        for _, server in ipairs(data.data) do
            if server.id ~= jobId and server.playing >= minPlayers and server.playing <= maxPlayers and server.playing < (server.maxPlayers or 1000) then
                table.insert(candidates, server.id)
            end
        end
        if data.nextPageCursor then cursor = data.nextPageCursor else break end
    end
    if #candidates > 0 then
        pcall(function() TeleportService:TeleportToPlaceInstance(placeId, candidates[math.random(1, #candidates)], LocalPlayer) end)
    end
end

-- Booth helpers (claim)
local function getBoothOwner(booth)
    if not booth then return nil end
    local ok, owner = pcall(function() return booth:GetAttribute("Owner") end)
    if ok and owner and tostring(owner) ~= "" then return tostring(owner) end
    local ownerChild = booth:FindFirstChild("Owner") or booth:FindFirstChild("owner")
    if ownerChild and ownerChild.Value ~= nil then return tostring(ownerChild.Value) end
    local plot = booth:FindFirstChild("Plot")
    if plot then
        local ok2, plotOwner = pcall(function() return plot:GetAttribute("Owner") end)
        if ok2 and plotOwner and tostring(plotOwner) ~= "" then return tostring(plotOwner) end
        local pOwnerChild = plot:FindFirstChild("Owner") or plot:FindFirstChild("owner")
        if pOwnerChild and pOwnerChild.Value ~= nil then return tostring(pOwnerChild.Value) end
    end
    return nil
end

local function getTeleportCFrame(booth)
    if not booth then return nil end
    local candidates = { booth:FindFirstChild("Plot"), booth:FindFirstChild("WorldPivot"), booth.PrimaryPart }
    for _, v in ipairs(candidates) do
        if v then
            if v:IsA("BasePart") then return v.CFrame end
            if v.ClassName == "CFrameValue" then return v.Value end
            if v:IsA("Model") then
                local ok, pivot = pcall(function() return v:GetPivot() end)
                if ok and pivot then return pivot end
            end
        end
    end
    for _, d in ipairs(booth:GetDescendants()) do if d:IsA("BasePart") then return d.CFrame end end
    return nil
end

local function isBoothClaimed()
    local boothsFolder = workspace:FindFirstChild("booths")
    if not boothsFolder then return false end
    for _, booth in ipairs(boothsFolder:GetChildren()) do
        if booth.Name == "Booth" then
            local owner = getBoothOwner(booth)
            if owner and owner == LocalPlayer.Name then return true end
        end
    end
    return false
end

local function claimBoothLoop()
    if autoClaimRunning then return end
    autoClaimRunning = true
    local boothsFolder = workspace:FindFirstChild("booths") or workspace:WaitForChild("booths", 10)
    local setupRemote = ReplicatedStorage:FindFirstChild("SetupBooth")
    local bloxRemote = ReplicatedStorage:FindFirstChild("BloxbizRemotes") and ReplicatedStorage.BloxbizRemotes:FindFirstChild("OnSendGuiImpressions")
    while not isBoothClaimed() do
        for _, booth in ipairs(boothsFolder:GetChildren()) do
            if booth.Name == "Booth" and booth:FindFirstChild("Plot") then
                local owner = getBoothOwner(booth)
                if not owner or owner == "" then
                    local cframe = getTeleportCFrame(booth)
                    if cframe and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
                        LocalPlayer.Character.HumanoidRootPart.CFrame = cframe + Vector3.new(0,3,0)
                        task.wait(0.4)
                        for attempt = 1, claimAttempts do
                            local firedOk = false
                            if setupRemote then
                                pcall(function() setupRemote:FireServer(booth) end)
                                firedOk = true
                            elseif bloxRemote then
                                local args = {{{button_path = "ProximityPrompts.Prompt.TextButton", button_name = "TextButton"}}}
                                pcall(function() bloxRemote:FireServer(unpack(args)) end)
                                firedOk = true
                            end
                            task.wait(claimDelay)
                            if isBoothClaimed() then autoClaimRunning = false return true end
                            if not firedOk then break end
                        end
                    end
                end
            end
        end
        task.wait(0.8)
    end
    autoClaimRunning = false
    return false
end

local function autoClaimAndEquip()
    if autoClaimRunning then return end
    autoClaimRunning = true
    equipButtonsSign()
    claimBoothLoop()
    autoClaimRunning = false
end

-- HUD
local function createHUD()
    local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui") or Players.LocalPlayer:WaitForChild("PlayerGui")
    if playerGui:FindFirstChild("DonateScriptHUD") then return end
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "DonateScriptHUD"
    screenGui.ResetOnSpawn = false
    screenGui.Parent = playerGui

    local frame = Instance.new("Frame", screenGui)
    frame.Size = UDim2.new(0, 280, 0, 120)
    frame.Position = UDim2.new(0, 10, 0, 10)
    frame.BackgroundColor3 = Color3.fromRGB(30,30,30)
    frame.BorderSizePixel = 0

    local header = Instance.new("TextLabel", frame)
    header.Size = UDim2.new(1, -12, 0, 22)
    header.Position = UDim2.new(0, 6, 0, 6)
    header.BackgroundTransparency = 1
    header.Text = "Donate Script HUD"
    header.TextColor3 = Color3.fromRGB(220,220,220)
    header.Font = Enum.Font.SourceSansSemibold
    header.TextSize = 14
    header.TextXAlignment = Enum.TextXAlignment.Left

    local status = Instance.new("TextLabel", frame)
    status.Size = UDim2.new(1, -12, 0, 18)
    status.Position = UDim2.new(0, 6, 0, 34)
    status.BackgroundTransparency = 1
    status.TextColor3 = Color3.fromRGB(200,200,200)
    status.Font = Enum.Font.SourceSans
    status.TextSize = 14

    local playersLbl = Instance.new("TextLabel", frame)
    playersLbl.Size = UDim2.new(1, -12, 0, 18)
    playersLbl.Position = UDim2.new(0, 6, 0, 56)
    playersLbl.BackgroundTransparency = 1
    playersLbl.TextColor3 = Color3.fromRGB(200,200,200)
    playersLbl.Font = Enum.Font.SourceSans
    playersLbl.TextSize = 14

    spawn(function()
        while task.wait(0.7) do
            status.Text = "AutoClaim: "..tostring(autoClaimEnabled).." | Anti-AFK: "..tostring(antiAfkEnabled)
            playersLbl.Text = "Players: "..#Players:GetPlayers()
        end
    end)
end

-- Black overlay showing Raised and US local time
local function createBlackOverlay()
    local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui") or Players.LocalPlayer:WaitForChild("PlayerGui")
    if playerGui:FindFirstChild("DonateBlackOverlay") then playerGui.DonateBlackOverlay:Destroy() end

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "DonateBlackOverlay"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
    screenGui.Parent = playerGui

    local black = Instance.new("Frame", screenGui)
    black.AnchorPoint = Vector2.new(0.5, 0.5)
    black.Size = UDim2.new(1, 0, 1, 0)
    black.Position = UDim2.new(0.5, 0, 0.5, 0)
    black.BackgroundColor3 = Color3.fromRGB(0,0,0)
    black.BorderSizePixel = 0

    local title = Instance.new("TextLabel", black)
    title.AnchorPoint = Vector2.new(0.5, 0)
    title.Position = UDim2.new(0.5, 0, 0, 18)
    title.Size = UDim2.new(0.6, 0, 0, 48)
    title.BackgroundTransparency = 1
    title.Text = "Donate Game 💸"
    title.TextColor3 = Color3.fromRGB(255,255,255)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 34
    title.TextWrapped = true
    title.TextScaled = true

    local robuxLabel = Instance.new("TextLabel", black)
    robuxLabel.AnchorPoint = Vector2.new(0.5, 0.5)
    robuxLabel.Position = UDim2.new(0.5, 0, 0.5, -8)
    robuxLabel.Size = UDim2.new(0.8, 0, 0, 70)
    robuxLabel.BackgroundTransparency = 1
    robuxLabel.TextColor3 = Color3.fromRGB(255,255,255)
    robuxLabel.Font = Enum.Font.Gotham
    robuxLabel.TextSize = 28
    robuxLabel.TextScaled = true
    robuxLabel.Text = "Raised: 0"

    local timeLabel = Instance.new("TextLabel", black)
    timeLabel.AnchorPoint = Vector2.new(0.5, 1)
    timeLabel.Position = UDim2.new(0.5, 0, 1, -22)
    timeLabel.Size = UDim2.new(0.6, 0, 0, 20)
    timeLabel.BackgroundTransparency = 1
    timeLabel.TextColor3 = Color3.fromRGB(200,200,200)
    timeLabel.Font = Enum.Font.Gotham
    timeLabel.TextSize = 16
    timeLabel.Text = "Local Time (US): --:--:--"

    local function getRaisedValue()
        local ls = Players.LocalPlayer:FindFirstChild("leaderstats")
        if ls then
            for _, v in ipairs(ls:GetChildren()) do
                local n = v.Name:lower()
                if n:find("robux") or n:find("raised") or n:find("donat") or n:find("donation") or n:find("money") or n:find("cash") then
                    return tonumber(v.Value) or 0
                end
            end
        end
        local ok, attr = pcall(function() return Players.LocalPlayer:GetAttribute("Raised") end)
        if ok and tonumber(attr) then return tonumber(attr) end
        return 0
    end

    spawn(function()
        while screenGui.Parent do
            local raised = getRaisedValue()
            robuxLabel.Text = "Raised: "..tostring(raised)
            local timeStr = os.date("%I:%M:%S %p")
            timeLabel.Text = "Local Time (US): "..timeStr
            task.wait(1)
        end
    end)
end

-- Character join behavior
local function onCharacterAdded(character)
    task.wait(0.8)
    for i = 1, 3 do
        pcall(equipDonationSign)
        task.wait(0.25)
    end
    pcall(function()
        math.randomseed(os.time() + tonumber(tostring(tick()):sub(-6)))
        local chosen = joinEmotes[math.random(1, #joinEmotes)]
        if chosen then playEmoteById(chosen, 1, true) end
    end)
    if antiLagEmittersOnly then pcall(disableEmittersOnly) end
    if autoClaimEnabled then spawn(autoClaimAndEquip) end
end

Players.LocalPlayer.CharacterAdded:Connect(onCharacterAdded)
if Players.LocalPlayer.Character then spawn(function() onCharacterAdded(Players.LocalPlayer.Character) end) end

-- Initial startup
if antiLagEmittersOnly then pcall(disableEmittersOnly) end
pcall(function() createHUD() end)
pcall(function() createBlackOverlay() end)

-- Rayfield UI
local necTab = Window:CreateTab("Necessities", 4483362458)
necTab:CreateParagraph({ Title = "Notice", Content = "Use responsibly." })

necTab:CreateButton({ Name = "Equip Donation Sign", Callback = equipDonationSign })
necTab:CreateButton({ Name = "Equip Buttons Sign", Callback = equipButtonsSign })
necTab:CreateButton({ Name = "Stop All Animations", Callback = stopAllAnimations })

necTab:CreateToggle({
    Name = "Anti-AFK (prevent idle kick)",
    CurrentValue = antiAfkEnabled,
    Callback = function(v) antiAfkEnabled = v end
})

necTab:CreateToggle({
    Name = "Anti-Lag (Disable Emitters Only)",
    CurrentValue = antiLagEmittersOnly,
    Callback = function(v)
        antiLagEmittersOnly = v
        if v then pcall(disableEmittersOnly) end
    end
})

local serverTab = Window:CreateTab("Server", 4483362458)
serverTab:CreateButton({ Name = "Server Hop (20-28)", Callback = function() ServerHop(20,28) end })
serverTab:CreateSlider({
    Name = "Server Hop Delay (minutes)",
    Range = {5, 120},
    Increment = 1,
    CurrentValue = serverHopDelay,
    Callback = function(v) serverHopDelay = v end
})

spawn(function()
    while true do
        task.wait(math.max(1, serverHopDelay) * 60)
        pcall(function() ServerHop(20,28) end)
    end
end)

local goalTab = Window:CreateTab("Donation sign goal!", 4483362458)
goalTab:CreateSlider({ Name = "Claim Attempts", Range = {1, 6}, Increment = 1, CurrentValue = claimAttempts, Callback = function(v) claimAttempts = v end })
goalTab:CreateSlider({ Name = "Delay Between Attempts", Range = {0.2, 3}, Increment = 0.1, CurrentValue = claimDelay, Callback = function(v) claimDelay = v end })
goalTab:CreateToggle({ Name = "Auto Claim Booth", CurrentValue = autoClaimEnabled, Callback = function(v) autoClaimEnabled = v if v and LocalPlayer.Character then spawn(autoClaimAndEquip) end end })
goalTab:CreateButton({ Name = "Start Auto-Claim Now", Callback = function() spawn(autoClaimAndEquip) end })
goalTab:CreateButton({ Name = "Equip Buttons Sign", Callback = equipButtonsSign })

print("Donate Game script loaded. (removed emotes due issues >_<)")