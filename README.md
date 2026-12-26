# iOS LiveContainer Retro & Fantasy OS Suite

Two self-contained, single-binary iOS sideloading apps built specifically for **LiveContainer** on iOS (tested with iPhone 12 Pro Max / A14 + LiDAR in mind, iOS 16–27). Zero App Extensions required.

---

## 1. `TimeMachine99/` — 1999 Internet Time Machine

Boot into **three switchable retro operating system shells** and browse the real archived web as it looked from **1996 to 2009**:

* **3 Switchable OS Shells:**
  * **Windows 98** — Teal desktop, 3D beveled floating/maximizable windows, classic Start Menu, live Taskbar & clock.
  * **Mac OS 9 Platinum** — Pinstripe menu bar, Apple Menu, right-aligned Finder icons, striped titlebars with real **WindowShade** collapse, and bottom Control Strip.
  * **iPhone OS 1 (2007)** — Working **Slide-to-Unlock** lock screen, glossy reflective SpringBoard icons, metallic dock, and yellow legal-pad Notes.
* **Real Wayback Machine + Gopher + Gemini Browser:**
  * Resolves URLs via the **Internet Archive CDX API** to the nearest snapshot for your selected year (toolbar-free `if_` replay mode) while keeping authentic historical URLs in the address bar.
  * Native **Gopher (`gopher://`)** and **Gemini (`gemini://` TLS)** protocol clients built on `Network.framework`.
  * Real procedurally synthesized **56k V.90 dial-up handshake** audio (`AVAudioEngine`) + retro OS clicks/chimes + optional CRT scanlines.
* **Working Built-In Retro Apps:** Minesweeper, MS Paint (with PNG save), Notepad/SimpleText/Notes, mIRC (connects to real TLS/TCP IRC or built-in offline `#1999-cafe` 1999 bot room), Calculator, and Time Dial Control Panel.
* **JIT Requirement:** **None** (runs natively JIT-less in LiveContainer; `WKWebView` gets Apple's built-in WebKit JIT automatically).

---

## 2. `CyberdeckOS/` — Programmable Cyberdeck & Fantasy OS

A self-contained retro-futuristic pocket computer supporting **both Lua 5.4 and JavaScript (`JavaScriptCore`)** cartridges on a **160×160 Metal CRT / Casio LCD** display:

* **Dual Scripting Engines + Automatic JIT Detection:**
  * **Lua 5.4.7** (compiled natively with `-DLUA_USE_IOS` + per-frame instruction watchdog so infinite loops never freeze the app) — runs smoothly at 60 fps completely JIT-less.
  * **JavaScriptCore (`JSContext`)** — runs cleanly JIT-less via Apple's LLInt interpreter and automatically accelerates when launched via **LiveContainer + StikDebug ("Launch with JIT")**, detected live via Darwin `csops` (`CS_DEBUGGED = 0x10000000`).
* **7 Playable Built-In Applets (Lua & JS):**
  1. `STARFIELD // 3D` (Lua) — 60 fps 3D warp starfield + touch steering + turbo warp.
  2. `CYBER PET` (Lua) — Persistent pixel Tamagotchi with custom sprites & stats.
  3. `NEON BREAKOUT` (JS) — Arcade brick breaker with particles & high scores.
  4. `LIDAR SONAR` (Lua) — Live **iPhone 12 Pro Max LiDAR** 16×12 depth map + real Magnetometer EMF & tilt horizon.
  5. `PLASMA BENCH` (JS) — Demoscene plasma + live FPS / JIT benchmark.
  6. `POCKET SYNTH` (Lua) — 4-track 8-step chiptune groovebox (`AVAudioSourceNode` 8-voice polyphonic synth).
  7. `SNAKE // 99` (Lua) — Classic arcade snake with D-Pad & persistent high score.
* **Built-In Creator Tools:**
  * **On-Device Code IDE** (with quick-insert snippet bar & built-in API Reference).
  * **16×16 Pixel Sprite Studio** (with mirror drawing & 1-tap Lua/JS `spr()` copy).
  * **Hardware & LiDAR Lab** (live ARKit depth heatmap, EMF, barometer, JIT diagnostics, StikDebug launcher).
  * **Built-In Wi-Fi Web IDE** (`http://<iphone-ip>:8080/`) so you can code Lua/JS cartridges from a desktop browser and push straight into LiveContainer.
  * **4 Switchable Chassis Themes:** Amber CRT, Phosphor Green, Casio Pocket LCD (custom Metal LCD pixel-matrix shader), and Neon Deck.

---

## Building Unsigned `.ipa` Files for LiveContainer

### Option A: GitHub Actions (No Mac Required)
1. Push this repository to GitHub.
2. Open the **Actions** tab → **Build Unsigned IPAs for LiveContainer** → **Run workflow** (or let it trigger automatically on push to `main`).
3. Download `TimeMachine99-Unsigned-IPA` and `CyberdeckOS-Unsigned-IPA` from the workflow artifacts.
4. Import both `.ipa` files directly into **LiveContainer** on your iPhone.
5. *(Optional for CyberdeckOS)*: In LiveContainer, toggle **Launch with JIT** (using StikDebug + LocalDevVPN) to see `[JIT:ON]` light up and boost JavaScriptCore benchmarks like `PLASMA BENCH`. Both apps work great JIT-less too!

### Option B: Local Mac with Xcode
```bash
brew install xcodegen

# Build TimeMachine99
cd TimeMachine99 && xcodegen generate && open TimeMachine99.xcodeproj

# Build CyberdeckOS
cd ../CyberdeckOS && xcodegen generate && open CyberdeckOS.xcodeproj
```
