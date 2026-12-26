import Foundation

enum BuiltInApplets {
    static let all: [CyberApplet] = [
        starfieldLua,
        cyberPetLua,
        neonBreakoutJS,
        lidarSonarLua,
        plasmaBenchJS,
        pocketSynthLua,
        snakeLua
    ]

    // 1. 3D Warp Starfield (Lua 5.4)
    static let starfieldLua = CyberApplet(
        id: "builtin-starfield-lua",
        title: "STARFIELD // 3D",
        subtitle: "60fps 3D warp starfield with touch steering & turbo",
        author: "DECK.SYS",
        language: .lua,
        iconSymbol: "sparkles",
        code: """
        -- STARFIELD // 3D (Lua 5.4)
        -- Drag on CRT or use D-Pad to steer. Hold A for WARP!
        local stars = {}
        local count = 90
        local cx, cy = 80, 80
        local speed = 55

        function init()
          for i = 1, count do
            stars[i] = {
              x = (math.random() - 0.5) * 220,
              y = (math.random() - 0.5) * 220,
              z = math.random() * 140 + 10
            }
          end
          log("STARFIELD // 3D initialized")
        end

        function update(dt)
          local warp = btn(4)
          speed = warp and 170 or 60
          if warp and math.random() < 0.25 then
            sfx(140 + math.random() * 120, 0.04, 2, 0.10)
          end

          if touch_down() then
            cx = cx + (touch_x() - cx) * 0.15
            cy = cy + (touch_y() - cy) * 0.15
          else
            if btn(0) then cx = cx - 80 * dt end
            if btn(1) then cx = cx + 80 * dt end
            if btn(2) then cy = cy - 80 * dt end
            if btn(3) then cy = cy + 80 * dt end
            cx = math.max(20, math.min(140, cx))
            cy = math.max(20, math.min(140, cy))
          end

          for i = 1, count do
            local s = stars[i]
            s.z = s.z - speed * dt
            if s.z <= 2 then
              s.x = (math.random() - 0.5) * 220
              s.y = (math.random() - 0.5) * 220
              s.z = 140
            end
          end
        end

        function draw()
          cls(0)
          for i = 1, count do
            local s = stars[i]
            local sx = cx + (s.x / s.z) * 70
            local sy = cy + (s.y / s.z) * 70
            local prevZ = s.z + (speed * 0.035)
            local px = cx + (s.x / prevZ) * 70
            local py = cy + (s.y / prevZ) * 70
            local col = s.z < 40 and 7 or (s.z < 85 and 10 or 5)
            if speed > 100 then
              line(px, py, sx, sy, col)
            else
              pix(sx, sy, col)
              if s.z < 45 then pix(sx + 1, sy, col) end
            end
          end
          text("STARFIELD 3D", 4, 4, 15)
          text("FPS:" .. math.floor(sys_fps()), 114, 4, 11)
          text(btn(4) and "WARP DRIVE ENGAGED" or "DRAG / HOLD [A] WARP", 4, 150, 9)
        end
        """,
        isBuiltIn: true
    )

