-- ============================================
-- スクリプトA：蜘蛛生成＆完全追従＆UI（API認証・坂対応）
-- ============================================

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer

LocalPlayer.CameraMode = Enum.CameraMode.Classic
LocalPlayer.CameraMaxZoomDistance = 35
LocalPlayer.CameraMinZoomDistance = 12

-- ============================================
-- 起動ローディング演出
-- ============================================

print("Quad Spider loaded!")

do
    local gui = Instance.new("ScreenGui")
    gui.Name = "SpiderLoader"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

    local overlay = Instance.new("Frame")
    overlay.Size = UDim2.new(1, 0, 1, 0)
    overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    overlay.BackgroundTransparency = 1
    overlay.BorderSizePixel = 0
    overlay.Parent = gui

    local panel = Instance.new("Frame")
    panel.Size = UDim2.new(0, 360, 0, 70)
    panel.Position = UDim2.new(0.5, -180, 0.5, -35)
    panel.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
    panel.BackgroundTransparency = 1
    panel.BorderSizePixel = 0
    panel.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 12)
    corner.Parent = panel

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(80, 255, 140)
    stroke.Thickness = 2
    stroke.Transparency = 0.3
    stroke.Parent = panel

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -20, 0, 50)
    label.Position = UDim2.new(0, 10, 0, 10)
    label.BackgroundTransparency = 1
    label.Text = "Quad Spider loaded!"
    label.TextColor3 = Color3.fromRGB(100, 255, 150)
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.TextTransparency = 1
    label.Parent = panel

    task.spawn(function()
        for i = 0, 1, 0.05 do
            overlay.BackgroundTransparency = 1 - (0.4 * i)
            panel.BackgroundTransparency = 1 - (0.9 * i)
            label.TextTransparency = 1 - i
            task.wait(0.02)
        end
        task.wait(2.0)
        for i = 1, 0, -0.05 do
            overlay.BackgroundTransparency = 1 - (0.4 * i)
            panel.BackgroundTransparency = 1 - (0.9 * i)
            label.TextTransparency = 1 - i
            task.wait(0.02)
        end
        gui:Destroy()
    end)
end

-- ============================================
-- 設定
-- ============================================

local CONFIG = {
    BoardSize      = Vector3.new(10, 0.6, 12),
    TargetHeight   = 4.0,
    StartHeight    = 0.35,
    RiseSpeed      = 2.0,
    PlankCount     = 6,
    PlatformColor  = Color3.fromRGB(230, 220, 200),
    UpperLen       = 8,
    LowerLen       = 12,
    LegThickness   = 1.4,
    LegColor       = Color3.fromRGB(40, 40, 40),
    LegOffsets = {
        { front =  5.0, side = -4.2, pair = 1 },
        { front =  5.0, side =  4.2, pair = 2 },
        { front = -5.0, side = -4.2, pair = 2 },
        { front = -5.0, side =  4.2, pair = 1 },
    },
    StepHeight     = 2.5,
}

-- ============================================
-- Key認証（Render API問い合わせ・リトライ付き）
-- ============================================

local API_URL = "https://quadspiderapi.onrender.com/check?key="

local function checkKey(input)
    for attempt = 1, 3 do
        local ok, response = pcall(function()
            return game:HttpGet(API_URL .. HttpService:UrlEncode(input))
        end)
        if ok then
            local ok2, data = pcall(function()
                return HttpService:JSONDecode(response)
            end)
            if ok2 then
                if data.valid then
                    return true, "OK"
                elseif data.reason == "revoked" then
                    return false, "このKeyは無効化されています"
                else
                    return false, "Keyが無効です"
                end
            end
        end
        task.wait(5)
    end
    return false, "通信エラー（サーバー起動待ち）"
end

-- ============================================
-- 状態
-- ============================================

local spiderActive = false
local spiderModel, hrp, humanoid
local heartbeatConn = nil
local spiderCF = CFrame.new()
local groundY = 0
local thirdPerson = true
local legData = {}
local currentHeight = 0

shared.SpiderCF = CFrame.new()
shared.SpiderActive = false

-- ============================================
-- UI
-- ============================================

