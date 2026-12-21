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
		if ok and type(body) == "string" and #body > 500 then src = body break end
		last = body
	end
	if not src then error("library download failed: " .. tostring(last)) end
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
	if not S.antiVoid then stopLoop("antivoid") return end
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
		Light.FogEnd, Light.ExposureCompensation = brightSaved.FogEnd, brightSaved.Exposure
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
	stateSec:NewToggle("Fullbright", "", safe(function(v) S.fullbright = v setFullbright(v) end))
	stateSec:NewToggle("Anti-void", "Tp back if you fall", safe(function(v) S.antiVoid = v if v then loop("antivoid", function() end) end end))
	local utilSec = selfTab:NewSection("Utility")
	utilSec:NewButton("Reset character", "", safe(function()
		local h = me()
		if h then h.Health = 0 end
	end))
	utilSec:NewButton("Rejoin", "Same server", safe(function() TpSvc:Teleport(game.PlaceId) end))
	utilSec:NewButton("Server hop", "Random other server", safe(hop))

	-- MOVEMENT
	local flyTab = Window:NewTab("Movement")
	local flySec = flyTab:NewSection("Fly")
	flySec:NewToggle("Fly", "Joystick + ascend/descend", safe(function(v) S.fly = v if v then loop("fly", function() end) end end))
	flySec:NewSlider("Fly speed", "10 – 400", 10, 400, safe(function(v) S.flySpeed = v end))
	flySec:NewToggle("Ascend", "Hold concept: toggle", safe(function(v) S.up = v end))
	flySec:NewToggle("Descend", "", safe(function(v) S.down = v end))
	local tpSec = flyTab:NewSection("Teleport")
	tpSec:NewToggle("Click teleport", "Tap ground to move", safe(function(v) S.clickTp = v end))

	-- PLAYERS
	local pTab = Window:NewTab("Players")
	local pSec = pTab:NewSection("Online")
	local count = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP then
			count = count + 1
			pSec:NewButton(p.DisplayName, p.Name, safe(function()
				say(tpToPlayer(p) and ("-> " .. p.Name) or "no character")
			end))
		end
	end
	if count == 0 then pSec:NewLabel("nobody else here") end

	-- WAYPOINTS
	local wTab = Window:NewTab("Waypoints")
	local wSec = wTab:NewSection("Save")
	wSec:NewTextBox("Name", "Saves current position", safe(function(name)
		if (name or "") == "" then say("need a name") return end
		local _, r = me()
		if not r then say("no character") return end
		say(saveWp(name, r.Position) and ("saved " .. name) or "no writefile")
	end))
	local goSec = wTab:NewSection("Go to")
	local wps = loadWps()
	local wpCount = 0
	for name, v in pairs(wps) do
		wpCount = wpCount + 1
		goSec:NewButton(name, "Teleport", safe(function()
			say(tpTo(Vector3.new(v.x, v.y, v.z)) and ("to " .. name) or "no character")
		end))
		goSec:NewButton("delete " .. name, "", safe(function() delWp(name) say("deleted " .. name) end))
	end
	if wpCount == 0 then
		goSec:NewLabel(wpPath() and "none saved yet" or "no writefile on this executor")
	end
	wSec:NewButton("Spawn point", "Vanilla spawn", safe(function()
		local sp = workspace:FindFirstChildOfClass("SpawnLocation")
		say(sp and tpTo(sp.Position + Vector3.new(0, 5, 0)) and "to spawn" or "no spawn")
	end))

	-- TOOLS / STATS
	local tTab = Window:NewTab("Tools")
	local tSec = tTab:NewSection("Give")
	tSec:NewTextBox("Tool name", "Partial match, any container", safe(function(name)
		local n, err = giveToolByName(name)
		say(n > 0 and ("gave " .. n) or ("give: " .. tostring(err)))
	end))
	tSec:NewTextBox("Asset id", "InsertService", safe(function(id)
		local n = tonumber(id)
		if not n then say("need a number") return end
		local ok, asset = pcall(function() return Ins:LoadAsset(n) end)
		if not ok or not asset then say("load failed") return end
		local gave = 0
		for _, d in ipairs(asset:GetChildren()) do
			if d:IsA("Tool") or d:IsA("HopperBin") then
				if pcall(function() d.Parent = LP.Backpack end) then gave = gave + 1 end
			end
		end
		asset:Destroy()
		say("gave " .. gave)
	end))

	local sTab = Window:NewTab("Stats")
	local sSec = sTab:NewSection("Leaderboard (local)")
	local ls = LP:FindFirstChild("leaderstats")
	local statCount = 0
	if ls then
		for _, st in ipairs(ls:GetChildren()) do
			statCount = statCount + 1
			sSec:NewTextBox(st.Name, "set value", safe(function(v)
				if not st.Parent then say("stat gone") return end
				local n = tonumber(v)
				if n then st.Value = n else st.Value = v end
				say(st.Name .. " = " .. tostring(v))
			end))
		end
	end
	if statCount == 0 then sSec:NewLabel("no leaderstats here") end

	-- WORLD
	local xTab = Window:NewTab("World")
	local xSec = xTab:NewSection("Destroy")
	xSec:NewTextBox("Instance name", "Deletes workspace matches", safe(function(name)
		if (name or "") == "" then say("need a name") return end
		local n = 0
		for _, d in ipairs(workspace:GetDescendants()) do
			if d.Name:lower() == name:lower() then
				if pcall(function() d:Destroy() end) then n = n + 1 end
			end
		end
		say("deleted " .. n)
	end))
	xSec:NewButton("Doors / gates / fences", "Name heuristic", safe(function()
		local n = 0
		for _, d in ipairs(workspace:GetDescendants()) do
			local ln = d.Name:lower()
			if (ln:find("door") or ln:find("gate") or ln:find("fence"))
				and (d:IsA("BasePart") or d:IsA("Model")) then
				if pcall(function() d:Destroy() end) then n = n + 1 end
			end
		end
		say("removed " .. n)
	end))
	local lookSec = xTab:NewSection("Visual")
	lookSec:NewButton("Colour map", "Randomise workspace parts", safe(function()
		local n = 0
		for _, d in ipairs(workspace:GetDescendants()) do
			if n > 5000 then break end
			if d:IsA("BasePart") then
				d.BrickColor = BrickColor.Random()
				d.Reflectivity = math.random()
				n = n + 1
			end
		end
		say("mapped " .. n)
	end))

	-- GUN MODS (auto-detect)
	local gTab = Window:NewTab("Gun Mods")
	local gSec = gTab:NewSection("Auto-detect")
	local mods = { AutoFire = false, FireRate = false, Spread = false, Damage = false, StoredAmmo = false, CurrentAmmo = false, ReloadTime = nil }
	local VALUES = {
		AutoFire = true, FireRate = 0.00001, Spread = 0,
		Damage = 99999999999, StoredAmmo = 999999999999, CurrentAmmo = 999999999999,
	}
	local function applyMods()
		eachGun(function(mod)
			for k, v in pairs(VALUES) do if mods[k] then mod[k] = v end end
			if mods.ReloadTime then mod.ReloadTime = mods.ReloadTime end
		end)
	end
	loop("mods", applyMods)

	for _, key in ipairs({ "AutoFire", "FireRate", "Spread", "Damage", "StoredAmmo", "CurrentAmmo" }) do
		gSec:NewToggle(key, "", safe(function(v)
			mods[key] = v
			if v then
				local n = eachGun(function(mod) mod[key] = VALUES[key] end)
				say(n > 0 and (key .. " on " .. n) or "no GunStates tool")
			end
		end))
	end
	gSec:NewTextBox("ReloadTime", "e.g. 0.1", safe(function(v)
		local n = tonumber(v)
		if not n then say("not a number") return end
		mods.ReloadTime = n
		applyMods()
		say("reload " .. n)
	end))
	if #gunStates() == 0 then gSec:NewLabel("no GunStates tool held right now") end

	-- INFO
	local iTab = Window:NewTab("Info")
	local iSec = iTab:NewSection("Build")
	iSec:NewLabel("place: " .. game.PlaceId)
	iSec:NewLabel("exec: " .. tostring(identifyexecutor and identifyexecutor() or "unknown"))
	iSec:NewLabel("writefile: " .. tostring(writefile ~= nil))
	iSec:NewLabel("loadstring: " .. tostring(loadstring ~= nil))
	iSec:NewLabel("gethui: " .. tostring(gethui ~= nil))

	adoptNew(before)