    // 2. Cyber Pet Tamagotchi (Lua 5.4)
    static let cyberPetLua = CyberApplet(
        id: "builtin-cyberpet-lua",
        title: "CYBER PET",
        subtitle: "Pixel Tamagotchi with persistent stats & sprites",
        author: "DECK.SYS",
        language: .lua,
        iconSymbol: "heart.fill",
        code: """
        -- CYBER PET // Persistent Pixel Tamagotchi (Lua 5.4)
        -- Tap CRT buttons or press A (Feed), B (Play), UP (Sleep)
        local SPR_IDLE =
          "000000ffff000000" ..
          "0000ffffffff0000" ..
          "000ffffffffff000" ..
          "00ff00ffff00ff00" ..
          "00ff00ffff00ff00" ..
          "00ffffffffffff00" ..
          "00ff88ffff88ff00" ..
          "00ffffffffffff00" ..
          "000ff00ff00ff000" ..
          "0000ffffffff0000" ..
          "00000ff00ff00000" ..
          "0000ff0000ff0000" ..
          "0000000000000000" ..
          "0000000000000000" ..
          "0000000000000000" ..
          "0000000000000000"

        local hunger = 78
        local happy = 82
        local energy = 90
        local petX = 64
        local dir = 1
        local moodTimer = 0
        local moodText = "SYSTEM NOMINAL"
        local lastTouch = false
        local saveTimer = 0

        function init()
          local sh = tonumber(store_get("hunger"))
          local sp = tonumber(store_get("happy"))
          local se = tonumber(store_get("energy"))
          if sh then hunger = sh end
          if sp then happy = sp end
          if se then energy = se end
          log("CYBER PET online!")
        end

        local function doFeed()
          hunger = math.min(100, hunger + 18)
          moodText = "YUM! +18 DATA"
          moodTimer = 1.6
          sfx(520, 0.08, 0, 0.25)
          sfx(720, 0.10, 0, 0.25)
        end

        local function doPlay()
          if energy > 10 then
            happy = math.min(100, happy + 20)
            energy = math.max(0, energy - 10)
            moodText = "HAPPY! +20 FUN"
            moodTimer = 1.6
            sfx(660, 0.07, 1, 0.28)
            sfx(880, 0.09, 1, 0.28)
          else
            moodText = "TOO TIRED..."
            moodTimer = 1.4
            sfx(220, 0.14, 2, 0.2)
          end
        end

        local function doSleep()
          energy = math.min(100, energy + 25)
          hunger = math.max(0, hunger - 5)
          moodText = "RECHARGING ZZZ"
          moodTimer = 1.6
          sfx(330, 0.18, 3, 0.22)
        end

        function update(dt)
          hunger = math.max(0, hunger - 0.6 * dt)
          happy = math.max(0, happy - 0.5 * dt)
          energy = math.max(0, energy - 0.35 * dt)

          petX = petX + dir * 20 * dt
          if petX > 104 then dir = -1 end
          if petX < 24 then dir = 1 end

          if moodTimer > 0 then
            moodTimer = moodTimer - dt
            if moodTimer <= 0 then
              moodText = hunger < 30 and "FEED ME!" or (happy < 30 and "BORED..." or "VIBING AT 60HZ")
            end
          end

          local td = touch_down()
          if td and not lastTouch then
            local tx, ty = touch_x(), touch_y()
            if ty > 122 then
              if tx < 54 then doFeed()
              elseif tx < 106 then doPlay()
              else doSleep() end
            end
          end
          lastTouch = td

          if btn(4) and moodTimer <= 0.1 then doFeed() end
          if btn(5) and moodTimer <= 0.1 then doPlay() end
          if btn(2) and moodTimer <= 0.1 then doSleep() end

          saveTimer = saveTimer + dt
          if saveTimer > 3.0 then
            saveTimer = 0
            store_set("hunger", tostring(math.floor(hunger)))
            store_set("happy", tostring(math.floor(happy)))
            store_set("energy", tostring(math.floor(energy)))
          end
        end

        local function bar(label, y, val, col)
          text(label, 6, y, 7)
          rect(42, y, 108, 7, 5)
          rectf(43, y + 1, math.floor(106 * (val / 100)), 5, col)
        end

        function draw()
          cls(0)
          text("CYBER PET v1.0", 4, 4, 15)
          bar("FOOD", 16, hunger, 10)
          bar("FUN ", 26, happy, 14)
          bar("PWR ", 36, energy, 11)

          -- Habitat box
          rect(6, 48, 148, 68, 12)
          line(7, 102, 152, 102, 3)

          local bob = math.floor(math.sin(sys_time() * 5) * 3)
          spr(SPR_IDLE, math.floor(petX), 66 + bob, 2)

          text(moodText, 12, 107, 7)

          -- Touch action buttons
          rectf(6, 126, 46, 26, 1)
          rect(6, 126, 46, 26, 10)
          text("FEED", 17, 136, 10)

          rectf(57, 126, 46, 26, 1)
          rect(57, 126, 46, 26, 14)
          text("PLAY", 68, 136, 14)

          rectf(108, 126, 46, 26, 1)
          rect(108, 126, 46, 26, 11)
          text("REST", 119, 136, 11)
        end
        """,
        isBuiltIn: true
    )

