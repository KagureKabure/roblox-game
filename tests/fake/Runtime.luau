-- A small pretend Roblox, so the real game code can run without Studio.
-- Property names, types and class names are checked against Roblox's own API through
-- Lune, so a typo fails here. It has no physics, sound or rendering.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Runtime = {}

local STEP = 1 / 30

--------------------------------------------------------------------- time and tasks
local now = 0
local sleeping = {} -- { at, thread, args }
Runtime.errors = {}

local function resume(thread, ...)
	local result = table.pack(coroutine.resume(thread, ...))
	if not result[1] then
		local message = debug.traceback(thread, tostring(result[2]))
		table.insert(Runtime.errors, message)
		print("SCRIPT ERROR: " .. message)
	end
end
local function asThread(f)
	return if type(f) == "thread" then f else coroutine.create(f)
end
local task = {}
function task.spawn(f, ...)
	local thread = asThread(f)
	resume(thread, ...)
	return thread
end
function task.delay(seconds, f, ...)
	local thread = asThread(f)
	table.insert(sleeping, { at = now + (seconds or 0), thread = thread, args = table.pack(...) })
	return thread
end
function task.defer(f, ...)
	return task.delay(0, f, ...)
end
function task.wait(seconds)
	local started = now
	table.insert(
		sleeping,
		{ at = now + math.max(seconds or 0, STEP), thread = coroutine.running(), args = { n = 0 } }
	)
	coroutine.yield()
	return now - started
end
function task.cancel(thread)
	for i = #sleeping, 1, -1 do
		if sleeping[i].thread == thread then
			table.remove(sleeping, i)
		end
	end
end
local function wake()
	local due = {}
	for i = #sleeping, 1, -1 do
		if sleeping[i].at <= now then
			table.insert(due, 1, table.remove(sleeping, i))
		end
	end
	table.sort(due, function(a, b)
		return a.at < b.at
	end)
	for _, item in due do
		resume(item.thread, table.unpack(item.args, 1, item.args.n))
	end
end

--------------------------------------------------------------------- signals
local Signal = {}
Signal.__index = Signal
local function newSignal()
	return setmetatable({ handlers = {} }, Signal)
end
function Signal:Connect(f)
	assert(type(f) == "function", "Connect needs a function")
	local connection = { Connected = true }
	self.handlers[connection] = f
	function connection.Disconnect()
		connection.Connected = false
		self.handlers[connection] = nil
	end
	return connection
end
function Signal:Once(f)
	local connection
	connection = self:Connect(function(...)
		connection.Disconnect()
		f(...)
	end)
	return connection
end
function Signal:Wait()
	local thread = coroutine.running()
	self:Once(function(...)
		resume(thread, ...)
	end)
	return coroutine.yield()
end
function Signal:Fire(...)
	for _, f in table.clone(self.handlers) do
		task.spawn(f, ...)
	end
end

--------------------------------------------------------------------- instances
local Fake = {} -- metatable
local methods = {} -- class -> name -> function
local SIGNALS = {
	BasePart = { "Touched" },
	Humanoid = { "Died", "StateChanged" },
	Players = { "PlayerAdded", "PlayerRemoving" },
	Player = { "CharacterAdded" },
	RunService = { "Heartbeat", "RenderStepped", "PreSimulation" },
	ProximityPrompt = { "Triggered" },
	GuiButton = { "Activated", "MouseButton1Down" },
	UserInputService = { "LastInputTypeChanged", "InputBegan" },
	RemoteEvent = { "OnServerEvent", "OnClientEvent" },
	Seat = {},
}
local checked = {} -- "class.property.type" that has already passed

local function isFake(value)
	return type(value) == "table" and getmetatable(value) == Fake
end
Runtime.isFake = isFake

local function wrap(class, real)
	return setmetatable({
		_class = class,
		_real = real,
		_children = {},
		_set = {},
		_attributes = {},
		_signals = {},
		_parent = nil,
		_extra = {},
	}, Fake)
end
local function new(class)
	local object = wrap(class, roblox.Instance.new(class))
	rawset(object, "_name", class)
	return object