local function createUI()
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "QuadSpiderUI"
    screenGui.ResetOnSpawn = false
    screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 300, 0, 240)
    frame.Position = UDim2.new(0.5, -150, 0.5, -120)
    frame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    frame.BorderSizePixel = 0
    frame.Parent = screenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = frame

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -40, 0, 36)
    title.BackgroundTransparency = 1
    title.Text = "Quad Spider"
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.TextScaled = true
    title.Font = Enum.Font.GothamBold
    title.Parent = frame

    local minBtn = Instance.new("TextButton")
    minBtn.Size = UDim2.new(0, 30, 0, 30)
    minBtn.Position = UDim2.new(1, -34, 0, 3)
    minBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
    minBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    minBtn.Text = "−"
    minBtn.TextScaled = true
    minBtn.Font = Enum.Font.GothamBold
    minBtn.Parent = frame

    local keyBox = Instance.new("TextBox")
    keyBox.Size = UDim2.new(1, -20, 0, 32)
    keyBox.Position = UDim2.new(0, 10, 0, 44)
    keyBox.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
    keyBox.TextColor3 = Color3.fromRGB(255, 255, 255)
    keyBox.PlaceholderText = "Keyを入力..."
    keyBox.Text = ""
    keyBox.TextScaled = true
    keyBox.Font = Enum.Font.Gotham
    keyBox.Parent = frame

    local authBtn = Instance.new("TextButton")
    authBtn.Size = UDim2.new(1, -20, 0, 32)
    authBtn.Position = UDim2.new(0, 10, 0, 82)
    authBtn.BackgroundColor3 = Color3.fromRGB(60, 120, 60)
    authBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    authBtn.Text = "認証"
    authBtn.TextScaled = true
    authBtn.Font = Enum.Font.GothamBold
    authBtn.Parent = frame

    local status = Instance.new("TextLabel")
    status.Size = UDim2.new(1, -20, 0, 24)
    status.Position = UDim2.new(0, 10, 0, 120)
    status.BackgroundTransparency = 1
    status.Text = "未認証"
    status.TextColor3 = Color3.fromRGB(255, 100, 100)
    status.TextScaled = true
    status.Font = Enum.Font.Gotham
    status.Parent = frame

    local spawnBtn = Instance.new("TextButton")
    spawnBtn.Size = UDim2.new(0.5, -15, 0, 32)
    spawnBtn.Position = UDim2.new(0, 10, 0, 148)
    spawnBtn.BackgroundColor3 = Color3.fromRGB(60, 90, 160)
    spawnBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    spawnBtn.Text = "出現"
    spawnBtn.TextScaled = true
    spawnBtn.Font = Enum.Font.GothamBold
    spawnBtn.Visible = false
    spawnBtn.Parent = frame

    local removeBtn = Instance.new("TextButton")
    removeBtn.Size = UDim2.new(0.5, -15, 0, 32)
    removeBtn.Position = UDim2.new(0.5, 5, 0, 148)
    removeBtn.BackgroundColor3 = Color3.fromRGB(160, 60, 60)
    removeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    removeBtn.Text = "削除"
    removeBtn.TextScaled = true
    removeBtn.Font = Enum.Font.GothamBold
    removeBtn.Visible = false
    removeBtn.Parent = frame

    local camBtn = Instance.new("TextButton")
    camBtn.Size = UDim2.new(1, -20, 0, 32)
    camBtn.Position = UDim2.new(0, 10, 0, 192)
    camBtn.BackgroundColor3 = Color3.fromRGB(100, 100, 160)
    camBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    camBtn.Text = "3人称:ON"
    camBtn.TextScaled = true
    camBtn.Font = Enum.Font.GothamBold
    camBtn.Visible = false
    camBtn.Parent = frame

    local minimized = false
    local function setMinimized(state)
        minimized = state
        keyBox.Visible = not state
        authBtn.Visible = not state
        status.Visible = not state
        spawnBtn.Visible = (not state) and spawnBtn.Visible
        removeBtn.Visible = (not state) and removeBtn.Visible
        camBtn.Visible = (not state) and camBtn.Visible
        frame.Size = state and UDim2.new(0, 160, 0, 36) or UDim2.new(0, 300, 0, 240)
        minBtn.Text = state and "+" or "−"
    end

    minBtn.MouseButton1Click:Connect(function()
        setMinimized(not minimized)
    end)

    local dragging, dragStart, startPos
    frame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)

    return {
        frame = frame, keyBox = keyBox, authBtn = authBtn, status = status,
        spawnBtn = spawnBtn, removeBtn = removeBtn, camBtn = camBtn,
        minBtn = minBtn, setMinimized = setMinimized,
    }
end

-- ============================================
-- FPS表示
-- ============================================

do
    local fpsGui = Instance.new("ScreenGui")
    fpsGui.Name = "SpiderFPS"
    fpsGui.ResetOnSpawn = false
    fpsGui.IgnoreGuiInset = true
    fpsGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

    local fpsLabel = Instance.new("TextLabel")
    fpsLabel.Size = UDim2.new(0, 100, 0, 24)
    fpsLabel.Position = UDim2.new(1, -110, 0, 10)
    fpsLabel.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    fpsLabel.BackgroundTransparency = 0.4
    fpsLabel.TextColor3 = Color3.fromRGB(100, 255, 150)
    fpsLabel.Text = "FPS: --"
    fpsLabel.TextScaled = true
    fpsLabel.Font = Enum.Font.GothamBold
    fpsLabel.Parent = fpsGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = fpsLabel

    local lastTime = os.clock()
    local frames = 0
    RunService.RenderStepped:Connect(function()
        frames = frames + 1
        local now = os.clock()
        if now - lastTime >= 0.5 then
            local fps = math.floor(frames / (now - lastTime))
            fpsLabel.Text = "FPS: " .. fps
            frames = 0
            lastTime = now
        end
    end)
