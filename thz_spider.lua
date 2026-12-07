-- THZ SPIDER | thz_07
-- UI Premium + Loading Screen

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

if getgenv().TCS_GK_Connection then
    getgenv().TCS_GK_Connection:Disconnect()
    getgenv().TCS_GK_Connection = nil
end

local CFG = {
    Ativo = false,
    AutoCatch = false,
    ESP = false,
    AntiAfk = false,
    TempoAntecipacao = 0.15, 
    CompensacaoPing = 50,    
    DistanciaCatch = 4.5,     
    CooldownCatch = 0.1,     
}

local DESVIO_TOLERANCIA = 30.0 
local lastPredictedHitPos = nil
local UltimoCatch = 0
local UltimaVelBola = 0
local busyUntil = 0
local CachedBall = nil
local BallScanTimer = 0
local ESPHighlight = nil

local function PressRealButton(objectName, fallbackText, char, hum)
    local startFolder = PlayerGui:FindFirstChild("Start")
    local imageLabel = startFolder and startFolder:FindFirstChild("ImageLabel")
    local achou = false
    if imageLabel then
        local btn = imageLabel:FindFirstChild(objectName)
        if not btn and fallbackText then
            for _, child in ipairs(imageLabel:GetDescendants()) do
                if (child:IsA("GuiButton") or child:IsA("TextButton")) and (child.Text == fallbackText or child.Name == fallbackText) then
                    btn = child; break
                end
            end
        end
        if btn then
            pcall(function()
                if firesignal then
                    firesignal(btn.MouseButton1Down)
                    firesignal(btn.MouseButton1Click)
                end
            end)
            achou = true
        end
    end
    if not achou and char and hum then
        if hum.FloorMaterial ~= Enum.Material.Air then
            pcall(function()
                hum:ChangeState(Enum.HumanoidStateType.Jumping)
                hum.Jump = true
            end)
        end
    end
    return achou
end

local function ExecutarMegaCatch(ball, char, root, hum)
    local bv = Instance.new("BodyVelocity")
    bv.Velocity = Vector3.zero
    bv.MaxForce = Vector3.new(50000, 50000, 50000)
    bv.Parent = root
    task.delay(0.2, function() if bv then bv:Destroy() end end)

    local isAlta = (ball.Position.Y - root.Position.Y) > 2.0
    PressRealButton(isAlta and "High Catch" or "Low Catch", "Dominar", char, hum)
    PressRealButton("Catch", "Dominar", char, hum)

    if firetouchinterest then
        for _, part in ipairs(char:GetChildren()) do
            if part:IsA("BasePart") then
                pcall(function() firetouchinterest(ball, part, 0); firetouchinterest(ball, part, 1) end)
            end
        end
    end
end

local function ETS_Predict_Curve(part, root)
    local vel = part.AssemblyLinearVelocity
    local flat = Vector3.new(vel.X, 0, vel.Z)
    if flat.Magnitude < 2 then return nil end
    
    local d = flat.Unit
    local rootPos = root.Position
    if (rootPos - part.Position):Dot(d) <= 0.5 then return nil end

    local pos = part.Position
    local hv = flat
    local vy = vel.Y
    local t = 0
    local dt = 1/240
    local prevPos = pos
    
    local spin = part.AssemblyAngularVelocity
    local curveForce = 0
    if math.abs(spin.Y) > 2 then
        curveForce = spin.Y * 0.05
    end

    while t < 3 do
        prevPos = pos
        vy = vy - Workspace.Gravity * dt
        hv = hv + Vector3.new(curveForce * dt, 0, 0)
        pos = pos + Vector3.new(hv.X, vy, hv.Z) * dt
        t += dt

        local dPrev = (rootPos - prevPos):Dot(d) - 0.5
        local dNow  = (rootPos - pos):Dot(d) - 0.5
        if dPrev > 0 and dNow <= 0 then
            local frac = (dPrev - dNow) > 1e-9 and (dPrev / (dPrev - dNow)) or 0
            local pHit = prevPos:Lerp(pos, frac)
            local localHit = root.CFrame:PointToObjectSpace(pHit)
            return t - dt + dt * frac, localHit.X, (localHit.Y + root.Size.Y / 2), pHit
        end
    end
    return nil
end