end

-- ─── picker ───
local Picker = Instance.new("ScreenGui")
Picker.Name, Picker.ResetOnSpawn, Picker.DisplayOrder = "U_Picker", false, 200
Picker.Parent = hostGui()
genv.__U = Picker

local function mk(c, p, par)
	local o = Instance.new(c)
	for k, v in pairs(p or {}) do o[k] = v end
	if par then o.Parent = par end
	return o
end

local Frame = mk("Frame", {
	Position = UDim2.new(0, 8, 0, 80), Size = UDim2.fromOffset(150, 262),
	BackgroundColor3 = Color3.fromRGB(20, 20, 20), BorderSizePixel = 0, ClipsDescendants = true,
}, Picker)
mk("UICorner", { CornerRadius = UDim.new(0, 4) }, Frame)
local Bar = mk("Frame", { Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = Color3.fromRGB(12, 12, 12), BorderSizePixel = 0 }, Frame)
mk("TextLabel", { Text = "  Universal", Size = UDim2.new(1, -26, 1, 0), Position = UDim2.fromOffset(6, 0), BackgroundTransparency = 1, TextColor3 = Color3.fromRGB(240, 240, 240), Font = Enum.Font.SourceSansBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, Bar)
local BtnX = mk("TextButton", { Text = "x", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 2), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Color3.fromRGB(40, 40, 40), TextColor3 = Color3.fromRGB(235, 235, 235), Font = Enum.Font.SourceSansBold, TextSize = 12, BorderSizePixel = 0 }, Bar)
mk("UICorner", { CornerRadius = UDim.new(0, 3) }, BtnX)
local List = mk("ScrollingFrame", { Size = UDim2.new(1, -10, 1, -74), Position = UDim2.fromOffset(5, 26), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, Frame)
mk("UIListLayout", { Padding = UDim.new(0, 2) }, List)
local StatusLbl = mk("TextLabel", { Text = "pick a theme", Size = UDim2.new(1, -10, 0, 26), Position = UDim2.new(0, 5, 1, -48), BackgroundColor3 = Color3.fromRGB(12, 12, 12), TextColor3 = Color3.fromRGB(150, 150, 150), Font = Enum.Font.Code, TextSize = 9, TextWrapped = true, BorderSizePixel = 0 }, Frame)
say = function(s) StatusLbl.Text = tostring(s) end
local Reopen = mk("TextButton", { Text = "MENU", Size = UDim2.fromOffset(44, 22), Position = UDim2.new(0, 8, 0, 52), BackgroundColor3 = Color3.fromRGB(20, 20, 20), TextColor3 = Color3.fromRGB(230, 230, 230), Font = Enum.Font.SourceSansBold, TextSize = 10, BorderSizePixel = 0, Visible = false }, Picker)
local Rebuild = mk("TextButton", { Text = "Rebuild", Size = UDim2.new(1, -10, 0, 20), Position = UDim2.new(0, 5, 1, -20), BackgroundColor3 = Color3.fromRGB(34, 34, 34), TextColor3 = Color3.fromRGB(200, 200, 200), Font = Enum.Font.SourceSans, TextSize = 11, BorderSizePixel = 0 }, Frame)

local THEMES = { "LightTheme", "DarkTheme", "GrapeTheme", "BloodTheme", "Midnight", "Synapse", "Sentinel", "Serpent", "Ocean" }
local lastTheme

local function slide(hidden)
	Frame:TweenPosition(hidden and UDim2.new(0, -162, 0, 80) or UDim2.new(0, 8, 0, 80), "Quad", 0.32, true)
	Reopen.Visible = hidden
end

local busy = false
local function pick(theme)
	if busy then return end
	busy, lastTheme = true, theme
	say("loading " .. theme)
	slide(true)
	task.wait(0.34)
	local ok, err = pcall(buildMenu, theme)
	busy = false
	if ok then say(theme .. " ready") else say("FAIL: " .. tostring(err)) slide(false) end
end

for _, theme in ipairs(THEMES) do
	local b = mk("TextButton", { Text = theme:gsub("Theme", ""), Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = Color3.fromRGB(30, 30, 30), TextColor3 = Color3.fromRGB(235, 235, 235), Font = Enum.Font.SourceSansBold, TextSize = 12, BorderSizePixel = 0 }, List)
	mk("UICorner", { CornerRadius = UDim.new(0, 3) }, b)
	b.MouseButton1Click:Connect(function() pick(theme) end)
end

Rebuild.MouseButton1Click:Connect(function() if lastTheme then pick(lastTheme) end end)
Reopen.MouseButton1Click:Connect(function() slide(false) end)
BtnX.MouseButton1Click:Connect(function()
	for k in pairs(running) do running[k] = nil end
	setFullbright(false)
	if bv then bv:Destroy() end
	if clickConn then clickConn:Disconnect() end
	killMenus()
	Picker:Destroy()
	genv.__U = nil
end)

do
	local on, sp, sf = false, nil, nil
	Bar.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			on, sp, sf = true, i.Position, Frame.Position
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if not on then return end
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseMovement then
			local d = i.Position - sp
			Frame.Position = UDim2.new(sf.X.Scale, sf.X.Offset + d.X, sf.Y.Scale, sf.Y.Offset + d.Y)
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if on and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1) then on = false end
	end)
end

say("v1 loaded")