end

-- ============================================
-- 補助関数
-- ============================================

local function placeSegment(parts, startPos, endPos)
    local dir = endPos - startPos
    local len = dir.Magnitude
    if len < 0.01 then return end
    local segLen = len / #parts
    for j, p in ipairs(parts) do
        local pos = startPos + dir.Unit * (segLen * (j - 0.5))
        p.CFrame = CFrame.lookAt(pos, pos + dir.Unit)
        p.Size = Vector3.new(CONFIG.LegThickness, CONFIG.LegThickness, segLen - 0.2)
    end
end

local function getGroundInfo(character)
    local pos = hrp.Position
    local ray = Ray.new(pos, Vector3.new(0, -50, 0))
    local hitPart, hitPos = workspace:FindPartOnRay(ray, character)
    local gy = hitPos and hitPos.Y or 0

    local look = hrp.CFrame.LookVector
    local flatLook = Vector3.new(look.X, 0, look.Z)
    if flatLook.Magnitude < 0.001 then
        flatLook = Vector3.new(0, 0, -1)
    end
    flatLook = flatLook.Unit

    local yawCF = CFrame.lookAt(Vector3.zero, flatLook)
    return gy, yawCF
end

-- ============================================
-- 蜘蛛生成
-- ============================================

local function spawnSpider()
    if spiderActive then return end
    spiderActive = true
    currentHeight = CONFIG.StartHeight

    local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    hrp = character:WaitForChild("HumanoidRootPart")
    humanoid = character:WaitForChild("Humanoid")

    local gy, yawCF = getGroundInfo(character)
    groundY = gy

    spiderModel = Instance.new("Model")
    spiderModel.Name = "QuadSpider"

    local totalWidth = CONFIG.BoardSize.X
    local plankWidth = totalWidth / CONFIG.PlankCount
    for i = 1, CONFIG.PlankCount do
        local plank = Instance.new("Part")
        plank.Name = "Plank" .. i
        plank.Size = Vector3.new(plankWidth - 0.15, CONFIG.BoardSize.Y, CONFIG.BoardSize.Z)
        plank.Anchored = true
        plank.CanCollide = false
        plank.Massless = true
        plank.Color = CONFIG.PlatformColor
        plank.Material = Enum.Material.Wood
        plank.Parent = spiderModel

        local xOffset = -totalWidth / 2 + plankWidth / 2 + (i - 1) * plankWidth
        plank.CFrame = CFrame.new(xOffset, 0, 0)
    end

    legData = {}
    for i, offset in ipairs(CONFIG.LegOffsets) do
        local segModel = Instance.new("Model")
        segModel.Name = "Leg" .. i
        segModel.Parent = spiderModel

        local upperParts = {}
        for j = 1, 4 do
            local b = Instance.new("Part")
            b.Name = "Upper" .. j
            b.Size = Vector3.new(CONFIG.LegThickness, CONFIG.LegThickness, CONFIG.UpperLen / 4 - 0.3)
            b.Anchored = true
            b.CanCollide = false
            b.Massless = true
            b.Color = CONFIG.LegColor
            b.Parent = segModel
            upperParts[j] = b
        end
        local lowerParts = {}
        for j = 1, 4 do
            local b = Instance.new("Part")
            b.Name = "Lower" .. j
            b.Size = Vector3.new(CONFIG.LegThickness, CONFIG.LegThickness, CONFIG.LowerLen / 4 - 0.3)
            b.Anchored = true
            b.CanCollide = false
            b.Massless = true
            b.Color = CONFIG.LegColor
            b.Parent = segModel
            lowerParts[j] = b
        end

        legData[i] = {
            offset = offset, pair = offset.pair,
            upper = upperParts, lower = lowerParts,
            stepping = false, stepT = 0,
            footPos = Vector3.new(), targetFoot = Vector3.new()
        }
    end

    spiderModel.Parent = workspace

    spiderCF = CFrame.new(hrp.Position.X, groundY + currentHeight, hrp.Position.Z) * yawCF
    spiderModel:PivotTo(spiderCF)

    for _, leg in ipairs(legData) do
        local offset = leg.offset
        local shoulderPos = (spiderCF * CFrame.new(offset.side, 0, -offset.front)).Position
        local outwardDir = (spiderCF.LookVector * offset.front + spiderCF.RightVector * offset.side)
        outwardDir = Vector3.new(outwardDir.X, 0, outwardDir.Z).Unit
        leg.footPos = Vector3.new(shoulderPos.X, groundY, shoulderPos.Z) + outwardDir * 8
        leg.targetFoot = leg.footPos
    end

    local stepToggle = 1
    local lastStepTime = 0

    heartbeatConn = RunService.Heartbeat:Connect(function(delta)
        if not hrp or not hrp.Parent or not spiderModel or not spiderModel.Parent then return end

        local gy, yawCF = getGroundInfo(character)
        groundY = gy

        if currentHeight < CONFIG.TargetHeight then
            currentHeight = math.min(CONFIG.TargetHeight, currentHeight + CONFIG.RiseSpeed * delta)
        end

        spiderCF = CFrame.new(hrp.Position.X, groundY + currentHeight, hrp.Position.Z) * yawCF
        spiderModel:PivotTo(spiderCF)
        shared.SpiderCF = spiderCF
        shared.SpiderActive = true

        local moved = humanoid.MoveDirection.Magnitude > 0.1

        local now = tick()
        if now - lastStepTime > 0.35 then
            lastStepTime = now
            stepToggle = (stepToggle == 1) and 2 or 1
        end

        for _, leg in ipairs(legData) do
            local offset = leg.offset
            local shoulderPos = (spiderCF * CFrame.new(offset.side, 0, -offset.front)).Position
            local outwardDir = (spiderCF.LookVector * offset.front + spiderCF.RightVector * offset.side)
            outwardDir = Vector3.new(outwardDir.X, 0, outwardDir.Z).Unit
            local target = Vector3.new(shoulderPos.X, groundY, shoulderPos.Z) + outwardDir * 8

            if moved then
                if not leg.stepping and (leg.footPos - target).Magnitude > 3 and leg.pair == stepToggle then
                    leg.stepping = true
                    leg.stepT = 0
                    leg.stepFrom = leg.footPos
                    leg.targetFoot = target
                end

                if leg.stepping then
                    leg.stepT = leg.stepT + delta * 5
                    if leg.stepT >= 1 then
                        leg.stepT = 1
                        leg.stepping = false
                        leg.footPos = leg.targetFoot
                    else
                        local t = leg.stepT
                        local pos = leg.stepFrom:Lerp(leg.targetFoot, t)
                        pos = pos + Vector3.new(0, math.sin(t * math.pi) * CONFIG.StepHeight, 0)
                        leg.footPos = pos
                    end
                end
            else
                leg.footPos = target
            end

            local kneePos = (shoulderPos + leg.footPos) / 2 + Vector3.new(0, 6, 0)
            placeSegment(leg.upper, shoulderPos, kneePos)
            placeSegment(leg.lower, kneePos, leg.footPos)
        end
    end)
