-- ============================================================
--  GRAVITY FLIP  —  Playdate port (faithful to game.html)
--  * Crank rotates the WORLD's gravity in 4 directions
--    (D-pad Left/Right also rotate). You don't move — you spin
--    the world and fall. Dodge red grumps, grab coins.
--  * Don't stop moving — "the static" gets you (stuck death).
--  * Power-ups: Shield, Ghost, Magnet, Slow-Mo, Double Score,
--    and BREAKER — smash through blocks for a short time.
--  Display 400x240, 1-bit, 30 fps. Constants are tuned for the
--  small screen but kept proportional to the original.
-- ============================================================

import "CoreLibs/graphics"

local gfx <const> = playdate.graphics
local SW <const>, SH <const> = 400, 240
local CX <const>, CY <const> = 200, 120

-- ---- config (scaled from the original game.html) -----------
local CELL      <const> = 44
local BLOCK_PAD <const> = 5
local PLAYER_R  <const> = 9
local ACCEL     <const> = 900       -- px/s^2
local MAX_SPEED <const> = 360       -- px/s
local FRICTION  <const> = 0.99      -- per frame
local STUCK_LIMIT <const> = 2.2
local STUCK_WARN  <const> = 1.0
local FLIP_CD   <const> = 0.10
local COIN_VALUE <const> = 25
local ZONE_LEN  <const> = 5000
local DT        <const> = 1/30
local GV <const> = { {0,1}, {1,0}, {0,-1}, {-1,0} }   -- gravity dirs

local ZONES <const> = {
  "COTTON CANDY", "DEEP SPACE", "JUNGLE", "LAVA CORE", "THE OCEAN", "NEON CITY"
}
-- power-up keys (index from world hash). BREAKER added at the end.
local POWERS <const> = {
  {k="shield", n="SHIELD"},
  {k="ghost",  n="GHOST MODE"},
  {k="magnet", n="COIN MAGNET"},
  {k="slow",   n="SLOW-MO"},
  {k="x2",     n="DOUBLE SCORE"},
  {k="brk",    n="BREAKER"},
}

-- ---- 32-bit hash (matches the original deterministic world) -
local function imul(a, b)
  a = a & 0xFFFFFFFF; b = b & 0xFFFFFFFF
  local ah = (a >> 16) & 0xFFFF; local al = a & 0xFFFF
  local bh = (b >> 16) & 0xFFFF; local bl = b & 0xFFFF
  return ((al * bl) + (((ah * bl + al * bh) & 0xFFFF) << 16)) & 0xFFFFFFFF
end
local function hash2(x, y, s)
  local h = (x * 374761393 + y * 668265263 + s * 982451653) & 0xFFFFFFFF
  h = imul(h ~ (h >> 13), 1274126177)
  h = (h ~ (h >> 16)) & 0xFFFFFFFF
  return h / 4294967296.0
end

-- ---- persistent save ---------------------------------------
local save = playdate.datastore.read() or {}
local best   = save.best   or 0
local total  = save.total  or 0
local wallet = save.coins  or 0
local function persist()
  playdate.datastore.write({ best = best, total = total, coins = wallet })
end

-- ---- state -------------------------------------------------
local state = "title"   -- title | play | revive | dead
local seed, px, py, vx, vy, gi
local camA, camTarget
local dist, score, scorePts, coins, flips
local stuckT, flipCd, deathT, shake, warned
local curZone, banner, bannerT, toast, toastT
local pow, continues, reviveT, deathMsg, pendingMsg
local crankAcc = 0
local collected, defused, smashed = {}, {}, {}
local stars = {}

local function key(cx, cy) return cx .. "," .. cy end

-- ---- world queries -----------------------------------------
local function blockAt(cx, cy)
  local k = key(cx, cy)
  if smashed[k] then return 0 end
  if defused[k] then return 1 end
  if math.abs(cx) <= 2 and math.abs(cy) <= 2 then return 0 end
  local density = 0.13 + math.min(0.05, dist / 60000 * 0.05)
  if hash2(cx, cy, seed) > density then return 0 end
  local redRatio = 0.22 + math.min(0.16, dist / 40000 * 0.16)
  return hash2(cx * 7 + 1, cy * 13 + 5, seed) < redRatio and 2 or 1