getgenv().TCS_GK_Connection = RunService.Heartbeat:Connect(function()
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    
    local now = os.clock()
    
    if now - BallScanTimer > 0.5 or not CachedBall or not CachedBall.Parent then
        BallScanTimer = now
        CachedBall = nil
        for _, obj in ipairs(Workspace:GetChildren()) do
            if obj.Name == "TPS" and obj:IsA("BasePart") then CachedBall = obj; break end
        end
        if not CachedBall then
            for _, obj in ipairs(Workspace:GetDescendants()) do
                if obj.Name == "TPS" and obj:IsA("BasePart") then CachedBall = obj; break end
            end
        end
    end
    
    local ball = CachedBall
    
    if CFG.ESP and ball then
        if not ESPHighlight then
            ESPHighlight = Instance.new("Highlight")
            ESPHighlight.FillColor = Color3.fromRGB(255, 255, 255)
            ESPHighlight.OutlineColor = Color3.fromRGB(0, 0, 0)
            ESPHighlight.FillTransparency = 0.5
            ESPHighlight.Parent = PlayerGui
        end
        ESPHighlight.Adornee = ball
        ESPHighlight.Enabled = true
    elseif ESPHighlight then
        ESPHighlight.Enabled = false
    end

    if not root or not hum or (not CFG.Ativo and not CFG.AutoCatch) then return end
    if not ball then return end
    local dist = (ball.Position - root.Position).Magnitude

    if CFG.AutoCatch and (now - UltimoCatch) >= CFG.CooldownCatch then
        if dist <= CFG.DistanciaCatch then
            local ownerValue = ball:FindFirstChild("Owner")
            local podePegar = true
            
            if ownerValue and ownerValue.Value and ownerValue.Value:IsA("Player") then
                if ownerValue.Value.Team and LocalPlayer.Team and ownerValue.Value.Team == LocalPlayer.Team then 
                    podePegar = false 
                end
            end

            if podePegar then
                UltimoCatch = now
                ExecutarMegaCatch(ball, char, root, hum)
                return
            end
        end
    end

    if not CFG.Ativo or now < busyUntil then return end
    
    local isKick = (UltimaVelBola < 5 and ball.AssemblyLinearVelocity.Magnitude > 20)
    UltimaVelBola = ball.AssemblyLinearVelocity.Magnitude

    if ball.AssemblyLinearVelocity.Magnitude > 3 or isKick then
        local tHit, relX, altura, hitPos = ETS_Predict_Curve(ball, root)
        
        if tHit and hitPos then
            if lastPredictedHitPos then
                local posicaoDiferenca = (hitPos - lastPredictedHitPos).Magnitude
                if posicaoDiferenca > DESVIO_TOLERANCIA then
                    busyUntil = 0 
                    lastPredictedHitPos = hitPos
                end
            else
                lastPredictedHitPos = hitPos
            end
            
            local pingEmSegundos = CFG.CompensacaoPing / 1000
            local tempoReal = tHit - pingEmSegundos
            
            if tempoReal <= CFG.TempoAntecipacao then
                if math.abs(relX) <= 15 then
                    busyUntil = now + 0.15 
                    
                    local isAlta = altura > 2.5
                    local action = "Low Catch"

                    if relX > 2.0 then 
                        action = isAlta and "GK C2" or "GK C"
                    elseif relX < -2.0 then 
                        action = isAlta and "GK Z2" or "GK Z"
                    else 
                        action = isAlta and "High Catch" or "Low Catch"
                    end
                    
                    PressRealButton(action, action, char, hum)
                end
            end
        end
    else
        lastPredictedHitPos = nil
    end
end)

task.spawn(function()
    while task.wait(60) do
        if CFG.AntiAfk then
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum then
                pcall(function()
                    if VirtualUser then
                        VirtualUser:CaptureController()
                        VirtualUser:ClickButton2(Vector2.new())
                    end
                    hum.Jump = true
                end)
            end
        end
    end
end)

-- ================= UI =================
local oldGui = PlayerGui:FindFirstChild("TCS_Script_GK")
if oldGui then oldGui:Destroy() end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "TCS_Script_GK"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = PlayerGui

-- TELA DE CARREGAMENTO
local LoadScreen = Instance.new("Frame")
LoadScreen.Size = UDim2.new(1, 0, 1, 0)
LoadScreen.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
LoadScreen.BorderSizePixel = 0
LoadScreen.ZIndex = 999
LoadScreen.Parent = ScreenGui