    // 3. Neon Breakout (JavaScript — JavaScriptCore!)
    static let neonBreakoutJS = CyberApplet(
        id: "builtin-breakout-js",
        title: "NEON BREAKOUT",
        subtitle: "Arcade brick breaker in JavaScriptCore with combos",
        author: "DECK.SYS",
        language: .javascript,
        iconSymbol: "gamecontroller.fill",
        code: """
        // NEON BREAKOUT (JavaScript / JavaScriptCore)
        // Drag on CRT or use Left/Right D-Pad. Press A to launch!
        let paddleX = 62;
        const paddleW = 36;
        let ballX = 80, ballY = 128;
        let vx = 58, vy = -68;
        let bricks = [];
        let score = 0;
        let best = 0;
        let lives = 3;
        let particles = [];

        function buildBricks() {
          bricks = [];
          const colors = [8, 9, 10, 11, 12];
          for (let r = 0; r < 5; r++) {
            for (let c = 0; c < 8; c++) {
              bricks.push({ x: 8 + c * 18, y: 22 + r * 10, w: 16, h: 7, col: colors[r], alive: true });
            }
          }
        }

        function spawnBurst(x, y, col) {
          for (let i = 0; i < 8; i++) {
            const ang = (Math.PI * 2 * i) / 8;
            particles.push({ x: x, y: y, vx: Math.cos(ang) * 45, vy: Math.sin(ang) * 45, life: 0.35, col: col });
          }
        }

        function init() {
          const saved = store_get("best");
          if (saved) best = parseInt(saved, 10) || 0;
          buildBricks();
          log("NEON BREAKOUT ready (JS / JIT=" + sys_jit() + ")");
        }

        function update(dt) {
          if (touch_down()) {
            paddleX = touch_x() - paddleW / 2;
          } else {
            if (btn(0)) paddleX -= 115 * dt;
            if (btn(1)) paddleX += 115 * dt;
          }
          paddleX = Math.max(4, Math.min(156 - paddleW, paddleX));

          ballX += vx * dt;
          ballY += vy * dt;

          if (ballX < 4) { ballX = 4; vx = Math.abs(vx); sfx(320, 0.04, 0, 0.2); }
          if (ballX > 156) { ballX = 156; vx = -Math.abs(vx); sfx(320, 0.04, 0, 0.2); }
          if (ballY < 16) { ballY = 16; vy = Math.abs(vy); sfx(360, 0.04, 0, 0.2); }

          // Paddle bounce
          if (vy > 0 && ballY >= 140 && ballY <= 147 && ballX >= paddleX - 3 && ballX <= paddleX + paddleW + 3) {
            const hit = (ballX - (paddleX + paddleW / 2)) / (paddleW / 2);
            vx = hit * 95;
            vy = -Math.min(130, Math.abs(vy) + 2);
            sfx(480, 0.05, 1, 0.25);
          }

          // Brick collisions
          let remaining = 0;
          for (let i = 0; i < bricks.length; i++) {
            const b = bricks[i];
            if (!b.alive) continue;
            remaining++;
            if (ballX + 3 >= b.x && ballX - 3 <= b.x + b.w && ballY + 3 >= b.y && ballY - 3 <= b.y + b.h) {
              b.alive = false;
              vy = -vy;
              score += 10;
              if (score > best) {
                best = score;
                store_set("best", String(best));
              }
              spawnBurst(b.x + b.w / 2, b.y + b.h / 2, b.col);
              sfx(540 + (score % 300), 0.05, 0, 0.22);
              break;
            }
          }
          if (remaining === 0) {
            buildBricks();
            sfx(880, 0.15, 0, 0.3);
          }

          // Missed ball
          if (ballY > 164) {
            lives--;
            sfx(140, 0.2, 2, 0.25);
            if (lives <= 0) {
              lives = 3;
              score = 0;
              buildBricks();
            }
            ballX = paddleX + paddleW / 2;
            ballY = 128;
            vx = 56;
            vy = -68;
          }

          // Particles
          for (let i = particles.length - 1; i >= 0; i--) {
            const p = particles[i];
            p.x += p.vx * dt;
            p.y += p.vy * dt;
            p.life -= dt;
            if (p.life <= 0) particles.splice(i, 1);
          }
        }

        function draw() {
          cls(0);
          text("SCR:" + score, 4, 4, 15);
          text("HI:" + best, 62, 4, 10);
          text("LV:" + lives, 126, 4, 8);
          line(0, 14, 159, 14, 5);

          for (let i = 0; i < bricks.length; i++) {
            const b = bricks[i];
            if (b.alive) rectf(b.x, b.y, b.w, b.h, b.col);
          }

          for (let i = 0; i < particles.length; i++) {
            const p = particles[i];
            rectf(p.x, p.y, 2, 2, p.col);
          }

          rectf(paddleX, 142, paddleW, 5, 12);
          circf(ballX, ballY, 3, 7);
        }
        """,
        isBuiltIn: true
    )