end

local function isA(object, class)
	return object._class == class or class == "Instance" or object._real:IsA(class)
end
local function setParent(object, parent)
	local old = object._parent
	if old == parent then
		return
	end
	if object._destroyed and parent then
		error("The Parent property of " .. object._name .. " is locked", 3)
	end
	if old then
		table.remove(old._children, table.find(old._children, object))
	end
	rawset(object, "_parent", parent)
	if parent then
		table.insert(parent._children, object)
	end
end

local common = {}
methods.Instance = common
function common.IsA(self, class)
	return isA(self, class)
end
function common.GetChildren(self)
	return table.clone(self._children)
end
function common.GetDescendants(self)
	local out = {}
	local function walk(object)
		for _, child in object._children do
			table.insert(out, child)
			walk(child)
		end
	end
	walk(self)
	return out
end
function common.FindFirstChild(self, name, deep)
	for _, child in if deep then self:GetDescendants() else self._children do
		if child._name == name then
			return child
		end
	end
	return nil
end
function common.FindFirstChildOfClass(self, class)
	for _, child in self._children do
		if child._class == class then
			return child
		end
	end
	return nil
end
function common.WaitForChild(self, name, timeout)
	local waited = 0
	while true do
		local child = self:FindFirstChild(name)
		if child then
			return child
		end
		waited += task.wait()
		if timeout and waited > timeout then
			return nil
		elseif waited > 10 then
			error(`Infinite yield possible on {self._name}:WaitForChild("{name}")`, 2)
		end
	end
end
function common.Destroy(self)
	for _, child in table.clone(self._children) do
		child:Destroy()
	end
	setParent(self, nil)
	rawset(self, "_destroyed", true)
end
function common.ClearAllChildren(self)
	for _, child in table.clone(self._children) do
		child:Destroy()
	end
end
function common.IsDescendantOf(self, other)
	local object = self._parent
	while object do
		if object == other then
			return true
		end
		object = object._parent
	end
	return false
end
function common.SetAttribute(self, name, value)
	assert(type(name) == "string", "attribute name")
	self._attributes[name] = value
end
function common.GetAttribute(self, name)
	return self._attributes[name]
end
function common.GetPropertyChangedSignal(self, name)
	local key = name .. "Changed"
	self._signals[key] = self._signals[key] or newSignal()
	return self._signals[key]
end
function common.GetFullName(self)
	return (if self._parent and self._parent._parent then self._parent:GetFullName() .. "." else "")
		.. self._name
end

-- Look for a method on the class, then on anything the class is.
local function findMethod(object, name)
	for class, list in methods do
		if list[name] and isA(object, class) then
			return list[name]
		end
	end
	return nil
end

function Fake.__index(self, key)
	if key == "Name" then
		return self._name
	elseif key == "ClassName" then
		return self._class
	elseif key == "Parent" then
		return self._parent
	elseif string.sub(key, 1, 1) == "_" then
		return nil -- one of ours that isn't set
	end
	if self._set[key] ~= nil then
		return self._set[key]
	end
	if self._extra[key] ~= nil then
		return self._extra[key]
	end
	local method = findMethod(self, key)
	if method then
		return method
	end
	if self._signals[key] then
		return self._signals[key]
	end
	for class, names in SIGNALS do
		if table.find(names, key) and isA(self, class) then
			self._signals[key] = newSignal()
			return self._signals[key]
		end
	end
	local ok, value = pcall(function()
		return self._real[key]
	end)
	if ok then
		return value
	end
	local child = self:FindFirstChild(key)
	if child then
		return child
	end
	if string.find(tostring(value), "missing default value") or string.find(tostring(value), "malformed") then
		return nil -- real property, but Lune has no default for it
	end
	error(`{key} is not a valid member of {self._class} "{self:GetFullName()}"`, 2)
end

