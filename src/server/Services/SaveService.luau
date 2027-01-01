-- Loads and saves each player. Everyone else reads and edits the table `get` returns,
-- then calls `changed` so the player sees it.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)

local AUTOSAVE_SECONDS = 120
local TRIES = 3

local SaveService = {}

local function newPlayer()
	return {
		version = 1,
		biscuits = 0,
		hired = false, -- has finished the intro
		jobs = { TrashPicker = true },
		tools = {},
		interns = {}, -- { id, level }, in the order hired
		lastJob = "TrashPicker", -- the job your interns copy
		stamps = {}, -- Fired Stamps, one per job
		stats = { shifts = 0, fired = 0, golden = 0, fed = 0, pond = 0, sniffs = 0, best = {} },
	}
end

local profiles = {} -- player -> { data, canSave }

-- In a place that isn't published, or with Studio access to saving turned off, this
-- fails. The game still plays; it just doesn't remember anything.
local store
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("Players_v1")
	end)
	if ok then
		store = result
	else
		warn("[Save] Progress won't be saved here: " .. tostring(result))
	end
end

local function attempt(fn)
	local ok, result
	for try = 1, TRIES do
		ok, result = pcall(fn)
		if ok then
			return true, result
		end
		if RunService:IsStudio() then
			break
		end
		task.wait(try)
	end
	return false, result
end

-- Fill in anything a newer version of the game added.
local function fill(data, defaults)
	for key, value in defaults do
		if data[key] == nil then
			data[key] = value
		elseif type(value) == "table" and type(data[key]) == "table" then
			fill(data[key], value)
		end
	end
	return data
end

local function key(player)
	return "player_" .. player.UserId
end

function SaveService.load(player)
	local data, canSave = nil, false
	if store then
		local ok, result = attempt(function()
			return store:GetAsync(key(player))
		end)
		if ok then
			data, canSave = result, true
		else
			-- Never save over a file we couldn't read.
			warn(`[Save] Couldn't load {player.Name}, so this visit won't be saved: {result}`)
		end
	end
	if not player:IsDescendantOf(Players) then
		return nil
	end
	profiles[player] = { data = fill(data or {}, newPlayer()), canSave = canSave }

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local biscuits = Instance.new("IntValue")
	biscuits.Name = "Biscuits"
	biscuits.Parent = leaderstats
	leaderstats.Parent = player

	SaveService.changed(player)
	return profiles[player].data
end

function SaveService.get(player)
	local profile = profiles[player]
	return profile and profile.data
end

-- Tell the player's screen, the leaderboard and everyone who can see their interns.
function SaveService.changed(player)
	local data = SaveService.get(player)
	if not data then
		return
	end
	local ids = {}
	for _, intern in data.interns do
		table.insert(ids, intern.id)
	end
	player:SetAttribute("Interns", table.concat(ids, ","))
	player:SetAttribute("Shifts", data.stats.shifts)
	player.leaderstats.Biscuits.Value = data.biscuits
	Net.ToClient:FireClient(player, "Data", data)
end

function SaveService.save(player)
	local profile = profiles[player]
	if not profile or not profile.canSave then
		return
	end
	local ok, err = attempt(function()
		store:UpdateAsync(key(player), function()
			return profile.data, { player.UserId }
		end)
	end)
	if not ok then
		warn(`[Save] Couldn't save {player.Name}: {err}`)
	end
end

function SaveService.start()
	Players.PlayerRemoving:Connect(function(player)
		SaveService.save(player)
		profiles[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player in table.clone(profiles) do
				task.spawn(SaveService.save, player)
			end
		end
	end)

	game:BindToClose(function()
		local waiting = 0
		for player in table.clone(profiles) do
			waiting += 1
			task.spawn(function()
				SaveService.save(player)
				waiting -= 1
			end)
		end
		while waiting > 0 do
			task.wait()
		end
	end)
end

return SaveService
