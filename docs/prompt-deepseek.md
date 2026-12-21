# Prompt to continue "Football Powers" in DeepSeek

Copy everything below the line into DeepSeek.

---

You are helping me finish a Roblox game called **"Football Powers"**. It is a cartoon, low-poly football club tycoon. I am not a programmer, so reply in short, clear Spanish and give me complete files I can paste. Do not give me partial snippets.

## The project
- **Repo:** private GitHub repo `MontsNelson/football-club-tycoon`, branch `main`.
- **Language and tools:** Luau with Rojo 7.8. `default.project.json` maps:
  - `src/server` → ServerScriptService
  - `src/client` → StarterPlayerScripts
  - `src/shared` → ReplicatedStorage.Shared
  - `assets/toolbox` → ServerStorage.Toolbox (free Toolbox models with their scripts removed)
- **Design:** the server is the authority. Saving uses ProfileStore. Remotes are in `src/shared/Net.luau` and rate-limited with `RateLimit.allow`.
- **Important files:**
  | File | What it does |
  |---|---|
  | `src/shared/Config.luau` | Pads, prices, shops, powers, boots and debug flags |
  | `src/server/Plots.luau` | Plots, build pads (`PAD_SPOTS` = where each pad appears), safe and money |
  | `src/server/Builders.luau` | Builds each facility out of parts; `room()` makes walk-in rooms |
  | `src/server/Props.luau` | Places Toolbox models (entry list at the top); `Props.make(path, cf, size, collide?, child?)` |
  | `src/server/Shops.luau` | Shop NPCs and their clothes (`dressNpc`), snacks held in the hand |
  | `src/server/Squad.luau` | Footballers that train on the pitch in the club kit, passing a ball |
  | `src/server/Match.luau` | Matches; `Match.applyKit(char, Match.clubInfo(player), name, number)` |
  | `src/shared/Kit.luau`, `src/server/Kits.luau`, `src/client/KitsUI.luau` | Kit designer |

## Rules (must follow)
- **No real names:** no real club names, crests, kits, stadiums, brands or people's names. The funny invented footballer names stay.
- **Filtering:** club names and shirt names go through TextService filtering.
- **Free models only:** Roblox materials, plus only FREE Toolbox models with their scripts removed. Never buy anything.
- **Debug flags:** before any commit, `src/shared/Config.luau` must have these values:
  - `Config.DebugOwnAllInStudio = false`
  - `Config.DebugStadiumLevel = 1`
  - `Config.StartCash = 15`
- **Ask me first** before any of these:
  - publishing the game
  - creating game passes or developer products
  - changing Robux prices
  - making the repo public
  - anything that spends Robux
- **Commits:** end every commit message with a co-author line.

## What is already done (last commit 7015cc6)
- Club creation and 15 stadium levels.
- A modern stadium with the club badge on the stands.
- The kit designer.
- Snacks held in the hand.
- Pads on each facility's spot, which you can step on or press E.
- Respawn next to the Club Safe after a match.
- Walk-in market, trophy room and dorms with a chill area.
- Pitch lines and Toolbox goals.
- Footballers in kits passing a ball.
- NPCs in work clothes.

## What is still to do (in this order)
1. **Cheaper Burger Stand.** In `Config.luau` → `Shops.Snacks`, prices come from `base` and `incomeSecs` (price grows with income, which reaches 27,000+). Cap snack prices at a fixed, normal value, for example 50–500.
2. **Real seats in the stadium.** The player should be able to sit with the popcorn: add `Seat` parts in the stands (Builders stand rows).
3. **Walk-in Youth Academy.** Make it a walk-in building with classrooms and benches (use `room()`).
4. **Training ground.** Put cones, benches and practice goals from `assets/toolbox/pitch` on the training area (around x -64, z -87).
5. **Textures.** Better materials on buildings (Brick, Concrete, WoodPlanks…) and more Toolbox food or stand buildings.
6. **Footballers' animations.** Real dribble and tackle animations.
7. **Shop M5.** Developer products: **ask me before creating them**.
8. **Publishing checklist and README update.**

For each step, tell me which files change and give me the complete new file.