local LoadTitle = Instance.new("TextLabel")
LoadTitle.Size = UDim2.new(1, 0, 0, 60)
LoadTitle.Position = UDim2.new(0, 0, 0.5, -40)
LoadTitle.BackgroundTransparency = 1
LoadTitle.Text = "🕸️🕷️ GKS"
LoadTitle.TextColor3 = Color3.fromRGB(200, 200, 200)
LoadTitle.Font = Enum.Font.GothamBold
LoadTitle.TextSize = 32
LoadTitle.ZIndex = 1000
LoadTitle.Parent = LoadScreen

local LoadSub = Instance.new("TextLabel")
LoadSub.Size = UDim2.new(1, 0, 0, 30)
LoadSub.Position = UDim2.new(0, 0, 0.5, 20)
LoadSub.BackgroundTransparency = 1
LoadSub.Text = "thz_spider"
LoadSub.TextColor3 = Color3.fromRGB(100, 100, 100)
LoadSub.Font = Enum.Font.Gotham
LoadSub.TextSize = 16
LoadSub.ZIndex = 1000
LoadSub.Parent = LoadScreen

task.spawn(function()
    task.wait(2.5)
    local tween = TweenService:Create(LoadScreen, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundTransparency = 1})
    local tween2 = TweenService:Create(LoadTitle, TweenInfo.new(0.8), {TextTransparency = 1})
    local tween3 = TweenService:Create(LoadSub, TweenInfo.new(0.8), {TextTransparency = 1})
    tween:Play()
    tween2:Play()
    tween3:Play()
    tween.Completed:Connect(function() LoadScreen:Destroy() end)
end)

-- BOTÃO FLUTUANTE
local FloatBtn = Instance.new("TextButton")
FloatBtn.Size = UDim2.new(0, 50, 0, 50)
FloatBtn.Position = UDim2.new(0, 20, 0.5, -25)
FloatBtn.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
FloatBtn.Text = "THZ"
FloatBtn.TextColor3 = Color3.fromRGB(200, 200, 200)
FloatBtn.Font = Enum.Font.GothamBold
FloatBtn.TextSize = 14
FloatBtn.Visible = false
FloatBtn.ZIndex = 5
FloatBtn.Parent = ScreenGui

local FloatCorner = Instance.new("UICorner")
FloatCorner.CornerRadius = UDim.new(0, 8)
FloatCorner.Parent = FloatBtn

local FloatStroke = Instance.new("UIStroke")
FloatStroke.Color = Color3.fromRGB(60, 60, 60)
FloatStroke.Thickness = 1.5
FloatStroke.Parent = FloatBtn

-- PAINEL PRINCIPAL
local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 340, 0, 220)
Main.Position = UDim2.new(0, 50, 0.5, -110)
Main.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
Main.BorderSizePixel = 0
Main.Active = true
Main.Draggable = true
Main.Visible = true
Main.ZIndex = 2
Main.Parent = ScreenGui

local UICorner = Instance.new("UICorner")
UICorner.CornerRadius = UDim.new(0, 8)
UICorner.Parent = Main

local UIStroke = Instance.new("UIStroke")
UIStroke.Color = Color3.fromRGB(45, 45, 45)
UIStroke.Thickness = 1.5
UIStroke.Parent = Main

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 45)
Header.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
Header.BorderSizePixel = 0
Header.ZIndex = 2
Header.Parent = Main

local HeaderCorner = Instance.new("UICorner")
HeaderCorner.CornerRadius = UDim.new(0, 8)
HeaderCorner.Parent = Header

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -80, 1, 0)
Title.Position = UDim2.new(0, 15, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "THZ SPIDER"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 16
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.ZIndex = 3
Title.Parent = Header

local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.new(0, 30, 0, 30)
MinBtn.Position = UDim2.new(1, -75, 0, 8)
MinBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
MinBtn.Text = "-"
MinBtn.TextColor3 = Color3.fromRGB(200, 200, 200)
MinBtn.Font = Enum.Font.GothamBold
MinBtn.TextSize = 16
MinBtn.ZIndex = 3
MinBtn.Parent = Header

local MinCorner = Instance.new("UICorner")
MinCorner.CornerRadius = UDim.new(0, 6)
MinCorner.Parent = MinBtn

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 30, 0, 30)
CloseBtn.Position = UDim2.new(1, -40, 0, 8)
CloseBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(200, 200, 200)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 14
CloseBtn.ZIndex = 3
CloseBtn.Parent = Header