end
local function coinAt(cx, cy)
  if blockAt(cx, cy) ~= 0 then return false end
  if math.abs(cx) <= 1 and math.abs(cy) <= 1 then return false end
  if hash2(cx * 53 + 29, cy * 41 + 13, seed + 99) < 0.009 then return false end
  return hash2(cx * 31 + 11, cy * 17 + 3, seed + 7) < 0.04 and not collected[key(cx, cy)]
end
local function powerAt(cx, cy)
  if blockAt(cx, cy) ~= 0 then return -1 end
  if math.abs(cx) <= 2 and math.abs(cy) <= 2 then return -1 end
  if collected["p" .. key(cx, cy)] then return -1 end
  if hash2(cx * 53 + 29, cy * 41 + 13, seed + 99) >= 0.009 then return -1 end
  return math.floor(hash2(cx * 9 + 2, cy * 23 + 8, seed + 5) * #POWERS) + 1
end

-- ---- lifecycle ---------------------------------------------
local function reset()
  seed = math.random(0, 1000000000)
  px, py, vx, vy, gi = 0, 0, 0, 0, 1
  camA, camTarget = 0, 0
  dist, score, scorePts, coins, flips = 0, 0, 0, 0, 0
  stuckT, flipCd, deathT, shake, warned = 0, 0, 0, 0, false
  curZone, banner, bannerT, toast, toastT = 0, "", 0, "", 0
  pow = { shield=false, ghost=0, magnet=0, slow=0, x2=0, brk=0 }
  continues, reviveT, deathMsg, pendingMsg = 0, 0, "", ""
  crankAcc = 0
  collected, defused, smashed = {}, {}, {}
  stars = {}
  for i = 1, 50 do stars[i] = { x = math.random() * SW, y = math.random() * SH, s = math.random() < 0.5 and 2 or 1 } end
end

local function reviveCost()
  if continues == 0 then return 0 end
  return math.floor(50 * (2 ^ (continues - 1)))
end

local function die(msg)
  if state ~= "play" then return end
  pendingMsg = msg; state = "revive"; reviveT = 5; shake = 10
end

local function finalizeDeath()
  state = "dead"; deathMsg = pendingMsg; deathT = 0; shake = 14
  if score > best then best = score end
  total = total + score
  persist()
end

local function doRevive()
  local cost = reviveCost()
  if cost > wallet then return end
  if cost > 0 then wallet = wallet - cost end
  continues = continues + 1
  pow.ghost = math.max(pow.ghost, 2.5)
  vx, vy, stuckT, warned = 0, 0, 0, false
  state = "play"
  toast = cost > 0 and ("REVIVED  -" .. cost) or "FREE REVIVE!"; toastT = 1.6
  persist()
end

-- ---- input: crank rotates gravity --------------------------
local function rotate(dir)
  if flipCd > 0 then return end
  flipCd = FLIP_CD
  gi = (gi + (dir > 0 and 1 or 3)) % 4
  camTarget = camTarget + dir * (math.pi / 2)
  flips = flips + 1
end

local function readInput()
  if playdate.buttonJustPressed(playdate.kButtonRight) then rotate(1) end
  if playdate.buttonJustPressed(playdate.kButtonLeft)  then rotate(-1) end
  if not playdate.isCrankDocked() then
    local ch = playdate.getCrankChange()
    crankAcc = crankAcc + ch
    while crankAcc >= 90 do rotate(1);  crankAcc = crankAcc - 90 end
    while crankAcc <= -90 do rotate(-1); crankAcc = crankAcc + 90 end
  end
end

-- ---- power-ups ---------------------------------------------
local function applyPower(pi)
  local p = POWERS[pi]
  if     p.k == "shield" then pow.shield = true
  elseif p.k == "ghost"  then pow.ghost = 5
  elseif p.k == "magnet" then pow.magnet = 7
  elseif p.k == "slow"   then pow.slow = 6
  elseif p.k == "x2"     then pow.x2 = 8
  elseif p.k == "brk"    then pow.brk = 5 end
  toast = p.n .. "!"; toastT = 1.8
end

-- ---- collision (with shield / ghost / breaker) -------------
local function collide()
  local mincx = math.floor((px - PLAYER_R) / CELL)
  local maxcx = math.floor((px + PLAYER_R) / CELL)
  local mincy = math.floor((py - PLAYER_R) / CELL)
  local maxcy = math.floor((py + PLAYER_R) / CELL)
  for cx = mincx, maxcx do
    for cy = mincy, maxcy do
      local b = blockAt(cx, cy)
      if b ~= 0 then
        if not (b == 2 and pow.ghost > 0) then
          local bx, by = cx * CELL, cy * CELL
          local nx = math.max(bx, math.min(px, bx + CELL))
          local ny = math.max(by, math.min(py, by + CELL))
          local dx, dy = px - nx, py - ny
          local d2 = dx * dx + dy * dy
          if d2 < PLAYER_R * PLAYER_R then
            if pow.brk > 0 then
              smashed[key(cx, cy)] = true
              scorePts = scorePts + 15 * (pow.x2 > 0 and 2 or 1)
              shake = math.max(shake, 4)
            elseif b == 2 then
              if pow.shield then
                pow.shield = false; defused[key(cx, cy)] = true; shake = 8
                toast = "SHIELD SAVED YOU!"; toastT = 1.5
              else
                die("BONKED BY A GRUMP"); return
              end
            else
              local d = math.sqrt(d2); if d < 0.0001 then d = 0.0001 end
              local push = PLAYER_R - d
              local ux, uy = dx / d, dy / d
              px = px + ux * push; py = py + uy * push
              local vn = vx * ux + vy * uy
              if vn < 0 then vx = vx - vn * ux; vy = vy - vn * uy end
            end
          end
        end
      end
    end
  end
end

-- ---- step --------------------------------------------------
local function stepGame()
  flipCd = math.max(0, flipCd - DT)
  toastT = math.max(0, toastT - DT)
  bannerT = math.max(0, bannerT - DT)
  shake = math.max(0, shake - 1)
  camA = camA + (camTarget - camA) * math.min(1, DT * 9)

  if state ~= "play" then
    if state == "revive" then reviveT = reviveT - DT; if reviveT <= 0 then finalizeDeath() end
    else deathT = deathT + DT end
    return
  end

  for _, k in ipairs({ "ghost", "magnet", "slow", "x2", "brk" }) do
    pow[k] = math.max(0, pow[k] - DT)
  end
  local dtw = DT * (pow.slow > 0 and 0.55 or 1)

  local g = GV[gi + 1]
  vx = vx + g[1] * ACCEL * dtw
  vy = vy + g[2] * ACCEL * dtw
  vx = vx * FRICTION; vy = vy * FRICTION
  local sp = math.sqrt(vx * vx + vy * vy)
  if sp > MAX_SPEED then vx = vx / sp * MAX_SPEED; vy = vy / sp * MAX_SPEED end

  local steps = math.max(1, math.ceil(sp * dtw / (PLAYER_R * 0.8)))
  for _ = 1, steps do
    local ox, oy = px, py
    px = px + vx * dtw / steps; py = py + vy * dtw / steps
    collide()
    local d = math.sqrt((px - ox) ^ 2 + (py - oy) ^ 2)
    dist = dist + d
    scorePts = scorePts + (d / 10) * (pow.x2 > 0 and 2 or 1)
    if state ~= "play" then return end
  end
  score = math.floor(scorePts)

  local zi = math.floor(dist / ZONE_LEN)
  if zi ~= curZone then
    curZone = zi
    banner = "WORLD " .. (zi + 1) .. " - " .. ZONES[(zi % #ZONES) + 1]
    bannerT = 2.5
  end

  -- pickups
  local pickR = pow.magnet > 0 and 175 or (PLAYER_R + 11 + 6)
  local range = pow.magnet > 0 and 3 or 1
  local ccx = math.floor(px / CELL); local ccy = math.floor(py / CELL)
  for cx = ccx - range, ccx + range do
    for cy = ccy - range, ccy + range do
      local mx, my = cx * CELL + CELL / 2, cy * CELL + CELL / 2
      local dd = math.sqrt((px - mx) ^ 2 + (py - my) ^ 2)
      if coinAt(cx, cy) and dd < pickR then
        collected[key(cx, cy)] = true; coins = coins + 1; wallet = wallet + 1
        scorePts = scorePts + COIN_VALUE * (pow.x2 > 0 and 2 or 1)
      end
      local pi = powerAt(cx, cy)
      if pi > 0 and dd < PLAYER_R + 18 then
        collected["p" .. key(cx, cy)] = true; applyPower(pi)
      end
    end
  end

  if math.sqrt(vx * vx + vy * vy) < 30 then stuckT = stuckT + DT else stuckT = 0; warned = false end
  if not warned and stuckT > STUCK_WARN then warned = true end
  if stuckT > STUCK_LIMIT then die("THE STATIC GOT YOU") end
end

-- ---- rendering ---------------------------------------------
local function worldToScreen(wx, wy)
  local c, s = math.cos(camA), math.sin(camA)
  local dx, dy = wx - px, wy - py
  local rx = dx * c + dy * s
  local ry = -dx * s + dy * c
  local sx = (shake > 0) and (math.random() * 2 - 1) * 2 or 0
  local sy = (shake > 0) and (math.random() * 2 - 1) * 2 or 0
  return CX + rx + sx, CY + ry + sy
end

local function drawCellBlock(cx, cy, b)
  local bx, by = cx * CELL, cy * CELL
  local p = BLOCK_PAD
  local x1, y1 = worldToScreen(bx + p, by + p)
  local x2, y2 = worldToScreen(bx + CELL - p, by + p)
  local x3, y3 = worldToScreen(bx + CELL - p, by + CELL - p)
  local x4, y4 = worldToScreen(bx + p, by + CELL - p)
  if b == 1 then
    gfx.setColor(gfx.kColorWhite)
    gfx.fillPolygon(x1, y1, x2, y2, x3, y3, x4, y4)
  else
    gfx.setColor(gfx.kColorWhite); gfx.setLineWidth(2)
    gfx.drawPolygon(x1, y1, x2, y2, x3, y3, x4, y4, x1, y1)
    gfx.drawLine(x1, y1, x3, y3)   -- danger X
    gfx.drawLine(x2, y2, x4, y4)
  end
end

local function drawPlayerAvatar()
  local px2, py2 = CX, CY
  if pow.brk > 0 then
    gfx.setColor(gfx.kColorWhite); gfx.setLineWidth(1)
    gfx.drawCircleAtPoint(px2, py2, PLAYER_R + 5 + (math.floor(pow.brk * 30) % 5))
  end
  if pow.shield then
    gfx.setColor(gfx.kColorWhite); gfx.setLineWidth(1)
    gfx.drawCircleAtPoint(px2, py2, PLAYER_R + 4)
  end
  gfx.setColor(gfx.kColorWhite)
  if pow.ghost > 0 then
    gfx.drawCircleAtPoint(px2, py2, PLAYER_R)   -- hollow when phasing
  else
    gfx.fillCircleAtPoint(px2, py2, PLAYER_R)
    gfx.setColor(gfx.kColorBlack)
    gfx.fillRect(px2 - 4, py2 - 3, 2, 3)
    gfx.fillRect(px2 + 2, py2 - 3, 2, 3)
  end
end

local function drawHUD()
  gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
  gfx.drawText("SCORE " .. score, 6, 6)
  gfx.drawText("COINS " .. wallet, SW - 96, 6)
  -- active power timers
  local y = 24
  local function chip(label, t)
    if t and t > 0 then gfx.drawText(label .. " " .. math.ceil(t) .. "s", 6, y); y = y + 16 end
  end
  if pow.shield then gfx.drawText("SHIELD", 6, y); y = y + 16 end
  chip("BREAKER", pow.brk)
  chip("GHOST", pow.ghost); chip("MAGNET", pow.magnet)
  chip("SLOW", pow.slow); chip("X2", pow.x2)
  if bannerT > 0 then gfx.drawText(banner, CX - 90, 40) end
  if toastT > 0 then gfx.drawText(toast, CX - 70, SH - 40) end
  if warned and stuckT > STUCK_WARN and (math.floor(stuckT * 8) % 2 == 0) then
    gfx.drawText("MOVE!", CX - 18, SH - 22)
  end
  gfx.setImageDrawMode(gfx.kDrawModeCopy)
end

local function drawWorld()
  gfx.setColor(gfx.kColorWhite)
  for _, s in ipairs(stars) do gfx.fillRect(s.x, s.y, s.s, s.s) end
  local ccx = math.floor(px / CELL); local ccy = math.floor(py / CELL)
  for cx = ccx - 6, ccx + 6 do
    for cy = ccy - 6, ccy + 6 do
      local b = blockAt(cx, cy)
      if b ~= 0 then
        drawCellBlock(cx, cy, b)
      else
        if coinAt(cx, cy) then
          local sx, sy = worldToScreen(cx * CELL + CELL / 2, cy * CELL + CELL / 2)
          gfx.setColor(gfx.kColorWhite); gfx.setLineWidth(2)
          gfx.drawCircleAtPoint(sx, sy, 5)
        else
          local pi = powerAt(cx, cy)
          if pi > 0 then
            local sx, sy = worldToScreen(cx * CELL + CELL / 2, cy * CELL + CELL / 2)
            gfx.setColor(gfx.kColorWhite)
            gfx.fillPolygon(sx, sy - 9, sx + 9, sy, sx, sy + 9, sx - 9, sy)
            gfx.setImageDrawMode(gfx.kDrawModeFillBlack)
            gfx.drawText(string.sub(POWERS[pi].n, 1, 1), sx - 3, sy - 8)
            gfx.setImageDrawMode(gfx.kDrawModeCopy)
          end
        end
      end
    end
  end
  drawPlayerAvatar()
  drawHUD()
end

local function center(t, y, big)
  gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
  local w = gfx.getTextSize(t)
  gfx.drawText(t, CX - w / 2, y)
  gfx.setImageDrawMode(gfx.kDrawModeCopy)
end

-- ---- main loop ---------------------------------------------
reset()

function playdate.update()
  gfx.clear(gfx.kColorBlack)

  if state == "title" then
    gfx.setColor(gfx.kColorWhite)
    for _, s in ipairs(stars) do gfx.fillRect(s.x, s.y, s.s, s.s) end
    center("GRAVITY FLIP", 54)
    center("Crank the world to flip gravity", 96)
    center("Avoid red - grab coins - never stop", 116)
    center("Grab BREAKER to smash blocks", 136)
    center("Press A to start", 176)
    center("Best " .. best .. "   Coins " .. wallet, 200)
    if playdate.buttonJustPressed(playdate.kButtonA) then reset(); state = "play" end
    return
  end

  if state == "revive" then
    drawWorld()
    gfx.setColor(gfx.kColorBlack); gfx.fillRect(70, 78, 260, 92)
    gfx.setColor(gfx.kColorWhite); gfx.setLineWidth(2); gfx.drawRect(70, 78, 260, 92)
    center(pendingMsg, 88)
    local cost = reviveCost()
    if cost <= wallet then center("A = revive (" .. (cost == 0 and "free" or ("-" .. cost)) .. ")", 112) end
    center("B = end run", 132)
    center("auto-ends in " .. math.ceil(reviveT) .. "s", 150)
    if playdate.buttonJustPressed(playdate.kButtonA) then doRevive()
    elseif playdate.buttonJustPressed(playdate.kButtonB) then finalizeDeath() end
    stepGame()
    return
  end

  if state == "dead" then
    drawWorld()
    gfx.setColor(gfx.kColorBlack); gfx.fillRect(80, 70, 240, 100)
    gfx.setColor(gfx.kColorWhite); gfx.setLineWidth(2); gfx.drawRect(80, 70, 240, 100)
    center("GAME OVER", 82)
    center(deathMsg, 102)
    center("Score " .. score .. "   Best " .. best, 120)
    center("A = retry   B = title", 144)
    if deathT > 0.4 then
      if playdate.buttonJustPressed(playdate.kButtonA) then reset(); state = "play"
      elseif playdate.buttonJustPressed(playdate.kButtonB) then reset(); state = "title" end
    end
    stepGame()
    return
  end

  -- PLAY
  readInput()
  stepGame()
  drawWorld()
end
