# FingerPencil

A macOS menu bar app that turns your MacBook trackpad into an absolute drawing tablet. Your finger position on the trackpad maps 1:1 to a position on screen — like a Wacom tablet, but with your finger.

## How it works

- Touch the trackpad → cursor teleports to the corresponding absolute screen position
- The stroke follows your finger in real time
- Lift your finger → stroke ends
- Toggle on/off via menu bar or global hotkey **⌘⇧D**

## Requirements

- macOS 13 or later
- Xcode command line tools (`xcode-select --install`)
- An Apple Developer certificate in Keychain (for stable Accessibility trust — see below)

## Installation

```bash
git clone https://github.com/RafayelKh/finger-pencil-macOS.git
cd finger-pencil-macOS
make run
```

## First-time Accessibility setup

FingerPencil needs Accessibility permission to simulate drawing strokes.

**Step 1 — Create a local signing certificate (one-time)**

This keeps the Accessibility grant from resetting on every rebuild.

1. Open **Keychain Access**
2. Menu: **Keychain Access → Certificate Assistant → Create a Certificate…**
3. Set:
   - Name: `FingerPencilDev`
   - Identity Type: **Self Signed Root**
   - Certificate Type: **Code Signing**
4. Click **Create**

> Skip this step if you already have an Apple Development certificate — the Makefile will find it automatically.

**Step 2 — Grant Accessibility**

```bash
make grant
```

This resets any stale permission entry, relaunches the app, and opens **System Settings → Privacy & Security → Accessibility**. Toggle **FingerPencil** ON.

That's it. The permission persists across all future launches and rebuilds.

## Usage

| Action | Result |
|---|---|
| **⌘⇧D** | Toggle FingerPencil on/off |
| Menu bar icon click | Open menu (Toggle / Warp test / Status / Quit) |
| Finger on trackpad (enabled) | Cursor jumps to absolute position + draws |
| Lift finger | Stroke ends |

## Makefile targets

| Command | Description |
|---|---|
| `make run` | Build, sign, and launch |
| `make grant` | Reset Accessibility + relaunch (run after each code change) |
| `make clean` | Remove build artifacts and app bundle |

## Re-granting after a code change

Every time the binary is rebuilt, macOS revokes the Accessibility grant. Just run:

```bash
make grant
```

Toggle the switch in System Settings → done.

## Project structure

```
Sources/FingerPencil/
├── main.swift          # Entry point, hides app from Dock
├── AppDelegate.swift   # Menu bar, toggle, Accessibility check
├── TouchManager.swift  # MultitouchSupport bridge + cursor/event logic
└── HotKeyManager.swift # Global ⌘⇧D hotkey via Carbon
```
