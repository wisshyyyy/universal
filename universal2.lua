-- Flight + ESP + Auto-Lock Script for Acirus X
-- Toggle System: ` (Backtick)
-- Flight Toggle: [ (Bracket)
-- Movement: W/A/S/D (Forward/Left/Back/Right), E (Up), Q (Down)

local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local StarterGui = game:GetService("StarterGui")

-- Configuration
local HighlightColor = Color3.fromRGB(255, 0, 255) -- Bright Pink
local MaxDistance = 1000 
local BaseMoveSpeed = 50 -- Speed for WASD movement
local VerticalSpeed = 50 -- Speed for E/Q

-- State
local IsEnabled = false
local IsFlying = false
local TargetPart = nil
local MousePos = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)

-- Helper: Create Visual Highlight
local function CreateHighlight(part)
	local highlight = Instance.new("Highlight")
	highlight.Name = "ESP_Highlight"
	highlight.Adornee = part
	highlight.FillColor = HighlightColor
	highlight.LineColor = HighlightColor
	highlight.OutlineColor = HighlightColor
	highlight.Parent = part
	return highlight
end

-- Initialize ESP for existing parts
local function SetupESP()
	for _, descendant in ipairs(workspace:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant:FindFirstChildOfClass("HumanoidRootPart") then
			CreateHighlight(descendant)
		end
	end
end

-- Handle new parts added dynamically
workspace.DescendantAdded:Connect(function(descendant)
	if descendant:IsA("BasePart") and descendant:FindFirstChildOfClass("HumanoidRootPart") then
		CreateHighlight(descendant)
	end
end)

-- Initial setup
SetupESP()

-- Find Nearest HumanoidRootPart
local function GetNearestPart()
	local closestPart = nil
	local minDist = math.huge
	local myPos = LocalPlayer.Character and LocalPlayer.Character.PrimaryPart and LocalPlayer.Character.PrimaryPart.Position or Camera.CFrame.p

	for _, descendant in ipairs(workspace:GetDescendants()) do
		if descendant:IsA("Model") and descendant:FindFirstChild("HumanoidRootPart") then
			local rootPart = descendant.HumanoidRootPart
			local dist = (myPos - rootPart.Position).Magnitude

			if dist < minDist and dist < MaxDistance then
				minDist = dist
				closestPart = rootPart
			end
		end
	end
	return closestPart
end

-- Main Loop
RunService.RenderStepped:Connect(function()
	if not IsEnabled then return end

	-- Update target
	if TargetPart and not TargetPart:IsA("BasePart") then
		TargetPart = nil
	end

	if not TargetPart then
		TargetPart = GetNearestPart()
	end

	if TargetPart then
		-- Calculate direction vector from camera to target
		local targetCFrame = CFrame.lookAt(Camera.CFrame.p, TargetPart.Position)
		
		-- Smoothly rotate camera towards target
		Camera.CFrame = Camera.CFrame:Lerp(targetCFrame, 0.1) 
		
		-- Lock mouse position to center of screen
		UserInputService.MouseLocation = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
	else
		-- If no target, reset camera smoothly to look forward
		local forwardVector = Camera.CFrame.LookVector
		local targetCFrame = CFrame.new(Camera.CFrame.p) * CFrame.Angles(0, 0, 0)
		Camera.CFrame = Camera.CFrame:Lerp(targetCFrame, 0.05)
	end
end)

-- Movement Logic
local keysPressed = {}

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	
	if input.KeyCode == Enum.KeyCode.BackQuote then
		IsEnabled = not IsEnabled
		print("[System] Script " .. (IsEnabled and "Enabled" or "Disabled"))
		
		if not IsEnabled then
			TargetPart = nil
			Camera.CameraType = Enum.CameraType.Custom
			-- Disable all highlighting if you want to clean up completely
			for _, descendant in ipairs(workspace:GetDescendants()) do
				if descendant.Name == "ESP_Highlight" then
					descendant:Destroy()
				end
			end
		else
			Camera.CameraType = Enum.CameraType.Scriptable
		end
		return
	end

	if input.KeyCode == Enum.KeyCode.LeftBracket then
		IsFlying = not IsFlying
		print("[Flight] Mode " .. (IsFlying and "ON" or "OFF"))
		return
	end

	keysPressed[input.KeyCode] = true
end)

UserInputService.InputEnded:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	keysPressed[input.KeyCode] = false
end)

RunService.Heartbeat:Connect(function(dt)
	if not IsEnabled then return end

	if IsFlying and LocalPlayer.Character and LocalPlayer.Character.PrimaryPart then
		local rootPart = LocalPlayer.Character.PrimaryPart
		local moveDirection = Vector3.new(0, 0, 0)

		if keysPressed[Enum.KeyCode.W] then moveDirection = moveDirection + Camera.CFrame.RightVector -- Actually W should be LookVector usually, let's fix standard FPS controls
			-- Standard FPS: W=LookVector, S=-LookVector, A=-RightVector, D=RightVector
		end
		
		-- Corrected Direction based on Camera Orientation
		local camCFrame = Camera.CFrame
		local right = camCFrame.RightVector
		local look = camCFrame.LookVector
		local up = camCFrame.UpVector

		if keysPressed[Enum.KeyCode.W] then moveDirection = moveDirection + look end
		if keysPressed[Enum.KeyCode.S] then moveDirection = moveDirection - look end
		if keysPressed[Enum.KeyCode.A] then moveDirection = moveDirection - right end
		if keysPressed[Enum.KeyCode.D] then moveDirection = moveDirection + right end
		if keysPressed[Enum.KeyCode.E] then moveDirection = moveDirection + up end
		if keysPressed[Enum.KeyCode.Q] then moveDirection = moveDirection - up end

		-- Normalize to prevent super speed diagonally
		if moveDirection.Magnitude > 0 then
			moveDirection = moveDirection.Unit * BaseMoveSpeed * dt
		end

		rootPart.CFrame = rootPart.CFrame + moveDirection
	end
end)

-- === UI Creation ===
local function CreateUI()
	local ScreenGui = Instance.new("ScreenGui")
	ScreenGui.Name = "ESP_Flight_UI"
	ScreenGui.ResetOnSpawn = false
	ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	ScreenGui.Parent = StarterGui

	local Frame = Instance.new("Frame")
	Frame.Name = "MainFrame"
	Frame.Size = UDim2.new(0, 250, 0, 200)
	Frame.Position = UDim2.new(0.5, -125, 0.1, 0)
	Frame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	Frame.BorderSizePixel = 0
	Frame.Parent = ScreenGui

	-- Title Bar
	local TitleBar = Instance.new("Frame")
	TitleBar.Name = "TitleBar"
	TitleBar.Size = UDim2.new(1, 0, 0, 30)
	TitleBar.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
	TitleBar.BorderSizePixel = 0
	TitleBar.Parent = Frame

	local Label = Instance.new("TextLabel")
	Label.Name = "TitleLabel"
	Label.Size = UDim2.new(1, -30, 1, 0)
	Label.Position = UDim2.new(0, 10, 0, 0)
	Label.BackgroundTransparency = 1
	Label.Text = "ESP & Flight Control"
	Label.TextColor3 = Color3.fromRGB(255, 255, 255)
	Label.Font = Enum.Font.SourceSansBold
	Label.TextSize = 14
	Label.Parent = TitleBar

	-- Close Button
	local CloseBtn = Instance.new("TextButton")
	CloseBtn.Name = "CloseBtn"
	CloseBtn.Size = UDim2.new(0, 30, 1, 0)
	CloseBtn.Position = UDim2.new(1, -30, 0, 0)
	CloseBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
	CloseBtn.Text = "X"
	CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	CloseBtn.Font = Enum.Font.SourceSansBold
	CloseBtn.TextSize = 14
	CloseBtn.Parent = TitleBar

	CloseBtn.MouseButton1Click:Connect(function()
		ScreenGui:Destroy()
		IsEnabled = false
		IsFlying = false
		Camera.CameraType = Enum.CameraType.Custom
		print("[UI] Program Closed.")
	end)

	-- Draggable Logic
	local dragging = false
	local dragStart = Vector2.new(0, 0)
	local startPos = Vector2.new(0, 0)

	TitleBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			dragStart = input.Position
			startPos = Frame.Position
		end
	end)

	TitleBar.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			dragStart = input.Position
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement and dragging then
			local delta = input.Position - dragStart
			Frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end)

	-- Controls Info Label
	local InfoLabel = Instance.new("TextLabel")
	InfoLabel.Name = "InfoLabel"
	InfoLabel.Size = UDim2.new(1, -20, 0, 80)
	InfoLabel.Position = UDim2.new(0, 10, 0, 40)
	InfoLabel.BackgroundTransparency = 1
	InfoLabel.Text = "[`]: Toggle\n[\\]: Flight\nWASD: Move\nE/Q: Up/Down"
	InfoLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
	InfoLabel.Font = Enum.Font.SourceSans
	InfoLabel.TextSize = 12
	InfoLabel.TextWrapped = true
	InfoLabel.Parent = Frame

	-- Speed Slider Label
	local SpeedLabel = Instance.new("TextLabel")
	SpeedLabel.Name = "SpeedLabel"
	SpeedLabel.Size = UDim2.new(1, -20, 0, 20)
	SpeedLabel.Position = UDim2.new(0, 10, 0, 130)
	SpeedLabel.BackgroundTransparency = 1
	SpeedLabel.Text = "Speed: 50"
	SpeedLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	SpeedLabel.Font = Enum.Font.SourceSansBold
	SpeedLabel.TextSize = 14
	SpeedLabel.Parent = Frame

	-- Slider Bar Background
	local SliderBg = Instance.new("Frame")
	SliderBg.Name = "SliderBg"
	SliderBg.Size = UDim2.new(1, -20, 0, 10)
	SliderBg.Position = UDim2.new(0, 10, 0, 155)
	SliderBg.BackgroundColor3 = Color3.fromRGB(100, 100, 100)
	SliderBg.BorderSizePixel = 0
	SliderBg.Parent = Frame

	-- Slider Knob
	local SliderKnob = Instance.new("Frame")
	SliderKnob.Name = "SliderKnob"
	SliderKnob.Size = UDim2.new(0, 10, 1, 0)
	SliderKnob.BackgroundColor3 = Color3.fromRGB(255, 0, 255)
	SliderKnob.BorderSizePixel = 0
	SliderKnob.Parent = SliderBg

	-- Slider Logic
	local sliderDragging = false
	local sliderMin = 10
	local sliderMax = 200

	SliderKnob.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			sliderDragging = true
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if sliderDragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			local rect = SliderBg.AbsoluteSize
			local x = input.Position.X - SliderBg.AbsolutePosition.X
			local percent = math.clamp(x / rect.X, 0, 1)
			
			-- Update Knob Position
			SliderKnob.Position = UDim2.new(percent, -5, 0, 0)
			
			-- Update Speed Variable
			local newSpeed = math.floor(sliderMin + (sliderMax - sliderMin) * percent)
			BaseMoveSpeed = newSpeed
			VerticalSpeed = newSpeed
			SpeedLabel.Text = "Speed: " .. tostring(newSpeed)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			sliderDragging = false
		end
	end)
end

CreateUI()