    // 4. LiDAR Sonar & Real Sensor Tricorder (Lua 5.4)
    static let lidarSonarLua = CyberApplet(
        id: "builtin-lidar-lua",
        title: "LIDAR SONAR",
        subtitle: "Live 12 Pro Max LiDAR depth map + EMF & tilt radar",
        author: "DECK.SYS",
        language: .lua,
        iconSymbol: "dot.radiowaves.left.and.right",
        code: """
        -- LIDAR SONAR // 12 Pro Max Sensor Tricorder (Lua 5.4)
        -- Enable LiDAR in the Hardware tab for live room depth!
        local sweep = 0

        function init()
          log("LIDAR SONAR ready. Enable LiDAR in Hardware tab for live scan.")
        end

        function update(dt)
          sweep = (sweep + dt * 1.8) % (math.pi * 2)
        end

        function draw()
          cls(0)
          local live = sensor_lidar_active()
          text(live and "LIDAR: LIVE" or "LIDAR: SIM", 4, 3, live and 11 or 9)
          text(string.format("EMF:%3.0fuT", sensor_emf()), 86, 3, 10)

          -- 16x12 LiDAR Depth Grid
          local minD = 9.9
          for gy = 0, 11 do
            for gx = 0, 15 do
              local d = sensor_lidar(gx, gy)
              if d < minD then minD = d end
              local col = 1
              if d < 0.7 then col = 8
              elseif d < 1.3 then col = 9
              elseif d < 2.0 then col = 10
              elseif d < 3.0 then col = 11
              elseif d < 4.2 then col = 3
              end
              rectf(8 + gx * 9, 16 + gy * 8, 8, 7, col)
            end
          end
          rect(7, 15, 146, 98, 15)

          -- Artificial Horizon + Radar Sweep at bottom
          local pitch = sensor_pitch()
          local roll = sensor_roll()
          local hx, hy = 34, 136
          circ(hx, hy, 18, 12)
          local dx = math.cos(roll) * 16
          local dy = math.sin(roll) * 16
          local py = math.max(-10, math.min(10, pitch * 12))
          line(hx - dx, hy + py - dy, hx + dx, hy + py + dy, 11)

          -- Mini Sonar Sweep
          local sx, sy = 126, 136
          circ(sx, sy, 18, 3)
          circ(sx, sy, 9, 3)
          line(sx, sy, sx + math.cos(sweep) * 17, sy + math.sin(sweep) * 17, 11)

          text(string.format("NEAR:%.2fm", minD), 58, 124, 7)
          text(string.format("BARO:%.1f", sensor_pressure()), 58, 136, 12)
          text(string.format("BAT:%3.0f%%", sys_battery() * 100), 58, 148, 15)
        end
        """,
        isBuiltIn: true
    )

