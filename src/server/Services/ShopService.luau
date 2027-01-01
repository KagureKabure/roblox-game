-- The signs in the park: buy a job, start a shift, buy a tool, sniff the waffles.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JobConfig = require(ReplicatedStorage.Shared.Config.JobConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local SaveService = require(script.Parent.SaveService)
local ShiftService = require(script.Parent.ShiftService)

local ShopService = {}

local function say(player, text, sound)
	Net.ToClient:FireClient(player, "Say", { text = text, sound = sound })
end

-- Takes the biscuits if there are enough. Otherwise says how close they are.
local function spend(player, data, price): boolean
	if data.biscuits >= price then
		data.biscuits -= price
		return true
	end
	local short = price - data.biscuits
	say(player, `You need {short} more biscuit{if short == 1 then "" else "s"}. So close!`, "oops")
	return false
end

local function useSign(player, jobId)
	local data = SaveService.get(player)
	if not data or not data.hired or ShiftService.isBusy(player) then
		return
	end
	local job = JobConfig.jobs[jobId]
	if data.jobs[jobId] then
		ShiftService.startShift(player, jobId)
	elseif spend(player, data, job.price) then
		data.jobs[jobId] = true
		SaveService.changed(player)
		Net.ToClient:FireClient(player, "Job bought", jobId)
	end
end

local function useTool(player, jobId)
	local data = SaveService.get(player)
	if not data or not data.hired or ShiftService.isBusy(player) then
		return
	end
	local job = JobConfig.jobs[jobId]
	if data.tools[jobId] then
		say(player, `You already have the {job.tool.name}. They like you.`)
	elseif not data.jobs[jobId] then
		say(player, `That's for {job.name}s. Maybe one day!`)
	elseif spend(player, data, JobConfig.toolPrice(jobId)) then
		data.tools[jobId] = true
		SaveService.changed(player)
		say(player, `{job.tool.name}! {job.tool.blurb} +50% pay.`, "golden")
	end
end

local function sniff(player)
	local data = SaveService.get(player)
	if data then
		-- "Do they ask what's behind the ribbon?" This counts.
		data.stats.sniffs += 1
		say(player, "Mmm. Waffles. Boss Bun says: “Not yet.”")
	end
end

local ACTIONS = { Sign = useSign, Tool = useTool, Ribbon = sniff }

function ShopService.start(park)
	for _, prompt in park:GetDescendants() do
		if prompt:IsA("ProximityPrompt") and ACTIONS[prompt.Name] then
			prompt.Triggered:Connect(function(player)
				ACTIONS[prompt.Name](player, prompt:GetAttribute("Job"))
			end)
		end
	end
end

return ShopService
