-- Every sound in the game, in one table. These are Roblox's own built-in files, used as
-- stand-ins: swap an id here for your own recording and it changes everywhere.
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")

local BUILT_IN = "rbxasset://sounds/"

local SOUNDS = {
	pop = { id = BUILT_IN .. "snap.mp3", pitch = 1.3, volume = 0.5 },
	press = { id = BUILT_IN .. "button.mp3", pitch = 1.2, volume = 0.35 },
	note = { id = BUILT_IN .. "electronicpingshort.mp3", pitch = 1, volume = 0.45 },
	crunch = { id = BUILT_IN .. "snap.mp3", pitch = 0.8, volume = 0.6 },
	squeak = { id = BUILT_IN .. "Rubber band.mp3", pitch = 2.2, volume = 0.3 },
	burp = { id = BUILT_IN .. "bass.mp3", pitch = 0.8, volume = 0.8 },
	boing = { id = BUILT_IN .. "bass.mp3", pitch = 1.6, volume = 0.7 },
	splosh = { id = BUILT_IN .. "splat.mp3", pitch = 0.9, volume = 0.6 },
	oops = { id = BUILT_IN .. "Kerplunk.mp3", pitch = 1, volume = 0.5 },
	boom = { id = BUILT_IN .. "collide.mp3", pitch = 0.8, volume = 0.8 },
	golden = { id = BUILT_IN .. "victory.mp3", pitch = 1, volume = 0.6 },
	stamp = { id = BUILT_IN .. "hit.mp3", pitch = 0.7, volume = 0.6 },
}

-- A major scale with no sad notes in it, so any combo sounds like a tune.
local SCALE = { 0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24 }

local Sounds = {}

function Sounds.play(name: string, pitch: number?, at: Instance?)
	local info = SOUNDS[name]
	local sound = Instance.new("Sound")
	sound.SoundId = info.id
	sound.Volume = info.volume
	sound.PlaybackSpeed = info.pitch * (pitch or 1)
	sound.RollOffMaxDistance = 90
	sound.Parent = at or SoundService
	sound:Play()
	Debris:AddItem(sound, 4)
end

-- The next note of the tune your combo is playing.
function Sounds.combo(count: number)
	local step = SCALE[math.clamp(count, 1, #SCALE)]
	Sounds.play("note", 2 ^ (step / 12))
end

return Sounds