    // 5. Plasma & Metaballs Benchmark (JavaScript — showcases JIT vs JIT-less!)
    static let plasmaBenchJS = CyberApplet(
        id: "builtin-plasma-js",
        title: "PLASMA BENCH",
        subtitle: "Demoscene plasma & JIT vs JIT-less FPS benchmark",
        author: "DECK.SYS",
        language: .javascript,
        iconSymbol: "waveform.path.ecg",
        code: """
        // PLASMA BENCH (JavaScript / JavaScriptCore)
        // Press A to toggle high-res 2x2 vs 4x4 pixel cells.
        // Launch via LiveContainer + StikDebug JIT to compare FPS!
        let step = 4;
        let prevA = false;
        const ramp = [0, 1, 2, 13, 12, 11, 10, 9, 8, 14, 15, 7];

        function init() {
          log("PLASMA BENCH started. JIT=" + sys_jit());
        }

        function update(dt) {
          const a = btn(4);
          if (a && !prevA) {
            step = (step === 4) ? 2 : 4;
            sfx(step === 2 ? 720 : 440, 0.06, 0, 0.2);
          }
          prevA = a;
        }

        function draw() {
          const t = sys_time() * 1.9;
          const mx = touch_down() ? (touch_x() / 160.0) * 6.0 : 0.0;
          const my = touch_down() ? (touch_y() / 160.0) * 6.0 : 0.0;

          for (let y = 14; y < 146; y += step) {
            const fy = y * 0.055 + my;
            for (let x = 0; x < 160; x += step) {
              const fx = x * 0.055 + mx;
              const v = Math.sin(fx + t)
                      + Math.sin(fy - t * 0.8)
                      + Math.sin((fx + fy) * 0.7 + t * 1.2)
                      + Math.sin(Math.sqrt(fx * fx + fy * fy) - t * 1.5);
              const idx = Math.floor(((v + 4.0) / 8.0) * ramp.length) % ramp.length;
              rectf(x, y, step, step, ramp[idx < 0 ? 0 : idx]);
            }
          }

          rectf(0, 0, 160, 13, 0);
          rectf(0, 147, 160, 13, 0);
          text("PLASMA " + (160 / step) + "x" + Math.floor(132 / step), 4, 3, 15);
          text(sys_jit() ? "JIT:ON" : "JIT:OFF", 108, 3, sys_jit() ? 11 : 9);
          text("FPS:" + Math.round(sys_fps()) + "  [A]:RES", 4, 150, 7);
        }
        """,
        isBuiltIn: true
    )

    // 6. Pocket Chiptune Step Sequencer (Lua 5.4)
    static let pocketSynthLua = CyberApplet(
        id: "builtin-synth-lua",
        title: "POCKET SYNTH",
        subtitle: "Interactive 4-track 8-step chiptune groovebox",
        author: "DECK.SYS",
        language: .lua,
        iconSymbol: "pianokeys",
        code: """
        -- POCKET SYNTH // 4-Track Step Sequencer (Lua 5.4)
        -- Tap cells to toggle beats! Press A to Play/Pause.
        local grid = {
          {1,0,0,0, 1,0,1,0}, -- Lead
          {0,0,1,0, 0,0,1,0}, -- Arp
          {1,0,0,1, 1,0,0,0}, -- Bass
          {1,0,1,0, 1,0,1,1}  -- Noise Hat
        }
        local notes = {523.25, 392.00, 130.81, 800.0}
        local waves = {0, 1, 2, 4}
        local labels = {"SQ", "TR", "SW", "NZ"}
        local step = 1
        local accum = 0
        local playing = true
        local prevTouch = false
        local prevA = false

        function init()
          log("POCKET SYNTH ready — tap grid cells!")
        end

        function update(dt)
          local a = btn(4)
          if a and not prevA then playing = not playing end
          prevA = a

          local td = touch_down()
          if td and not prevTouch then
            local tx, ty = touch_x(), touch_y()
            local col = math.floor((tx - 24) / 16) + 1
            local row = math.floor((ty - 26) / 24) + 1
            if row >= 1 and row <= 4 and col >= 1 and col <= 8 then
              grid[row][col] = grid[row][col] == 1 and 0 or 1
              sfx(notes[row], 0.06, waves[row], 0.22)
            end
          end
          prevTouch = td

          if playing then
            accum = accum + dt
            if accum >= 0.17 then
              accum = accum - 0.17
              for r = 1, 4 do
                if grid[r][step] == 1 then
                  local pitch = notes[r]
                  if r == 1 and step > 4 then pitch = pitch * 1.25 end
                  if r == 2 and step == 7 then pitch = pitch * 1.5 end
                  sfx(pitch, r == 4 and 0.04 or 0.12, waves[r], r == 4 and 0.14 or 0.22)
                end
              end
              step = (step % 8) + 1
            end
          end
        end

        function draw()
          cls(0)
          text("POCKET SYNTH 8x4", 4, 4, 15)
          text(playing and "RUN" or "PAU", 132, 4, playing and 11 or 8)

          local colors = {10, 12, 14, 11}
          for r = 1, 4 do
            local y = 26 + (r - 1) * 24
            text(labels[r], 4, y + 6, colors[r])
            for c = 1, 8 do
              local x = 24 + (c - 1) * 16
              local active = grid[r][c] == 1
              local isPlayhead = (c == step)
              rectf(x, y, 14, 18, active and colors[r] or 1)
              if isPlayhead then
                rect(x - 1, y - 1, 16, 20, 7)
              end
            end
          end

          -- Mini live wave graphic
          for x = 4, 154, 3 do
            local amp = playing and (math.sin(x * 0.12 + sys_time() * 14) * 8) or 0
            pix(x, math.floor(136 + amp), 15)
          end
          text("TAP PADS  [A]:PLAY", 4, 150, 7)
        end
        """,
        isBuiltIn: true
    )

