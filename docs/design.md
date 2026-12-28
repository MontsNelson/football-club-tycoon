# Game Design Plan — Football Powers

Status: **APPROVED 2026-12-20.** Name: Football Powers. Style: cartoon low-poly. Pass prices ~99–299 R$. Creator title for the two creators. Based on `docs/research.md`.

## 1. One-line pitch
Build your football club from a dirt pitch to a glowing mega-stadium, **collect footballers** who earn you money, unlock **football powers**, and take your squad into **fast 1v1–3v3 matches** against other players' clubs.

## 2. Pillars
1. **Instant progress** — first purchase in <10 s, something new every 30–60 s early on.
2. **Collect & show off** — footballers with rarities live on your plot and earn $/s (the trending "collection" hook, without paid gacha).
3. **Matches feel great** — responsive, short, skill-based; paid stuff never decides a match.
4. **Fair & safe** — Minimal maturity, filtered text, no real trademarks, honest shop.

## 3. Core loop
```
Join → claim plot → buy pads (Cash) → facilities + footballers earn Cash/s
     → play matches (Trophies, Scout Tokens, Cash) → scout/train footballers
     → unlock & upgrade powers → bigger stadium → Promotion (rebirth) → repeat with multiplier
```

## 4. The plot (club ground)
- 8 plots per server in a ring around a central **Match Arena + Plaza** (leaderboards, rival club statues, event board).
- Each plot is ~ 160×220 studs. Build order (main path, ~35 pads in Division 5):
  1. Dirt pitch + wooden goals (free) → 2. Ticket booth (first income) → 3. Benches → 4. Grass pitch → 5. Training cones/drills → 6. Locker room → 7. Floodlights → 8. Small stand → 9. Snack kiosk → 10. Academy building → 11. Big stands (4 sides, separately) → 12. Fan shop → 13. Scoreboard → 14. Trophy room → 15. Roof → 16. VIP boxes → 17. Stadium finish (fireworks moment) → **Promotion unlocked**.
- **Side branches:** decor (flags, fountains, club statue), extra trainer slots, extra footballer display spots.
- A beam/arrow points to the next affordable pad; pads show price, icon and what they unlock.
- **Performance:** far plots use a low-detail version (StreamingEnabled + model LOD swap); part budget per finished plot ≈ 1,500.

## 5. Economy
- **Cash** (main, sold in cash packs), **Scout Tokens** (earned only, never sold), **Trophies** (from matches; for leaderboards/unlocks), **Skill Points** (from training facilities; upgrade powers & footballers).
- Income sources: ticket booth, kiosks, fan shop (passive), footballers ($/s each by rarity & level), matches.
- Collect: cash goes into the **Club Safe**; walk on it or tap "Collect" (Auto-Collect pass collects for you).
- **No offline earnings:** the club only earns while you play (owner decision, 28 December 2026).
- Prices grow ~×1.35 per step; tuned so Division 5 → Promotion ≈ 45–60 min for a new player.

## 6. Footballers (collection)
- Rarities: Common, Uncommon, Rare, Epic, Legendary, (event-only) Mythic. Original, fun names (no real players).
- Each has: position (GK/DEF/MID/FWD), 3 stats (Pace, Shot, Defense), $/s, level (Skill Points).
- **How to get them:**
  - **Scouting** with Scout Tokens — odds shown on screen, pity: guaranteed Epic+ every 30 scouts.
  - **Transfer Market** — rotating list of specific footballers for Cash (no randomness).
  - **Academy** — slowly trains a free youth player every X minutes.
  - Quest/event rewards.
- They walk around your plot, do training drills, celebrate when you score. Max display slots grow with facilities.
- In matches your top players become your **CPU teammates** (stats are normalized in PvP, see §9).

## 7. Football powers
Equip 1 (2 with Extra Power Slot pass, 3 after Division 3 promotion — free path exists). Each has 5 upgrade levels (shorter cooldown / small effect boost; capped so skill wins).

| Power | Effect | Cooldown |
|---|---|---|
| 🔥 Fire Shot | Fast, flaming shot that knocks keeper back slightly | 20 s |
| ⚡ Lightning Dash | Short teleport-dash with the ball | 12 s |
| ❄️ Ice Tackle | Tackle that slows the target 2 s | 15 s |
| 🌀 Curve Shot | Shot that bends around players (aim with camera) | 14 s |
| 🧲 Magnet Control | Pulls a loose ball nearby to your feet | 16 s |
| 🧤 Giant Keeper | Your keeper grows 1.5× for 4 s | 25 s |
| 🌪️ Tornado Dribble | Spin dribble; immune to tackles 1.5 s | 18 s |

MVP ships **Fire Shot** only. Each power has VFX, sound, camera shake/FOV pulse, and a clear wind-up so opponents can react.

