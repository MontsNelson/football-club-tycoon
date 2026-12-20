# Football Powers

Roblox football club tycoon: build your club, collect footballers, unlock football powers, play matches.

- `docs/research.md` — market & Roblox rules research
- `docs/design.md` — approved game design plan
- `src/` — Luau code (Rojo layout)
  - `src/shared` → `ReplicatedStorage.Shared` (Config, Net, Format)
  - `src/server` → `ServerScriptService.Server` (Data/ProfileStore, World, Plots, Match)
  - `src/client` → `StarterPlayerScripts.Client` (UI, Controls, Effects)

## Build & check

```
lune run scripts/check.luau          # syntax-check every .luau file
rojo build -o build/FootballPowers.rbxlx
rojo serve                           # live sync into Studio with the Rojo plugin
```

Third-party: ProfileStore (Apache-2.0) in `src/server/Vendor`, license in `third_party/`.

## MVP status (Milestone 1)
- 8 plot slots around a central arena; 12 buy pads (first buy in seconds), passive income into the Club Safe, offline earnings (25%, max 8 h)
- Saving with ProfileStore (session locking, autosave)
- 1v1 vs CPU rival club: charged kick with auto-aim, tackle, dribble burst, sprint with stamina, Fire Shot power, beatable keepers
- PC / controller / mobile buttons
- Creator title + chat tag