    // 7. Classic Snake // 99 (Lua 5.4)
    static let snakeLua = CyberApplet(
        id: "builtin-snake-lua",
        title: "SNAKE // 99",
        subtitle: "Classic grid snake with D-Pad & persistent high score",
        author: "DECK.SYS",
        language: .lua,
        iconSymbol: "arrow.triangle.turn.up.right.diamond.fill",
        code: """
        -- SNAKE // 99 (Lua 5.4)
        -- Use D-Pad or tap edges of screen to steer!
        local segs = {}
        local dx, dy = 1, 0
        local fx, fy = 12, 8
        local tick = 0
        local score = 0
        local best = 0
        local dead = false

        local function spawnFood()
          fx = math.random(1, 18)
          fy = math.random(2, 18)
        end

        local function reset()
          segs = {{x = 9, y = 10}, {x = 8, y = 10}, {x = 7, y = 10}}
          dx, dy = 1, 0
          score = 0
          dead = false
          spawnFood()
        end

        function init()
          best = tonumber(store_get("best")) or 0
          reset()
          log("SNAKE // 99 loaded")
        end

        function update(dt)
          if dead then
            if btn(4) or touch_down() then reset() end
            return
          end

          if btn(0) and dx ~= 1 then dx, dy = -1, 0
          elseif btn(1) and dx ~= -1 then dx, dy = 1, 0
          elseif btn(2) and dy ~= 1 then dx, dy = 0, -1
          elseif btn(3) and dy ~= -1 then dx, dy = 0, 1
          elseif touch_down() then
            local tx, ty = touch_x() - 80, touch_y() - 80
            if math.abs(tx) > math.abs(ty) then
              if tx < 0 and dx ~= 1 then dx, dy = -1, 0
              elseif tx > 0 and dx ~= -1 then dx, dy = 1, 0 end
            else
              if ty < 0 and dy ~= 1 then dx, dy = 0, -1
              elseif ty > 0 and dy ~= -1 then dx, dy = 0, 1 end
            end
          end

          tick = tick + dt
          local interval = math.max(0.065, 0.14 - score * 0.002)
          if tick >= interval then
            tick = tick - interval
            local nx = segs[1].x + dx
            local ny = segs[1].y + dy
            if nx < 0 or nx > 19 or ny < 2 or ny > 19 then
              dead = true
              sfx(140, 0.25, 2, 0.3)
              return
            end
            for i = 1, #segs do
              if segs[i].x == nx and segs[i].y == ny then
                dead = true
                sfx(140, 0.25, 2, 0.3)
                return
              end
            end
            table.insert(segs, 1, {x = nx, y = ny})
            if nx == fx and ny == fy then
              score = score + 1
              if score > best then
                best = score
                store_set("best", tostring(best))
              end
              sfx(680, 0.06, 0, 0.25)
              spawnFood()
            else
              table.remove(segs)
            end
          end
        end

        function draw()
          cls(0)
          text("SNAKE:" .. score, 4, 4, 11)
          text("BEST:" .. best, 96, 4, 10)
          line(0, 15, 159, 15, 5)

          -- Food
          rectf(fx * 8 + 1, fy * 8 + 1, 6, 6, 8)

          -- Snake body
          for i = 1, #segs do
            local s = segs[i]
            rectf(s.x * 8 + 1, s.y * 8 + 1, 6, 6, i == 1 and 7 or 11)
          end

          if dead then
            rectf(22, 64, 116, 34, 0)
            rect(22, 64, 116, 34, 8)
            text("GAME OVER", 48, 72, 8)
            text("TAP OR [A] RETRY", 28, 84, 7)
          end
        end
        """,
        isBuiltIn: true
    )
}