## 8. Matches
- **Modes:** vs CPU club (anytime, from your plot's "Match" pad), **challenge a player** (click their plot sign / player list → invite), **Quick Match** queue in the plaza (1v1, 2v2, 3v3; CPU fills empty slots).
- Teleport into the shared **Match Arena** (2 arenas per server; queue if busy). Matches: 3 min (+golden goal), small pitch, walls (no throw-ins) for speed.
- **Controls:** move, sprint (stamina), kick (hold to charge, auto-aim toward goal with mouse/camera bias), pass (tap kick near a teammate direction), tackle/slide (cooldown), dribble burst, power.
  - PC: WASD, Shift sprint, LMB kick/charge, E tackle, Q dribble burst, F power, R pass.
  - Controller: LS move, RT kick, B tackle, X dribble, Y power, LB sprint.
  - Mobile: joystick + big buttons (Kick, Tackle, Dribble, Power, Sprint), repositionable later.
- **Ball:** server-authoritative ball, with the **client-ownership trick** from our old game (the player with possession simulates the ball locally; server validates speed/distance).
- **Goalkeepers:** CPU keepers, beatable; sometimes dive the wrong way (difficulty-based).
- **CPU difficulty:** Easy / Medium / Hard (rival clubs scale with division).
- **Rewards:** win = Trophies + Cash + Scout Token; lose = small Cash; daily first-win bonus. No rewards for unfinished matches (anti-farm: matches vs the same player cap rewards per hour).

## 9. Fairness rules (no pay-to-win in matches)
- In PvP, footballer stats are **normalized to a band** (rarity changes look/celebration, only small stat diff).
- Power level max effect difference is ~15%; everyone has access to every power through play.
- 2x Cash / boosts affect the tycoon only, never match outcome.

## 10. Progression
- **Divisions 5 → 1 → Super League** (fictional). Promotion = rebirth: resets plot & Cash, keeps footballers, powers, cosmetics, trophies. Gives +50% permanent Cash multiplier per promotion, new stadium theme, new facility tier, new title.
- **Club level** from XP (purchases, matches) → small unlocks every level.
- **Leaderboards:** server (Cash/s), global (OrderedDataStore): Total Trophies, Wins, Highest Division. Refresh every few minutes.

## 11. Clubs (identity, no trademarks)
- **Club creator** on first join (skippable, defaults random): name (TextService-filtered), 2 colors, crest builder (shape + icon + colors), kit designer (pattern + colors). Shown on stadium, kits, scoreboard, plot sign.
- **Fictional rival CPU clubs** (original names, inspired by cities):
  - London — *Thames Thunder FC* (navy/gold)
  - Madrid — *Meseta Royals* (white/purple)
  - Barcelona — *Costa Mariners* (teal/orange)
  - Manchester — *Mill Town Bees* (black/yellow)
  - Milan — *Navigli Falcons* (red/white)
  - Munich — *Alpine Lions* (red/grey)
  - Paris — *Seine Comets* (blue/silver)
  - Buenos Aires — *Riachuelo Tango* (sky blue/navy)
  - Rio — *Copacabana Waves* (green/yellow)
  - Cartagena — *Muralla Pirates* (orange/black)
  Names are checked to avoid existing clubs before release.

## 12. Shop (prices = suggestions, owner decides)
**Game passes:** 2x Cash (~299 R$), Auto-Collect (~149), VIP Lounge (private plot room + chat tag, ~199), Extra Power Slot (~249), Club Customizer+ (extra crest icons, patterns, ~99).
**Developer products:** Cash packs (scaled to progress), 15-min 2x Cash boost, 15-min Training boost (Skill Points), Instant pad finish (tycoon only).
**Cosmetics:** boots, trails, goal celebrations, kits patterns, stadium themes.
**Starter Pack** (one-time, ~99 R$): Cash + exclusive kit + trail + 30-min boost.
Rules: honest prices, no fake discounts, no FOMO-locked gameplay, Scout Tokens never sold.

## 13. Retention
Daily login streak (day 7 prize shown from day 1), daily & weekly quests, codes (social links only via allowed Roblox settings), group join reward, friend-join bonus, **Cup Weekend** events (special trophy, temporary Mythic footballer earnable by play), weekly small updates.

## 14. Feel & presentation
- Art style: **TBD by owner** (recommend bright low-poly/cartoony: reads well on mobile, cheap on performance).
- Procedural animations first (kick wind-up, slide, keeper dive, celebrations) via Motor6D tweening; Animation Editor assets later, uploaded to **your** account/group.
- Camera: slight FOV pulse on sprint, shake on power shots, goal replay-cam.
- Sound: kick thud, crowd that grows with stadium size, goal horn.

## 15. Technical plan
- **Rojo** project, code in repo: `src/shared` → `ReplicatedStorage/Shared`, `src/server` → `ServerScriptService/Server`, `src/client` → `StarterPlayerScripts/Client`. Build/static map parts generated in code or baked with **Lune**.
- Use Rojo `serve` + the Rojo Studio plugin to sync into the open Studio; use **Studio MCP** to Play-test, read Output, screenshots. If Rojo sync is awkward with MCP, fallback: `rojo build` → `.rbxlx` that Studio opens.
- **ProfileStore** for data (session lock, autosave, purchase IDs).
- Remotes: one `Net` module, every remote typed & validated, per-player rate limits, server checks distance/cooldowns/money.
- Testing: `lune` syntax/unit checks on pure modules (economy formulas, odds), Studio Play + multi-client "Team Test".

## 16. Milestones
| # | Milestone | Content |
|---|---|---|
| **M1 – MVP** | 1 plot (of 8 slots), ~12 pads, Cash loop, Club Safe, saving (ProfileStore), Fire Shot, 1v1 vs CPU in arena, PC+mobile basic controls |
| M2 | Full Division 5 build path, offline earnings, club creator, 8 plots |
| M3 | Footballers: scouting (odds + pity), transfer market, academy, display/walking NPCs |
| M4 | All 7 powers + upgrades, 2v2/3v3, PvP challenges & Quick Match |
| M5 | Shop: passes, products (ProcessReceipt), cosmetics, starter pack — **owner creates IDs** |
| M6 | Quests, daily rewards, codes, leaderboards, rival clubs, promotion/rebirth |
| M7 | Polish: animations, VFX, sounds, mobile UI pass, performance with many players |
| M8 | Publish checklist (owner publishes) |

## 17. Open questions for the owner
1. Game name (5 options in chat).
2. Art style: cartoony/low-poly vs realistic.
3. Robux price comfort range.
4. Creator badge/role for you and your brother?
