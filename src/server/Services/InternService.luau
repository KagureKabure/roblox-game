-- Interns apply, get hired and earn a trickle of biscuits by copying your last job.
-- What they look like and how they follow you is all on the client.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InternConfig = require(ReplicatedStorage.Shared.Config.InternConfig)
local InternRules = require(ReplicatedStorage.Shared.Rules.InternRules)
local JobConfig = require(ReplicatedStorage.Shared.Config.JobConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local ShiftRules = require(ReplicatedStorage.Shared.Rules.ShiftRules)
local SaveService = require(script.Parent.SaveService)

local InternService = {}

local crumbs = {} -- player -> { internId -> part of a biscuit }
local offered = {} -- player -> whose résumé they're looking at

-- Show the next résumé, if somebody is ready to apply.
function InternService.offer(player)
	local data = SaveService.get(player)
	local id = data and data.hired and InternRules.nextApplicant(data)
	if id then
		offered[player] = id
		Net.ToClient:FireClient(player, "Applicant", id)
	end
end

local function hire(player)
	local data, id = SaveService.get(player), offered[player]
	if not data or not id or #data.interns >= InternConfig.DESKS then
		return
	end
	offered[player] = nil
	table.insert(data.interns, { id = id, level = "FreshGrad" })
	SaveService.changed(player)
	Net.ToClient:FireClient(player, "Hired intern", id)
end

local function payInterns(seconds)
	for _, player in Players:GetPlayers() do
		local data = SaveService.get(player)
		if data and #data.interns > 0 then
			local job = JobConfig.jobs[data.lastJob]
			local fullPay = ShiftRules.fullPay(job, data.tools[data.lastJob] == true)
			local jar = crumbs[player] or {}
			crumbs[player] = jar
			local earned = {}
			for _, intern in data.interns do
				local total = (jar[intern.id] or 0)
					+ InternRules.perMinute(intern, data.lastJob, fullPay) * seconds / 60
				local whole = math.floor(total)
				jar[intern.id] = total - whole
				if whole > 0 then
					data.biscuits += whole
					table.insert(earned, { id = intern.id, biscuits = whole })
				end
			end
			if #earned > 0 then
				SaveService.changed(player)
				Net.ToClient:FireClient(player, "Interns earned", earned)
			end
		end
	end
end

function InternService.start()
	Net.Hire.OnServerEvent:Connect(hire)
	Players.PlayerRemoving:Connect(function(player)
		crumbs[player], offered[player] = nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(2)
			payInterns(2)
		end
	end)
end

return InternService
