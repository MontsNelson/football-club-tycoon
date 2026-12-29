# Football Powers

Roblox football club tycoon: build your club, collect footballers, unlock football powers, play matches.

- `docs/research.md` — market & Roblox rules research
- `docs/design.md` — approved game design plan
- `docs/publish-checklist.md` — paso a paso para publicar (en español)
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
- 8 plot slots around a central arena; 12 buy pads (first buy in seconds), passive income into the Club Safe (only while you play)
- Saving with ProfileStore (session locking, autosave)
- 1v1 vs CPU rival club: charged kick with auto-aim, tackle, dribble burst, sprint with stamina, Fire Shot power, beatable keepers
- PC / controller / mobile buttons
- Creator title + chat tag

## Milestone 2 status
- Full Division 5 build path: 34 facilities (4 stands, roof, VIP boxes, Stadium Finish + decor and extras). Tuned to ~50 min without matches.
- Club creator on first join: name (TextService-filtered), 2 club colours; reopen with the "Club" button. Colours re-theme the whole stadium.
- Guide beam + arrow to the next pad; pads show price and income.
- Testing aid: set `Config.DebugOwnAllInStudio = true` to start with everything built (Studio only, keep it `false` in commits).

## Milestone 3 status
- Footballers: 50 original made-up players in 5 rarities. Each one adds % income and $/s, and trains on your pitch (up to 8 shown).
- Scouting with Scout Tokens (earned only: start 3, win 3 / draw 2 / loss 1). Odds shown in game (55/27/12/5/1 %); Epic or better guaranteed within 30 scouts.
- Transfer Market: 4 specific players for Cash, same for everyone, new list every 10 min.
- Youth Academy: a free player every 10 min (6 min with Youth Dorms). Squad slots grow with facilities (3 to 18). Sell for Cash (two taps).

