# Gravity Flip — Crank Edition (Playdate)

A Playdate port of Gravity Flip. **The crank flips the world's gravity.**
Grab the **Breaker (B)** power-up to smash straight through the grumps.

Faithful port of the iOS Gravity Flip (`game.html`): you don't move — you spin
the whole world's gravity in 4 directions and fall. Same deterministic world,
red grumps, coins, zones/worlds, power-ups and the "don't stop or the static
gets you" stuck-death.

## Controls
- **Crank** → rotates the world's gravity. A quarter-turn (90°) = one 90° flip,
  so cranking continuously spins the world step by step.
- **D-pad Left / Right** → rotate gravity (handy in the Simulator without a crank).
- **A** → start / retry. **B** → end run / back to title.

## Power-ups
Shield, Ghost Mode, Coin Magnet, Slow-Mo, Double Score — and the new
**BREAKER**: ~5 seconds where you smash straight through any block (grumps and
solids) instead of bouncing or dying.

## Note on visuals
Playdate is a 1-bit (black & white) handheld, so it can't show the colorful
candy/neon art of the iOS version. The gameplay is faithful; the look is
necessarily 1-bit.

## Folder layout
```
GravityFlip-Playdate/
  Source/
    main.lua     <- the whole game
    pdxinfo      <- Playdate project metadata
  README.md
```

## Build & run
1. Install the **Playdate SDK** (free): https://play.date/dev/
2. Compile:
   ```
   pdc "GravityFlip-Playdate/Source" "GravityFlip Crank.pdx"
   ```
3. Run it in the **Playdate Simulator** (open the generated `.pdx`),
   or **sideload** to your device via https://play.date (Account → Sideload).

## Tuning (in main.lua)
- `GRAV`, `MAXV` — fall feel.
- `speed` start value + `speed += 0.0015` — difficulty ramp.
- `breaker = 150` — power-up duration in frames (30 fps → 5 s).
- Spawn rates inside `spawnChunk()` (coin 0.7, power-up 0.12).

## Notes
This is a native Playdate build (Lua), separate from your iOS App Store package.
1-bit graphics, 400×240, 30 fps. Faces and shards are drawn in code — no assets needed.