end

local function removeSpider()
    if not spiderActive then return end
    spiderActive = false
    shared.SpiderActive = false
    if heartbeatConn then heartbeatConn:Disconnect() heartbeatConn = nil end
    if spiderModel then spiderModel:Destroy() spiderModel = nil end
    legData = {}
end

-- ============================================
-- UI起動（ロード画面が消えてから）
-- ============================================

task.wait(3.5)

local ui = createUI()

ui.authBtn.MouseButton1Click:Connect(function()
    ui.status.Text = "認証中..."
    ui.status.TextColor3 = Color3.fromRGB(255, 255, 0)

    local ok, msg = checkKey(ui.keyBox.Text)
    if ok then
        ui.status.Text = "認証済み"
        ui.status.TextColor3 = Color3.fromRGB(100, 255, 100)
        ui.spawnBtn.Visible = true
        ui.removeBtn.Visible = true
        ui.camBtn.Visible = true
        ui.authBtn.Visible = false
        ui.keyBox.Visible = false
    else
        ui.status.Text = msg
        ui.status.TextColor3 = Color3.fromRGB(255, 100, 100)
    end
end)

ui.spawnBtn.MouseButton1Click:Connect(function() spawnSpider() end)
ui.removeBtn.MouseButton1Click:Connect(function() removeSpider() end)

ui.camBtn.MouseButton1Click:Connect(function()
    thirdPerson = not thirdPerson
    if thirdPerson then
        LocalPlayer.CameraMode = Enum.CameraMode.Classic
        ui.camBtn.Text = "3人称:ON"
    else
        LocalPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
        ui.camBtn.Text = "3人称:OFF"
    end
end)

LocalPlayer.CharacterAdded:Connect(function() if spiderActive then removeSpider() end end)