local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 6)
CloseCorner.Parent = CloseBtn

CloseBtn.MouseButton1Click:Connect(function() 
    Main.Visible = false 
    FloatBtn.Visible = false 
    CFG.Ativo = false
    CFG.AutoCatch = false
end)

MinBtn.MouseButton1Click:Connect(function() 
    Main.Visible = false 
    FloatBtn.Visible = true 
end)

FloatBtn.MouseButton1Click:Connect(function() 
    Main.Visible = true 
    FloatBtn.Visible = false 
end)

local Sidebar = Instance.new("Frame")
Sidebar.Size = UDim2.new(0, 90, 1, -45)
Sidebar.Position = UDim2.new(0, 0, 0, 45)
Sidebar.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
Sidebar.BorderSizePixel = 0
Sidebar.ZIndex = 2
Sidebar.Parent = Main

local SideCorner = Instance.new("UICorner")
SideCorner.CornerRadius = UDim.new(0, 8)
SideCorner.Parent = Sidebar

local function createTabBtn(yPos, text)
    local Btn = Instance.new("TextButton")
    Btn.Size = UDim2.new(1, 0, 0, 40)
    Btn.Position = UDim2.new(0, 0, 0, yPos)
    Btn.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
    Btn.Text = text
    Btn.TextColor3 = Color3.fromRGB(120, 120, 120)
    Btn.Font = Enum.Font.GothamBold
    Btn.TextSize = 12
    Btn.ZIndex = 3
    Btn.Parent = Sidebar
    
    local Line = Instance.new("Frame")
    Line.Size = UDim2.new(0, 3, 1, 0)
    Line.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
    Line.BorderSizePixel = 0
    Line.Visible = false
    Line.ZIndex = 4
    Line.Name = "Indicator"
    Line.Parent = Btn
    
    return Btn
end

local GKTabBtn = createTabBtn(0, "Goleiro")
local ESPTabBtn = createTabBtn(40, "ESP Ball")
local MiscTabBtn = createTabBtn(80, "Misc")

local ContentArea = Instance.new("Frame")
ContentArea.Size = UDim2.new(1, -100, 1, -55)
ContentArea.Position = UDim2.new(0, 95, 0, 50)
ContentArea.BackgroundTransparency = 1
ContentArea.ZIndex = 2
ContentArea.Parent = Main

local GKFrame = Instance.new("Frame")
GKFrame.Size = UDim2.new(1, 0, 1, 0)
GKFrame.BackgroundTransparency = 1
GKFrame.Visible = true
GKFrame.ZIndex = 2
GKFrame.Parent = ContentArea

local ESPFrame = Instance.new("Frame")
ESPFrame.Size = UDim2.new(1, 0, 1, 0)
ESPFrame.BackgroundTransparency = 1
ESPFrame.Visible = false
ESPFrame.ZIndex = 2
ESPFrame.Parent = ContentArea

local MiscFrame = Instance.new("Frame")
MiscFrame.Size = UDim2.new(1, 0, 1, 0)
MiscFrame.BackgroundTransparency = 1
MiscFrame.Visible = false
MiscFrame.ZIndex = 2
MiscFrame.Parent = ContentArea

local function resetTabs()
    GKFrame.Visible = false
    ESPFrame.Visible = false
    MiscFrame.Visible = false
    GKTabBtn.Indicator.Visible = false
    ESPTabBtn.Indicator.Visible = false
    MiscTabBtn.Indicator.Visible = false
    GKTabBtn.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
    GKTabBtn.TextColor3 = Color3.fromRGB(120, 120, 120)
    ESPTabBtn.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
    ESPTabBtn.TextColor3 = Color3.fromRGB(120, 120, 120)
    MiscTabBtn.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
    MiscTabBtn.TextColor3 = Color3.fromRGB(120, 120, 120)
end

GKTabBtn.MouseButton1Click:Connect(function()
    resetTabs() GKFrame.Visible = true
    GKTabBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 25) GKTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255) GKTabBtn.Indicator.Visible = true
end)

ESPTabBtn.MouseButton1Click:Connect(function()
    resetTabs() ESPFrame.Visible = true
    ESPTabBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 25) ESPTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255) ESPTabBtn.Indicator.Visible = true
end)

MiscTabBtn.MouseButton1Click:Connect(function()
    resetTabs() MiscFrame.Visible = true
    MiscTabBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 25) MiscTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255) MiscTabBtn.Indicator.Visible = true
