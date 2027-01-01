# Get a Job Simulator

Get hired, do a silly job, get fired out of a cannon, run back for more. This is version 0.1 from the
design doc, **the fun test**: Puddle Park, two jobs, the cannon and three interns.

## Play it

**Quickest:** open `GetAJobSimulator.rbxlx` in Roblox Studio and press Play. Build it with:

```bash
rojo build -o build/GetAJobSimulator.rbxlx
```

**While you're changing things:** run this, then press Connect in the Rojo plugin in Studio. Edits to
the files show up in Studio as you save.

```bash
rojo serve
```

The tools are pinned in `rokit.toml`, so `rokit install` fetches them all.

**To test saving**, publish the place, then turn on *Game Settings → Security → Enable Studio Access to
API Services*. Without it the game still plays, it just forgets you.

## Controls

| | Keyboard | Phone | Gamepad |
|---|---|---|---|
| The one big button | E | tap it | X |
| Steer out of the cannon | WASD | thumbstick | left stick |

## The five-friends test

From the design doc. Watch, and don't explain anything.

1. Do they laugh in the first minute?
2. Do they get fired on purpose?
3. Do they talk to their intern?
4. Do they ask what's behind the ribbon?

## Where things are

| To change | Look in |
|---|---|
| Pay, prices, shift length, scores for hearts | `src/shared/Config/JobConfig.luau` |
| Interns: pay, personalities, résumé lines | `src/shared/Config/InternConfig.luau` |
| When each intern applies | `src/shared/Rules/InternRules.luau` |
| Where everything in the park stands | `src/shared/Config/ParkMap.luau` |
| Colours | `src/shared/Config/Palette.luau` |
| Sounds | `src/client/Sounds.luau` |
| How characters look | `src/client/Characters.luau` |
| Cannon speed, gravity and steering | `src/shared/Rules/CannonRules.luau` |

The server runs the rules in `src/shared/Rules` and decides all pay. The client only says "I pressed the
button" and shows what happened.

The park is built by `ParkService` when the server starts. To arrange it by hand instead, press Play,
copy `Workspace.Park`, stop, and paste it in. If a `Park` is already there the game uses it.

### Adding a job

1. Add a row to `JobConfig`, and a sign and starting spot to `ParkMap`.
2. Write its rules in `src/shared/Rules` (copy `TrashRules`), and add it to `JOBS` in `ShiftService`.
3. Write its mini-game in `src/client/Controllers`, and add it to `GAMES` in `Main.client.luau`.

Pay, hearts, oopsies, the cannon, tools and saving come with the shared shift.

## Tests

Neither of these needs Studio.

```bash
lune run tests/rules
```

```bash
lune run tests/play
```

`rules` checks the rules and plays shifts with pretend players to check the pay feels right. `play` runs
the real server and client code inside a pretend Roblox: the cardboard box, both jobs, a firing, the
first intern, and leaving and coming back. To get pictures of that run, see the top of
`tests/preview/render.mjs`.

The pretend Roblox has no physics, sound or real saving, so those need a go in Studio.

## Not in 0.1

Music, the résumé mailbox, the happiness bar, jobs 3 and 4 and the other nine interns are version 0.2.
Snack Street, retiring and the family wall are 0.3.