## Milestone 4 status
- 8 football powers: Fire Shot, Lightning Dash, Speed Burst, Ice Tackle, Curve Shot, Magnet Control, Tornado Dribble, Giant Keeper. Buy with Cash only, upgrade to level 5 (shorter cooldown). One equipped at a time (Powers button).
- Play window: vs CPU 1v1 / 2v2 / 3v3 (your best footballers play with you), Quick Match vs players (CPU fills empty spots after 15 s, alone after 30 s), and challenging a player on the server.
- CPU teammates pass, support, press the ball carrier and defend. Pass with R / PASS button.
- PvP rewards are limited to 4 per hour against the same player (anti-farming). Menu buttons and windows hide during matches.
- Not tested yet with 2 real players (needs Studio's multi-player test or a published server).

## Playtest feedback round (after M4)
- Matches: first to 5 goals or 3 minutes. The team that conceded kicks off with the ball.
- Clear sides: yellow outline + "YOU" over your player, blue/red markers over teammates/rivals, "SCORE HERE" / "YOUR GOAL" over the goals.
- Controls panel during matches and tips in your first 3 matches. The keeper comes out and grabs the ball if you dribble into the box.
- Club badge editor (shape, pattern, icon in club colours), shown on your plot sign.
- Stadium detail: grass texture, end stands, roofs, floodlights, LED boards, fabric nets.
- Physical leaderboards around the stadium: Most Trophies and Richest Clubs (all servers; this server only in Studio).
- Choose CPU level (Easy / Medium / Hard). Harder pays more: x1 / x1.5 / x2.5 cash and 2 / 3 / 5 Scout Tokens on a win.
- Surrender button (tap twice): leave the match with no rewards. Short 5-step tutorial in your first matches, "How to play" button to see it again.
- Your avatar wears your club kit in matches (shirt = main colour, shorts = second colour), taken off after.
- 9 badge shapes (incl. crown shield, round shield, star circle, burst) and 8 patterns.
- Crowd in the stands that bobs and jumps on goals, corner flags.
- Funny made-up footballer names (no real players).

## Round 3 (feedback)
- Matches: 1v1, 2v2, 3v3 and 4v4, always with keepers. Bigger pitch; CPU players hold formation positions.
- Classic black-and-white ball, slide-tackle and dribble effects. The starter plot pitch is green grass.
- Squad: starting XI (★ on each card) and formations 4-4-2 / 4-3-3 / 3-5-2. Starters train on your pitch in formation, subs warm up on the sideline, and your starters are your teammates in matches.
- New players: free welcome pack (Rare or better), gifts during the first 20 minutes, daily reward with a 7-day streak, extra-easy first match.
- Boots (👟 button): 6 boots bought with Cash (some need Trophies), 10 upgrade levels each. Faster running and stronger shots in every match. Fire / Lightning / Ice boots add effects to strong shots. Boots show on your feet.

## NPC shops (round 4)
- **Ticket Seller** at the Ticket Booth: collect ticket sales every 2 minutes (20 s of income).
- **Club Gym** is now a walk-in building. Coach Muscles sells Sprint / Power / Cardio training: boosts for your next 3 matches.
- **Burger Stand**: Chef Patty sells snacks (burger, hot dog, energy drink) that boost your next match.
- **Fan Shop** is now a walk-in shop. Buy the Club Kit, Club Scarf and Club Cap in your club colours and wear them everywhere.
- Prices grow with your income. Everything uses in-game Cash.
- Snack prices stay normal: they grow a little with the club but are capped at 500 Cash.

## Round 5: stadium life, animations, music and Robux shop code
- **Real seats**: the seat blocks in the lower and upper stands are real `Seat` parts facing the pitch — walk onto one and your avatar sits down.
- **Popcorn**: new 🍿 snack at the snack shop (free Toolbox PopcornBox held in the hand, six bites) — perfect for sitting in the stands.
- **Walk-in Youth Academy**: brick classroom with a tactics board, teacher's desk, two rows of student desks with bench seats, changing benches and a grass training pitch. `room()` now takes wall/floor/roof materials.
- **Training ground** (Practice Goals): free Toolbox Goal1 practice goals (block goals as fallback), a cone slalom, locker benches, a ball, corner flags and small Toolbox bleachers. The Academy training pitch goal now faces the pitch.
- **Materials & props**: Brick, Concrete, Marble, Plaster, WoodPlanks, Metal, Asphalt and Fabric on stands, rooms, kiosk, bus, gates, screens and statue. New free Toolbox props: BurgerStand model, popcorn cart on the plaza, fries and striped soda cup on the snack counter.
- **Dribble & tackle animations** (`src/shared/Pose.luau`): procedural poses written to joint `Transform` in PreSimulation — works with AnimationConstraint joints (R15) and Motor6D (R6 fallback). Q = quick 360 spin, F (Tornado Dribble) = double spin, E = slide tackle; CPU players play the slide when they tackle.
- **Music & sounds** (`src/client/Audio.luau`, `Config.Audio`): free Creator Store audio via Roblox AudioPlayer objects — club playlist on your plot, match playlist plus looping stadium crowd in matches, kick / whistle / goal cheer effects. Swap any ID in `Config.Audio`.
- **Robux shop code (M5)**: `Config.Robux` lists game passes and developer products with suggested Robux prices and IDs at 0 (shown as "Coming soon" until the owner creates them). `src/server/Robux.luau` handles ProcessReceipt (cash packs, 2x Cash boost, one-time Starter Pack, PurchaseIds idempotency), game pass ownership, 2x Cash multiplier (safe income, match cash, ticket sales — never match results) and Auto-Collect. Client window: `src/client/RobuxUI.luau` (🛒 Robux button).
- **Publishing**: see `docs/publish-checklist.md`.

## Round 6: stadium upgrade (branch `stadium-upgrade`)
Play-tested in Studio on 22 December 2026 (Rounds 6 to 8): no script errors. Tried: a new club, a full club at stadium level 15, 3v3 and 2v2 against the CPU, a night match with snow, buying and upgrading a power, quests, claiming a reward, and two test players teaming up for a 2v2. Not tried yet: a phone, several full clubs at once, real friends (friend bonus and invites), pair against pair, Quick Match with mates, a mate leaving mid-match, season rewards, saving.
- **Players**: rounded body, hair picked from the footballer's name, designed kits with surname and number for teammates and CPU clubs, keeper kits with gloves (`Rigs.luau`, `Match.luau`). If the rounded body parts don't load, the game falls back to the plain body.
- **Main stadium** (`World.luau`): round goalposts, a string net that ripples on goals, dugouts, players' tunnel with a walk-out before kick-off, striped corner flags, pitch lights, fans with hair and raised arms.
- **Matches**: referee who follows play; a tackle from behind can be a foul (yellow card, the second is red = 6 seconds out; `Config.Match.FoulChance`). Scorers celebrate.
- **Play window**: day / night, no weather / rain / snow, and your celebration (`Sky.luau`; only on your own screen, not saved).
- **Club buildings** (`Builders.luau`): `roomDetails` adds bases, windows, awnings and club-colour stripes to every walk-in building, and each one has its own front (gym, fan shop, academy, medical, locker room, trophy room, dorms, market). Press conference corner with the Press Box.
- **Training** (`Training.luau`, `Squad.luau`): the starters play a small match on the club pitch with kicks, shots and celebrations; a youth player dribbles through the cones, another shoots at the practice goal, and a coach watches.
- **Upgrade pads**: each stadium level is bought at the part of the stadium it builds, instead of all at one spot (`STADIUM_LEVEL_SPOTS` in `Plots.luau`).

### Round 7: quests, power objects and season (same branch)
- **Daily quests** (`Quests.luau`, `Config.Quests`): 3 new ones each day at midnight UTC, picked so the club can do them. They pay coins only, plus season XP; doing all three gives a coin bonus. `Track.luau` reports what players do; the rules are in `src/shared/Progress.luau`.
- **Powers as objects** (`PowerStands.luau`): 8 objects on stands in front of the stadium. Walk up to buy, use or upgrade. Coins only, no trophies needed. The power you have on floats at your shoulder. New power: Speed Burst.
- **Season** (`Config.Season`, `SeasonRewards`, `SeasonPaidRewards`): 28 days, 30 tiers. Free track: coins, Scout Tokens and three footballers. Paid track: coins, 2x Cash time and +25% club coins (`paidCash`). It never makes anyone stronger in a match. The Robux product "SeasonPass" has ID 0, so it shows "Coming soon" until the owner creates it and sets the price.
- Check in Studio: the look and size of the power objects, the one at your shoulder, room around the stands at (±13 to ±31, 90), the Quests button under the trophies on a phone, and a claim of each kind.

### Round 8: play with friends (same branch)
- **Friend bonus** (`Friends.luau`, `Config.FriendCash`): Roblox friends on the same server earn more club coins: 1.5x with one, 1.75x with two, 2x with three. More than three add nothing. It stacks with the other coin boosts.
- **Mates**: in the Play window, "Team up" with another player. While you have a mate, any 2v2 or bigger (CPU, Quick Match or challenge) puts you both on the same team, so two pairs can play each other. `src/shared/Teams.luau` keeps mates together in Quick Match. "Invite friends" opens Roblox's own invite window.
- Check with 2 to 4 test players (Studio's local server test): team up, 2v2 vs CPU, pair vs pair, cancelling, and a mate leaving mid-match. Friendship can only be checked in a published game with real accounts.

### Round 9: phone, stairs, reset, running players (branch `phone-stairs-reset`)
The `trophy-bosses` work (28 December) is now merged in the branch `look-and-launch`. Publish from there, not from this branch.
- **Phone** (`Device`, `TouchPad`, `PhoneHud`): one Menu button instead of the left column, own match buttons around the jump button, Sprint is a switch, windows get shorter before they get smaller, Play has two tabs, the club creator is side by side.
- **No money while away**: the club only earns while you play.
- **Club reset** (`RebirthUI`, `Plots.rebirth`, `Config.Rebirth`): needs Stadium Finish. Buildings, coins and the safe start again; +20% income for good each time, up to 10 times.
- **Corner staircases** (`Builders.luau`): round stairs in three corners up to every tier, from stadium level 2.
- **Computer players run, walk and tackle** (`NpcAnim`): each client plays Roblox's default animations; the server only marks moves with the "Pose" attribute.
- **Pranks** (`Config.Robux.Products`, kind `prank`): Giant Fart (10), Thunder Flash (15), Mega Horn (10) for the whole server, one every 5 seconds. No flash during a match; anyone can switch pranks off in the Robux window. 
- **Shop items created in Roblox (29 December)**: Season Pass, Starter Pack, the three pranks, 2x Cash and Auto-Collect. The two passes are still off sale: once this version is published, set 2x Cash to 299 and Auto-Collect to 149, with managed pricing off. Cash packs and the 15-minute boost are not created yet.
- Not tried in Roblox yet. Check: a real phone, a match with NPCs, the stairs, and a reset with a throwaway save.

### Round 10: TV look and gift codes (branch `look-and-launch`, starts from `phone-stairs-reset`)
Includes the trophy bosses, bigger dorm, burger house, seats and shirts from 28 December. Every building was built outside Roblox after the merge and none run into each other.
- **Pitch** (`World.luau`): goal areas, penalty spots and arcs, round corner arcs, a real centre circle, mowing in both directions, worn grass in the goal mouths.
- **Big screens** behind both goals with score, clock and club names; players in the lobby can follow the match on them.
- **Crowd**: home fans on the left and away fans on the right wear the clubs' colours; only the side that scored jumps.
- **Light** (`Sky.luau`): softer air and richer colours; glow and sun rays only on computers.
- **Gift codes** (`Codes.luau`, `Config.Codes`): third tab of the Quests window. KICKOFF, GOLAZO and POWERS. Coins and Scout Tokens only, one use per player.
- Checked outside Roblox: syntax, types, the arena drawn in 3D, and the code rules. **Not tried in Studio yet.** Check: a boss match, a goal in the last second, and typing a code on a phone.
- Each code logs a custom event ("Code_KICKOFF"...), so one code per video channel shows which channel brings players.

Check first in Studio: players' bodies and hair, players' height off the ground, the knee slide, pads not hidden by buildings, building signs not covered, and speed on a phone with several clubs built.

Still to build from the owner's list: league table, cups with penalty shootouts and a trophy lift, and choosing the stadium's name.

### Round 11: running players, team screen, own icons and sounds (same branch)

- **Running players** (`Gait.luau`, `NpcAnim.luau`): legs and arms of the computer players are moved by code from the distance they really travel. No animation has to load.
- **Team screen** (`SquadUI.luau`, `Lineup.luau`): small cards on the formation, bench beside it. Drag a card, or tap it and Move, to swap; Best team puts everyone where they play best. `Starters` now holds the spot number of each pick (old saves with `true` still work).
- **Icons** (`Icons.luau`, `Config.Icons.Sheet`): upload `assets/upload/icons.png` and paste its id. Until then the game shows emoji. The picture is drawn by `assets/upload/icons.js`.
- **Sounds for everyone** (`Config.Robux.Products`, `Config.Audio.Sfx`): six new ones made by `assets/upload/snd.py`. Each needs its uploaded audio id and a developer product id; until both are set it shows "Coming soon". Listen plays it only for you, and the ON/OFF button mutes them.
- **Goal replay removed**; the pause after a goal is 3 seconds again.
- Checked outside Roblox: syntax, line-up rules, icon texts, the real windows drawn with the icons, and the running cycle. **Not tried in Studio.**
