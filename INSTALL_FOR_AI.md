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
1. Checks whether **Wispr Flow** is installed (warns with `https://wisprflow.ai/` if missing).
2. Fetches the latest `NickSetup-*.exe` from `https://api.github.com/repos/Nikunj007bond/Nick-voice-control/releases/latest`.
3. Verifies the SHA-256 checksum for `NickSetup-v1.0.exe` (`125BADCABD1F57112CB5D88491796288A075B3CE3A0B2380D5B1EED376568DFD`).
4. Runs the silent per-user installer (`/VERYSILENT /NORESTART /SUPPRESSMSGBOXES` — no admin UAC prompt required) into `%LOCALAPPDATA%\Programs\Nick\Nick.exe`.
5. Saves the searchable **Command Sheet** to `Documents\Nick Commands.html` (and Desktop shortcut).
6. Launches **Nick.exe** (first launch automatically downloads the ~40 MB offline Vosk wake-word model into `%LOCALAPPDATA%\Nick\models\`).

*(Pass `-NoStartup` if the user doesn't want Nick to start with Windows, or download `NickSetup-v1.0.exe` directly from `https://github.com/Nikunj007bond/Nick-voice-control/releases/latest`.)*

## 3. Check Wispr Flow Setup
If `install.ps1` reports **Wispr Flow not detected**, tell the user to install it from `https://wisprflow.ai/` and sign in — Nick uses Wispr Flow's default hands-free trigger (`Ctrl + Win + Space`).

## 4. Verify Installation
- Check `Get-Process -Name Nick` is running *(if your agent shell kills child processes on exit, re-launch with `explorer.exe "$env:LOCALAPPDATA\Programs\Nick\Nick.exe"`)*.
- Confirm `%LOCALAPPDATA%\Nick\nick.log` exists and shows `Status: Listening for "nick"` (first launch takes ~20–30 seconds to download the offline Vosk model).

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