end)

-- Força o estado inicial da aba
GKTabBtn.Indicator.Visible = true
GKTabBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 25) 
GKTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

local function createToggle(parent, yPos, text)
    local Btn = Instance.new("TextButton")
    Btn.Size = UDim2.new(1, 0, 0, 45)
    Btn.Position = UDim2.new(0, 0, 0, yPos)
    Btn.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
    Btn.Text = ""
    Btn.AutoButtonColor = false
    Btn.ZIndex = 2
    Btn.Parent = parent

    local BtnCorner = Instance.new("UICorner")
    BtnCorner.CornerRadius = UDim.new(0, 6)
    BtnCorner.Parent = Btn

    local BtnStroke = Instance.new("UIStroke")
    BtnStroke.Color = Color3.fromRGB(40, 40, 40)
    BtnStroke.Thickness = 1
    BtnStroke.Parent = Btn

    local Label = Instance.new("TextLabel")
    Label.Size = UDim2.new(1, -60, 1, 0)
    Label.Position = UDim2.new(0, 10, 0, 0)
    Label.BackgroundTransparency = 1
    Label.Text = text
    Label.TextColor3 = Color3.fromRGB(255, 255, 255)
    Label.Font = Enum.Font.GothamBold
    Label.TextSize = 13
    Label.TextXAlignment = Enum.TextXAlignment.Left
    Label.ZIndex = 3
    Label.Parent = Btn

    local ToggleFrame = Instance.new("Frame")
    ToggleFrame.Size = UDim2.new(0, 44, 0, 22)
    ToggleFrame.Position = UDim2.new(1, -54, 0.5, -11)
    ToggleFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    ToggleFrame.ZIndex = 3
    ToggleFrame.Parent = Btn

    local ToggleCorner = Instance.new("UICorner")
    ToggleCorner.CornerRadius = UDim.new(0, 11)
    ToggleCorner.Parent = ToggleFrame

    local Circle = Instance.new("Frame")
    Circle.Size = UDim2.new(0, 18, 0, 18)
    Circle.Position = UDim2.new(0, 2, 0.5, -9)
    Circle.BackgroundColor3 = Color3.fromRGB(100, 100, 100)
    Circle.ZIndex = 4
    Circle.Parent = ToggleFrame

    local CircleCorner = Instance.new("UICorner")
    CircleCorner.CornerRadius = UDim.new(0, 9)
    CircleCorner.Parent = Circle

    return Btn, ToggleFrame, Circle
end

local DiveBtn, DiveToggle, DiveCircle = createToggle(GKFrame, 0, "Auto Dive")
local CatchBtn, CatchToggle, CatchCircle = createToggle(GKFrame, 50, "Auto Catch")

local ESPBtn, ESPToggle, ESPCircle = createToggle(ESPFrame, 0, "ESP Ball")
local AntiBtn, AntiToggle, AntiCircle = createToggle(MiscFrame, 0, "Anti-AFK")

local function animateToggle(isOn, frame, circle)
    local color = isOn and Color3.fromRGB(200, 200, 200) or Color3.fromRGB(30, 30, 30)
    local circleColor = isOn and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(100, 100, 100)
    local pos = isOn and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)
    
    TweenService:Create(frame, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundColor3 = color}):Play()
    TweenService:Create(circle, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Position = pos, BackgroundColor3 = circleColor}):Play()
end

local function updateUI()
    animateToggle(CFG.Ativo, DiveToggle, DiveCircle)
    animateToggle(CFG.AutoCatch, CatchToggle, CatchCircle)
    animateToggle(CFG.ESP, ESPToggle, ESPCircle)
    animateToggle(CFG.AntiAfk, AntiToggle, AntiCircle)
end

DiveBtn.MouseButton1Click:Connect(function() CFG.Ativo = not CFG.Ativo DiveBtn.MouseButton1Click:Connect(function() CFG.Ativo = not CFG.Ativo updateUI() end)
CatchBtn.MouseButton1Click:Connect(function() CFG.AutoCatch = not CFG.AutoCatch updateUI() end)
ESPBtn.MouseButton1Click:Connect(function() CFG.ESP = not CFG.ESP updateUI() end)
AntiBtn.MouseButton1Click:Connect(function() CFG.AntiAfk = not CFG.AntiAfk updateUI() end)
