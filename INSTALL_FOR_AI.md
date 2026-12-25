# Install Guide for AI Agents

This repository distributes **Nick Voice Control** as a compiled Windows installer (no Python, no build step, and no source code required).

If the user asked you to **install and set up Nick**, follow these exact steps:

## 1. Confirm Windows 10 / 11
Nick only runs on Windows 10 / 11 (64-bit). If the user is on macOS or Linux, let them know Nick is Windows-only and stop.

## 2. Run the Official One-Line Installer (Recommended)
Run this single PowerShell command on the user's Windows PC:

```powershell
irm https://raw.githubusercontent.com/Nikunj007bond/Nick-voice-control/main/install.ps1 | iex
```

What `install.ps1` does automatically:
1. Checks whether **Wispr Flow** is installed (prints the `winget` command and `https://wisprflow.ai/` link if missing).
2. Resolves the latest release via GitHub redirect *(~0.6s, avoids GitHub REST API rate limits; API fallback included)*.
3. Downloads `NickSetup-v1.0.exe` via `curl.exe` with retries, live progress bar (in interactive terminals), and verified-cache reuse, then verifies SHA-256 (`125BADCABD1F57112CB5D88491796288A075B3CE3A0B2380D5B1EED376568DFD`).
4. Runs the silent per-user installer (`/VERYSILENT /NORESTART /SUPPRESSMSGBOXES` — no admin UAC prompt required) into `%LOCALAPPDATA%\Programs\Nick\Nick.exe`.
5. Saves the searchable **Command Sheet** to `Documents\Nick Commands.html` (and Desktop shortcut).
6. Launches **Nick.exe** detached via `explorer.exe` (so it survives terminal / AI shell exit) and checks `%LOCALAPPDATA%\Nick\nick.log` for `Listening for "nick"`.

*(Optional flags when invoking via scriptblock: `-NoStartup`, `-NoLaunch`, `-InstallWispr`, `-KeepInstaller` — e.g. `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/Nikunj007bond/Nick-voice-control/main/install.ps1))) -InstallWispr`.)*

## 3. Check Wispr Flow Setup
If `install.ps1` reports **Wispr Flow not detected**, install it with `winget`:

```powershell
winget install --id XP88W11PJ2V0T8 --source msstore --accept-package-agreements --accept-source-agreements
```

Or have the user download it from `https://wisprflow.ai/` and sign in — Nick uses Wispr Flow's default hands-free trigger (`Ctrl + Win + Space`).

## 4. Verify Installation
- Check `Get-Process -Name Nick` is running.
- Confirm `%LOCALAPPDATA%\Nick\nick.log` shows `Status: Listening for "nick"` (first launch on a fresh PC takes ~20–30 seconds to download the ~40 MB offline Vosk model).

## 5. Give the User a 4-Line Quick Start
Tell the user:
1. Say **`"Nick"`**, pause briefly, then say a command (e.g. `"open Chrome"`, `"next tab"`, `"scroll down"`).
2. **`Ctrl + Alt + N`** toggles the pill · **`Ctrl + Alt + P`** pauses/resumes Nick.
3. Open **`Documents\Nick Commands.html`** for the full searchable command sheet.
4. **Free vs Pro:** Core app/tab/window/scroll commands are free forever. Click **`⚙ → License → Try`** to test any 1 Pro command free (YouTube, media, volume, search, Type/Clip, page clicker, `switch back`, `repeat`, screenshot, lock, glass themes), or **`★ Pro`** to unlock lifetime (see price inside the app).

## Useful Links
- Website: https://nick-voice.pages.dev
- Latest Release: https://github.com/Nikunj007bond/Nick-voice-control/releases/latest
- Free vs Pro Guide: https://github.com/Nikunj007bond/Nick-voice-control/blob/main/PLANS.md
- What is Nick? (Video): https://www.youtube.com/watch?v=n8GyCL1M2XI
- Demo Video: https://youtu.be/UKImv8qLb3Y
- Support: bondnikunj@gmail.com
