--[[ Universal client hack — theme-picker UI, no place gate
     Loops are registered once and survive rebuilds. Every feature degrades
     with a status message instead of erroring. ]]
local Players = game:GetService("Players")
local Run     = game:GetService("RunService")
local UIS     = game:GetService("UserInputService")
local Tween   = game:GetService("TweenService")
local Light   = game:GetService("Lighting")
local Http    = game:GetService("HttpService")
local TpSvc   = game:GetService("TeleportService")
local Ins     = game:GetService("InsertService")
local LP      = Players.LocalPlayer
local PG      = LP:WaitForChild("PlayerGui")
local genv    = if getgenv then getgenv() else _G

if genv.__U_GUIS then
	for _, g in ipairs(genv.__U_GUIS) do pcall(function() g:Destroy() end) end
end
if genv.__U then pcall(function() genv.__U:Destroy() end) end
genv.__U_GUIS, genv.__U = {}, nil

local function hostGui() return (gethui and gethui()) or PG end
genv.__U_HOST = hostGui
_G.__U_HOST   = hostGui

local function containers()
	local t = { PG }
	pcall(function() t[#t + 1] = game:GetService("CoreGui") end)
	return t
end
local function snapshot()
	local s = {}
	for _, c in ipairs(containers()) do
		for _, g in ipairs(c:GetChildren()) do s[g] = true end
	end
	return s
end
local function adoptNew(before)
	for _, c in ipairs(containers()) do
		for _, g in ipairs(c:GetChildren()) do
			if not before[g] and g:IsA("ScreenGui") then genv.__U_GUIS[#genv.__U_GUIS + 1] = g end
		end
	end
end
local function killMenus()
	for _, g in ipairs(genv.__U_GUIS) do pcall(function() g:Destroy() end) end
	genv.__U_GUIS = {}
end

local say = function() end

-- ─── library ───
local LibURLs = {
	"https://raw.githubusercontent.com/xHeptc/Kavo-UI-Library/main/source.lua",
	"https://raw.githubusercontent.com/xHeptc/Kavo-UI-Library/master/source.lua",
}
local Kavo
local function getLib()
	if Kavo then return Kavo end
	if type(loadstring) ~= "function" then error("no loadstring") end
	local src, last
	for _, url in ipairs(LibURLs) do
		local ok, body = pcall(function() return game:HttpGet(url) end)
		if ok and type(body) == "string" and #body > 500 then 
			src = body 
			break 
		end
		last = body
	end
	if not src then 
		error("library download failed: " .. tostring(last)) 
	end
	
	-- Fix CoreGui reference for executor compatibility
	src = src:gsub("game%s*:%s*GetService%s*%(%s*['\"]CoreGui['\"]%s*%)", "(__U_HOST())")
	src = src:gsub("game%.CoreGui", "(__U_HOST())")
	
	local fn, err = loadstring(src)
	if not fn then error("library compile: " .. tostring(err)) end
	Kavo = fn()
	return Kavo
end

-- ─── loop registry ───
local running = {}
local function loop(name, body)
	if running[name] then return end
	running[name] = true
	task.spawn(function()
		while running[name] do
			local ok, e = pcall(body)
			if not ok then
				running[name] = nil
				say(name .. ": " .. tostring(e))
				break
			end
			task.wait()
		end
	end)
end
local function stopLoop(name) running[name] = nil end

-- ─── rigs ───
local function rig(p)
	local c = p and p.Character
	if not c or not c.Parent then return nil end
	local h = c:FindFirstChildOfClass("Humanoid")
	local r = c:FindFirstChild("HumanoidRootPart") or c:FindFirstChild("Torso")
	if not h or not r then return nil end
	return h, r
end
local function me() return rig(LP) end

-- ─── state ───
local S = {
	ws = 16, jp = 50, flySpeed = 55,
	god = false, noclip = false, invis = false,
	infJump = false, fullbright = false, antiVoid = false,
	fly = false, up = false, down = false, clickTp = false,
}
local safePos = Vector3.zero
local bv

-- persistent loops
loop("speed", function()
	local h = me()
	if h and h.WalkSpeed ~= S.ws then h.WalkSpeed = S.ws end
end)

loop("jump", function()
	local h = me()
	if h and h.UseJumpPower ~= true then h.UseJumpPower = true end
	if h and h.JumpPower ~= S.jp then h.JumpPower = S.jp end
end)

loop("god", function()
	if not S.god then stopLoop("god") return end
	local h, r = me()
	if not h or not r then return end
	if h.MaxHealth < 9e9 then h.MaxHealth, h.Health = 9e9, 9e9 end
	if h.Health < h.MaxHealth then h.Health = h.MaxHealth end
	local ff = r:FindFirstChild("__U_FF")
	if not ff then
		ff = Instance.new("ForceField")
		ff.Name, ff.Visible = "__U_FF", false
		ff.Parent = r
	end
end)

loop("noclip", function()
	if not S.noclip then
		local c = LP.Character
		if c then
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("BasePart") then d.CanCollide = true end
			end
		end
		stopLoop("noclip")
		return
	end
	local c = LP.Character
	if not c then return end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("BasePart") and d.CanCollide then d.CanCollide = false end
	end
end)

loop("invis", function()
	if not S.invis then stopLoop("invis") return end
	local c = LP.Character
	if not c then return end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			d.Transparency = 1
			d.CanCollide = false
		end
	end
end)

loop("antivoid", function()
	if not S.antiVoid then stopLoop("antiVoid") return end
	local _, r = me()
	if not r then return end
	if r.Position.Y > -20 then
		safePos = r.Position
	elseif r.Position.Y < -45 then
		r.CFrame = CFrame.new(safePos + Vector3.new(0, 5, 0))
	end
end)

loop("fly", function()
	if not S.fly then
		if bv then bv:Destroy() bv = nil end
		local h, r = me()
		if h then h.PlatformStand = false end
		if r then r.AssemblyLinearVelocity = Vector3.zero end
		stopLoop("fly")
		return
	end
	local h, r = me()
	if not h or not r then return end
	h.PlatformStand = true
	if not bv or bv.Parent ~= r then
		if bv then bv:Destroy() end
		bv = Instance.new("BodyVelocity")
		bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
		bv.Parent = r
	end
	local dir = h.MoveDirection * S.flySpeed
	local vert = (S.up and S.flySpeed) or (S.down and -S.flySpeed) or 0
	bv.Velocity = dir + Vector3.new(0, vert, 0)
end)

-- infinite jump
UIS.JumpRequest:Connect(function()
	if S.infJump then
		local h = me()
		if h then h.Jump = true end
	end
end)

-- click teleport
local clickConn = UIS.InputBegan:Connect(function(input, processed)
	if processed or not S.clickTp then return end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1
		and input.UserInputType ~= Enum.UserInputType.Touch then return end
	local cam = workspace.CurrentCamera
	local _, r = me()
	if not cam or not r then return end
	local ray = cam:ViewportPointToRay(input.Position.X, input.Position.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { LP.Character }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 3000, params)
	if hit then
		r.CFrame = CFrame.new(hit.Position + Vector3.new(0, 3, 0))
	end
end)

-- fullbright
local brightSaved
local function setFullbright(on)
	if on then
		if not brightSaved then
			brightSaved = {
				Brightness = Light.Brightness, ClockTime = Light.ClockTime,
				Ambient = Light.Ambient, OutdoorAmbient = Light.OutdoorAmbient,
				FogEnd = Light.FogEnd, Exposure = Light.ExposureCompensation,
			}
		end
		Light.Brightness, Light.ClockTime = 3, 14
		Light.Ambient = Color3.fromRGB(160, 160, 160)
		Light.OutdoorAmbient = Color3.fromRGB(160, 160, 160)
		Light.FogEnd, Light.ExposureCompensation = 1e5, 0.4
	elseif brightSaved then
		Light.Brightness, Light.ClockTime = brightSaved.Brightness, brightSaved.ClockTime
		Light.Ambient, Light.OutdoorAmbient = brightSaved.Ambient, brightSaved.OutdoorAmbient
		Light.FogEnd, Light.ExposureCompensation = brightSaved.FogEnd, brightSaved.ExposureCompensation
		brightSaved = nil
	end
end

-- ─── waypoints ───
local function wpPath()
	if not (writefile and readfile and isfile) then return nil end
	pcall(makefolder, "UniversalHack")
	return "UniversalHack/wp_" .. game.PlaceId .. ".json"
end
local function loadWps()
	local p = wpPath()
	if not p then return {} end
	local ok, data = pcall(readfile, p)
	if not ok or not data then return {} end
	local ok2, t = pcall(function() return Http:JSONDecode(data) end)
	return (ok2 and type(t) == "table") and t or {}
end
local function saveWp(name, pos)
	local p = wpPath()
	if not p then return false end
	local list = loadWps()
	list[name] = { x = pos.X, y = pos.Y, z = pos.Z }
	local ok = pcall(writefile, p, Http:JSONEncode(list))
	return ok
end
local function delWp(name)
	local p = wpPath()
	if not p then return false end
	local list = loadWps()
	list[name] = nil
	return pcall(writefile, p, Http:JSONEncode(list))
end

-- ─── tools / misc ───
local function giveToolByName(name)
	if (name or "") == "" then return 0, "need a name" end
	local bp = LP:FindFirstChild("Backpack")
	if not bp then return 0, "no backpack" end
	local n = 0
	for _, root in ipairs({ ReplicatedStorage, workspace, PG.Parent and LP, game:GetService("StarterPack") }) do
		if root then
			for _, d in ipairs(root:GetDescendants()) do
				if (d:IsA("Tool") or d:IsA("HopperBin")) and d.Name:lower():find(name:lower(), 1, true) then
					if pcall(function() local c = d:Clone() c.Parent = bp end) then n = n + 1 end
				end
			end
		end
	end
	return n, n == 0 and "not found" or nil
end

local function gunStates()
	local found = {}
	local bp, c = LP:FindFirstChild("Backpack"), LP.Character
	for _, root in ipairs({ bp, c }) do
		if root then
			for _, t in ipairs(root:GetChildren()) do
				if t:IsA("Tool") then
					local gs = t:FindFirstChild("GunStates")
					if gs then
						local ok, mod = pcall(require, gs)
						if ok and type(mod) == "table" then found[#found + 1] = mod end
					end
				end
			end
		end
	end
	return found
end

local function eachGun(fn)
	local list = gunStates()
	for _, mod in ipairs(list) do pcall(fn, mod) end
	return #list
end

local function tpTo(pos)
	local _, r = me()
	if not r then return false end
	r.CFrame = CFrame.new(pos)
	return true
end

local function tpToPlayer(p)
	local _, mine = me()
	local _, theirs = rig(p)
	if not mine or not theirs then return false end
	mine.CFrame = theirs.CFrame + Vector3.new(0, 3, 0)
	return true
end

local function hop()
	local ok, body = pcall(function()
		return game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?limit=100")
	end)
	if not ok or not body then say("hop: request failed") return end
	local ok2, data = pcall(function() return Http:JSONDecode(body) end)
	if not ok2 or type(data) ~= "table" or not data.data then say("hop: bad response") return end
	local pool = {}
	for _, s in ipairs(data.data) do
		if s.id ~= game.JobId and s.playing < s.maxPlayers then pool[#pool + 1] = s.id end
	end
	if #pool == 0 then say("hop: none open") return end
	local target = pool[math.random(#pool)]
	say(pcall(TpSvc.TeleportToPlaceInstance, TpSvc, game.PlaceId, target, LP) and "hopping" or "hop: failed")
end

-- ─── menu ───
local function buildMenu(theme)
	killMenus()
	local before = snapshot()
	
	-- Ensure library is loaded before creating UI
	local Library = getLib()
	local Window = Library.CreateLib("Universal", theme)

	local function safe(fn) return function(...) local ok, e = pcall(fn, ...) if not ok then say(tostring(e)) end end end

	-- LOCAL
	local selfTab = Window:NewTab("LocalPlayer")
	local stats = selfTab:NewSection("Stats")
	stats:NewSlider("WalkSpeed", "1 – 500", 1, 500, safe(function(v) S.ws = v end))
	stats:NewSlider("JumpPower", "1 – 500", 1, 500, safe(function(v) S.jp = v end))
	local stateSec = selfTab:NewSection("States")
	stateSec:NewToggle("Godmode", "Health + forcefield", safe(function(v) S.god = v if v then loop("god", running.god and function() end or nil) end end))
	stateSec:NewKeybind("Noclip", "Toggle", Enum.KeyCode.Q, safe(function()
		S.noclip = not S.noclip
		say("noclip " .. (S.noclip and "on" or "off"))
		if S.noclip then loop("noclip", function() end) end
	end))
	stateSec:NewToggle("Invisible", "Local only", safe(function(v) S.invis = v if v then loop("invis", function() end) end end))
	stateSec:NewToggle("Infinite jump", "", safe(function(v) S.infJump = v end))
	
	-- Add more features as needed
	-- Example: Fly Toggle
	stateSec:NewToggle("Fly", "Press W/A/S/D to move", safe(function(v) S.fly = v end))
	stateSec:NewKeybind("Fly Up", "Hold", Enum.KeyCode.E, safe(function() S.up = true end, function() S.up = false end))
	stateSec:NewKeybind("Fly Down", "Hold", Enum.KeyCode.R, safe(function() S.down = true end, function() S.down = false end))
	
	-- Visuals
	local visualTab = Window:NewTab("Visuals")
	local visSec = visualTab:NewSection("Display")
	visSec:NewToggle("Fullbright", "Always day", safe(function(v) setFullbright(v) end))
	visSec:NewToggle("Anti-Void", "Prevent falling", safe(function(v) S.antiVoid = v end))
	visSec:NewToggle("Click Teleport", "Click to TP", safe(function(v) S.clickTp = v end))
	
	-- Misc
	local miscTab = Window:NewTab("Misc")
	local miscSec = miscTab:NewSection("Actions")
	miscSec:NewButton("Hop Server", safe(function() hop() end))
	miscSec:NewButton("Give Tool (Example)", safe(function() giveToolByName("Sword") end))
	
	-- Update GUI tracking
	adoptNew(before)
end

-- Initial load with default theme
buildMenu("Fluxus")