function Fake.__newindex(self, key, value)
	if key == "Parent" then
		assert(value == nil or isFake(value), "Parent must be an Instance")
		return setParent(self, value)
	elseif key == "Name" then
		assert(type(value) == "string", "Name must be a string")
		rawset(self, "_name", value)
		return
	end
	local id = `{self._class}.{key}.{typeof(value)}`
	if not checked[id] then
		local plain = if isFake(value) then value._real else value
		local ok, err = pcall(function()
			self._real[key] = plain
		end)
		if not ok and not string.find(tostring(err), "malformed") then
			error(`{self._class}.{key} = {value}: {string.match(tostring(err), "%(\n?(.-)\n")}`, 2)
		end
		checked[id] = true
	end
	local old = self._set[key]
	self._set[key] = value
	if key == "CFrame" and self._moved then
		self._moved(value)
	elseif key == "Size" and old ~= nil and typeof(value) == "Vector3" then
		assert(value.X == value.X and value.Y == value.Y and value.Z == value.Z, "Size is not a number")
	end
end
function Fake.__tostring(self)
	return self._name
end

--------------------------------------------------------------------- parts, models, players
methods.PVInstance = {
	PivotTo = function(self, cf)
		if self._class == "Model" then
			self.HumanoidRootPart.CFrame = cf
		else
			self.CFrame = cf
		end
	end,
	GetPivot = function(self)
		return if self._class == "Model" then self.HumanoidRootPart.CFrame else self.CFrame
	end,
}
methods.Sound = { Play = function() end, Stop = function() end }
methods.ParticleEmitter = { Emit = function() end }
methods.Humanoid = { ChangeState = function() end }
methods.Player = {
	GetMouse = function() end,
}
methods.Players = {
	GetPlayers = function(self)
		local out = {}
		for _, child in self._children do
			if child._class == "Player" then
				table.insert(out, child)
			end
		end
		return out
	end,
}
methods.Workspace = {
	GetServerTimeNow = function()
		return 1000 + now
	end,
	BulkMoveTo = function(_, parts, cframes, mode)
		assert(#parts == #cframes and mode, "BulkMoveTo")
		for i, part in parts do
			part._set.CFrame = cframes[i]
		end
	end,
}
-- Remotes copy what they send, as real ones do, and refuse what real ones can't carry.
local function copy(value)
	if type(value) == "table" and not isFake(value) then
		local out, hasNumber, hasString = {}, false, false
		for k, v in value do
			hasNumber = hasNumber or type(k) == "number"
			hasString = hasString or type(k) == "string"
			assert(type(v) ~= "function", "can't send a function through a remote")
			out[k] = copy(v)
		end
		assert(not (hasNumber and hasString), "mixed table sent through a remote")
		if hasNumber then
			for k in value do
				assert(k <= #value, "array with holes sent through a remote")
			end
		end
		return out
	end
	return value
end
local LATENCY = 0.06
methods.RemoteEvent = {
	FireServer = function(self, ...)
		local args = table.pack(...)
		for i = 1, args.n do
			args[i] = copy(args[i])
		end
		task.delay(LATENCY, function()
			self.OnServerEvent:Fire(Runtime.player, table.unpack(args, 1, args.n))
		end)
	end,
	FireClient = function(self, player, ...)
		assert(isFake(player) and player._class == "Player", "FireClient needs a player")
		local args = table.pack(...)
		for i = 1, args.n do
			args[i] = copy(args[i])
		end
		if Runtime.onToClient then
			Runtime.onToClient(...)
		end
		task.delay(LATENCY, function()
			self.OnClientEvent:Fire(table.unpack(args, 1, args.n))
		end)
	end,
}

--------------------------------------------------------------------- services
local side = "server"
local game = new("DataModel")
rawset(game, "_name", "Game")
Runtime.saved = {} -- what the fake data store holds
Runtime.storeWorks = true
local services = {}
local SERVICE_METHODS = {
	RunService = {
		IsServer = function()
			return side == "server"
		end,
		IsClient = function()
			return side == "client"
		end,
		IsStudio = function()
			return true
		end,
		BindToRenderStep = function() end,
	},
	DataStoreService = {
		GetDataStore = function(_, name)
			assert(type(name) == "string")
			if not Runtime.storeWorks then
				error("You must publish this place to the web to access DataStore.")
			end
			return {
				GetAsync = function(_, key)
					task.wait(0.1)
					return copy(Runtime.saved[key])
				end,
				UpdateAsync = function(_, key, f)
					task.wait(0.1)
					Runtime.saved[key] = copy((f(copy(Runtime.saved[key]))))
				end,
			}
		end,
	},
	TweenService = {
		Create = function(_, object, info, goals)
			for property in goals do
				local _ = object[property] -- must exist
			end
			local tween = { Completed = newSignal() }
			function tween.Play()
				task.delay(info.Time + (info.DelayTime or 0), function()
					if not object._destroyed then
						for property, value in goals do
							object[property] = value
						end
					end
					tween.Completed:Fire()
				end)
			end
			function tween.Cancel() end
			return tween
		end,
	},
	ContextActionService = {
		BindAction = function(_, name, f, _, ...)
			assert(type(name) == "string" and type(f) == "function" and select("#", ...) > 0)
			Runtime.actions[name] = f
		end,
		UnbindAction = function(_, name)
			Runtime.actions[name] = nil
		end,
	},
	Debris = {
		AddItem = function(_, item, seconds)
			task.delay(seconds, function()
				item:Destroy()
			end)
		end,
	},
	StarterGui = { SetCore = function() end, SetCoreGuiEnabled = function() end },
	GuiService = {},
	UserInputService = {
		GetLastInputType = function()
			return roblox.Enum.UserInputType.Keyboard
		end,
	},
}
Runtime.actions = {}
methods.DataModel = {
	GetService = function(_, name)
		if not services[name] then
			services[name] = new(name)
			services[name].Parent = game
			for key, f in SERVICE_METHODS[name] or {} do
				services[name]._extra[key] = f
			end
		end
		return services[name]
	end,
	BindToClose = function(_, f)
		Runtime.onClose = f
	end,
	IsLoaded = function()
		return true
	end,
}
local function service(name)
	return game:GetService(name)
end
Runtime.game = game
Runtime.service = service
local workspace = service("Workspace")
local camera = new("Camera")
camera.Parent = workspace
camera.CFrame = roblox.CFrame.new()
camera.ViewportSize = roblox.Vector2.new(1280, 720)
workspace.CurrentCamera = camera
service("UserInputService").TouchEnabled = false

--------------------------------------------------------------------- running scripts
local fakeRandom = {
	new = function(seed)
		local state = (seed or math.random(1, 2 ^ 30)) % 2147483647
		local r = {}
		local function roll()
			state = (state * 48271) % 2147483647
			return state / 2147483647
		end
		for _ = 1, 3 do
			roll()
		end
		function r.NextNumber(_, a, b)
			return (a or 0) + roll() * ((b or 1) - (a or 0))
		end
		function r.NextInteger(_, a, b)
			return a + math.floor(roll() * (b - a + 1))
		end
		return r
	end,
}
local loaded = { server = {}, client = {} } -- side -> module -> result

local function makeEnvironment(scriptObject)
	local env = {
		game = game,
		workspace = workspace,
		script = scriptObject,
		task = task,
		Random = fakeRandom,
		Instance = {
			new = function(class, parent)
				local object = new(class)
				object.Parent = parent
				return object
			end,
		},
		TweenInfo = {
			new = function(time, style, direction, repeats, reverses, delayTime)
				return {
					Time = time or 1,
					EasingStyle = style,
					EasingDirection = direction,
					RepeatCount = repeats,
					Reverses = reverses,
					DelayTime = delayTime,
				}
			end,
		},
		typeof = function(value)
			return if isFake(value) then "Instance" else typeof(value)
		end,
		os = {
			clock = function()
				return now
			end,
			time = function()
				return math.floor(1e9 + now)
			end,
		},
		warn = function(...)
			print("warn:", ...)
		end,
	}
	for _, name in
		{
			"Vector2",
			"Vector3",
			"CFrame",
			"Color3",
			"UDim",
			"UDim2",
			"Enum",
			"NumberRange",
			"NumberSequence",
			"NumberSequenceKeypoint",
			"ColorSequence",
			"ColorSequenceKeypoint",
			"Font",
			"BrickColor",
			"Ray",
			"Rect",
		}
	do
		env[name] = roblox[name]
	end
	function env.require(target)
		if type(target) == "string" then
			-- "./Sibling" and "../Uncle/Cousin"
			local at = scriptObject._parent
			for piece in string.gmatch(target, "[^/]+") do
				if piece == ".." then
					at = at._parent
				elseif piece ~= "." then
					at = at:FindFirstChild(piece)
						or error(`require: can't find {target} from {scriptObject:GetFullName()}`, 2)
				end
			end
			target = at
		end
		assert(
			isFake(target) and target._class == "ModuleScript",
			"require needs a ModuleScript, got " .. tostring(target)
		)
		local mine = loaded[side]
		if mine[target] == nil then
			mine[target] = "loading"
			mine[target] = Runtime.run(target)
		end
		assert(mine[target] ~= "loading", "circular require of " .. target:GetFullName())
		return mine[target]
	end
	return env
end

function Runtime.run(scriptObject)
	local chunk = luau.load(
		scriptObject._extra.source,
		{ debugName = scriptObject._extra.path, environment = makeEnvironment(scriptObject) }
	)
	return chunk()
end

-- Build the tree Rojo would build.
function Runtime.loadProject()
	local result = process.exec("rojo", { "sourcemap", "--include-non-scripts", "default.project.json" })
	assert(result.ok, result.stderr)
	local function build(node, parent)
		local object
		if parent == game then
			object = service(node.className)
		elseif node.className == "StarterPlayerScripts" then
			object = new("Folder") -- a service in real life; only its children matter here
		else
			object = new(node.className)
		end
		object.Name = node.name
		for _, file in node.filePaths or {} do
			if string.match(file, "%.luau$") then
				object._extra.path = file
				object._extra.source = fs.readFile(file)
			end
		end
		if parent ~= game then
			object.Parent = parent
		end
		for _, child in node.children or {} do
			build(child, object)
		end
		return object
	end
	for _, child in serde.decode("json", result.stdout).children do
		build(child, game)
	end
end

-- Put what's standing in a real place file's Workspace into the pretend one.
function Runtime.loadPlace(path)
	local database = roblox.getReflectionDatabase()
	local properties = {} -- class -> the names worth reading
	local function propertiesOf(class)
		if not properties[class] then
			properties[class] = {}
			local at = class
			while at do
				local info = database:GetClass(at)
				for name in info.Properties do
					if name ~= "Parent" and name ~= "Name" and name ~= "Font" then
						table.insert(properties[class], name)
					end
				end
				at = info.Superclass
			end
		end
		return properties[class]
	end
	local function build(real, parent)
		local object = new(real.ClassName)
		object.Name = real.Name
		for _, key in propertiesOf(real.ClassName) do
			local ok, value = pcall(function()
				return real[key]
			end)
			if ok and value ~= nil and typeof(value) ~= "Instance" then
				object._set[key] = value
			end
		end
		for key, value in real:GetAttributes() do
			object._attributes[key] = value
		end
		for _, child in real:GetChildren() do
			build(child, object)
		end
		object.Parent = parent
	end
	for _, child in roblox.deserializePlace(fs.readFile(path)):GetService("Workspace"):GetChildren() do
		if child.ClassName ~= "Camera" and child.ClassName ~= "Terrain" then
			build(child, workspace)
		end
	end
end

--------------------------------------------------------------------- a player
Runtime.goal = nil -- where the pretend player is walking: { x, z }
function Runtime.addPlayer(name, userId)
	local Players = service("Players")
	local player = new("Player")
	player.Name = name
	player._extra.UserId = userId
	player._extra.DisplayName = name
	local gui = new("PlayerGui")
	gui.Parent = player
	local character = new("Model")
	character.Name = name
	local humanoid = new("Humanoid")
	humanoid.Parent = character
	humanoid._extra.MoveDirection = roblox.Vector3.zero
	humanoid._extra.Health = 100
	for _, part in
		{
			{ "HumanoidRootPart", 2, 2, 1, 3 },
			{ "Head", 1.2, 1.2, 1.2, 4.6 },
			{ "UpperTorso", 2, 1.6, 1, 3.2 },
			{ "RightHand", 0.4, 0.4, 0.4, 2.4 },
		}
	do
		local object = new("Part")
		object.Name = part[1]
		object.Size = roblox.Vector3.new(part[2], part[3], part[4])
		object.CFrame = roblox.CFrame.new(0, part[5], 30)
		object.Parent = character
	end
	local root = character.HumanoidRootPart
	root.AssemblyLinearVelocity = roblox.Vector3.zero
	-- The rest of the body follows the root.
	rawset(root, "_moved", function(cf)
		character.Head._set.CFrame = cf * roblox.CFrame.new(0, 1.6, 0)
		character.UpperTorso._set.CFrame = cf * roblox.CFrame.new(0, 0.2, 0)
		character.RightHand._set.CFrame = cf * roblox.CFrame.new(1.4, -0.6, 0)
	end)
	character.Parent = workspace
	player._set.Character = character
	player.Parent = Players
	Players._extra.LocalPlayer = Players._extra.LocalPlayer or player
	Runtime.player = Runtime.player or player
	Players.PlayerAdded:Fire(player)
	return player
end

-- Walk, or fall, or sail through the air if a script is holding the character.
local function moveCharacter(player, dt)
	local character = player.Character
	local root, humanoid = character.HumanoidRootPart, character.Humanoid
	if humanoid.PlatformStand or root.Anchored then
		return
	end
	local p = root.Position
	if player == Runtime.player and Runtime.goal then
		local to = roblox.Vector3.new(Runtime.goal.x - p.X, 0, Runtime.goal.z - p.Z)
		local speed = humanoid.WalkSpeed
		if to.Magnitude > 0.5 and speed > 0 then
			p += to.Unit * math.min(speed * dt, to.Magnitude)
			root.CFrame = roblox.CFrame.lookAt(p, p + to)
		end
	end
	if p.Y > 3.02 then
		root.CFrame = root.CFrame.Rotation + roblox.Vector3.new(p.X, math.max(3, p.Y - 40 * dt), p.Z)
	end
end

Fake.Position = nil
local oldIndex = Fake.__index
function Fake.__index(self, key)
	if key == "Position" and isA(self, "BasePart") then
		return self.CFrame.Position
	end
	return oldIndex(self, key)
end

--------------------------------------------------------------------- running time
function Runtime.startServer()
	side = "server"
	task.spawn(Runtime.run, service("ServerScriptService").Server.Main)
end
function Runtime.startClient()
	side = "client"
	task.spawn(Runtime.run, service("StarterPlayer").StarterPlayerScripts.Client.Main)
end

-- Get a module the way a script on that side would.
function Runtime.module(which, object)
	side = which
	return makeEnvironment(object).require(object)
end

-- Like Roblox's own camera: behind you and a little above, unless a script has taken it.
local function followWithCamera(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or camera.CameraType ~= roblox.Enum.CameraType.Custom then
		return
	end
	local look = root.CFrame.LookVector
	local flat = roblox.Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 0.2 then
		local eye = root.Position - flat.Unit * 15 + roblox.Vector3.new(0, 8, 0)
		camera.CFrame = roblox.CFrame.lookAt(eye, root.Position + roblox.Vector3.new(0, 1.5, 0))
	end
end

-- Run for some seconds, or until `check` says stop. Returns whether `check` passed.
function Runtime.play(seconds, check, each)
	local stop = now + seconds
	while now < stop do
		now += STEP
		wake()
		if each then
			each()
		end
		local run = service("RunService")
		run.PreSimulation:Fire(STEP)
		for _, player in service("Players"):GetPlayers() do
			moveCharacter(player, STEP)
		end
		if Runtime.player then
			followWithCamera(Runtime.player)
		end
		run.Heartbeat:Fire(STEP)
		run.RenderStepped:Fire(STEP)
		if check and check() then
			return true
		end
	end
	return check == nil
end
function Runtime.now()
	return now
end
Runtime.task = task
Runtime.roblox = roblox

return Runtime
