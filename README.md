# SystemCheckup

A password-protected Windows maintenance toolkit written in Batch and PowerShell. It puts 23 repair, diagnostic and cleanup tools behind one menu, creates a restore point before risky operations, and asks for confirmation before changing anything. No third-party software is required.

Developed and refined over five years. Current version: **v6.2.1**.

---

## Screenshots

**Permissions check**
![Permissions](screenshots/permissions.png)

**Startup summary**
![Startup Summary](screenshots/info.png)

**Main menu**
![Main Menu](screenshots/main_menu.png)

**First-run registration**
![Register](screenshots/register.png)

**Tool 00 - Quick Cleanup**
![Quick Cleanup](screenshots/tool_0.png)

**Tool 19 - Toggle Services**
![Toggle Services](screenshots/tool_19.png)

---

## Features

- **23 tools** for cleanup, repair, diagnostics, networking and performance
- **50-step junk cleanup** that reports how much disk space it freed
- **Restore point first** - tools 07, 11 and 14 create a restore point and stop if Windows can't create one
- **Confirmation before every change** - pressing Enter counts as "no", and destructive actions require typing `CONFIRM`
- **Reversible clean boot** - startup entries are backed up and scheduled tasks are disabled, not deleted, with an undo script
- **Password-protected access** - salted SHA-256 hashes, security-question recovery, and a 30-second lockout after 3 failed attempts
- **Startup summary** - free space on every drive, RAM, CPU load and last login
- **Activity log** - every tool run is timestamped in a log file on the Desktop
- **Admin menu** - create or delete restore points, view or clear the log, change the password
- **Auto-elevation** - relaunches itself as Administrator when needed

---

## Tools

| # | Tool | What it does |
|---|------|--------------|
| 00 | Quick Cleanup | 50-step junk cleanup plus Windows Disk Cleanup; reports the space freed |
| 01 | System File Checker | Runs `sfc /scannow` to repair protected system files |
| 02 | Network Reset | Resets the IP stack and Winsock, renews the IP address and flushes DNS (restart required) |
| 03 | Drive Integrity Check | Runs `chkdsk /F /R` on one or two drives, then restarts |
| 04 | Disk Cleanup | Empties the Temp folder and runs Windows Disk Cleanup |
| 05 | DISM Repair | Repairs the Windows image with `DISM /RestoreHealth`, then restarts |
| 06 | Restart to BIOS | Restarts straight into the UEFI firmware settings |
| 07 | Full Fix & Cleanup | Restore point, optional Explorer CPU fix, app updates, broken-shortcut scan, full cleanup, DISM, SFC, component cleanup and CHKDSK, then restarts |
| 08 | Battery & Energy Report | Generates the `powercfg` energy and battery reports on the Desktop |
| 09 | Explorer CPU Fix | Registry fix that turns off input-app and Dashboard preloading |
| 10 | Winget Upgrade | Silently upgrades all installed apps with `winget` |
| 11 | Full Diagnostic | Restore point, DNS flush, DISM, SFC, component cleanup and CHKDSK, then restarts |
| 12 | WiFi Passwords | Shows the saved password of a Wi-Fi network this PC has joined |
| 13 | Memory Diagnostic | Opens Windows Memory Diagnostic |
| 14 | Clean Boot | Backs up and removes startup entries, disables non-Microsoft scheduled tasks, and writes an undo script |
| 15 | System Info | Shows the Windows version and build, PC model, CPU, RAM and GPU |
| 16 | Internet Speed Test | Measures download speed, upload speed and ping; reports a failure instead of a made-up number |
| 17 | Windows Version | Opens the Windows version dialog |
| 18 | Reset Windows Update | Stops the update services, resets their cache folders and warns if a folder is still in use |
| 19 | Toggle Services | Turns DiagTrack, dmwappushservice and SysMain off, or back on |
| 20 | Clear Pending Restart Flag | Clears a stuck "restart required" queue - only if one exists, and only after `CONFIRM` |
| 21 | RAM Optimizer | Lowers the working-set floor of large processes, flushes DNS and resets Explorer's priority |
| 22 | Broken Shortcut Cleaner | Finds Desktop, Start Menu and Quick Launch shortcuts whose target no longer exists, and deletes them after confirmation |

---

## What Quick Cleanup removes

| Area | Covered |
|------|---------|
| Temp files | User, Windows, system-account and Store-app temp folders |
| Windows caches | Thumbnail, icon, font, internet and notification caches; Remote Desktop cache |
| Logs | Error reports, CBS, DISM, device-install, debug and servicing logs |
| Crash dumps | App crash dumps, minidumps, memory dumps and kernel reports older than 30 days |
| Windows Update | Delivery Optimization cache, update download cache, Installer patch cache |
| Graphics | DirectX, NVIDIA, AMD and Intel shader caches (rebuilt the next time a game starts) |
| Browsers | Cache for Chrome, Edge, Brave, Opera and Vivaldi (every profile) and Firefox |
| Apps | Teams, Discord, Slack, Spotify, Steam, Epic Games, VS Code, Office add-ins, Java and the NVIDIA app; OneDrive and Zoom logs |
| Leftovers | NVIDIA and AMD driver-installer folders; the Recycle Bin on every drive |

**Never touched:** browser history, cookies and saved passwords; documents and downloads; Office's OneDrive document cache; `ProgramData\Package Cache`; `Windows.old`; developer package caches (npm, pip, NuGet, Gradle).

---

## Requirements

- Windows 10 or Windows 11
- Windows PowerShell 5.1 (built into Windows 10 and 11)
- Administrator rights (the script offers to relaunch itself)
- System Protection turned on for the system drive - tools 07, 11 and 14 stop if they can't create a restore point
- `winget` for tools 07 and 10 (included with Windows 11)
- An internet connection for tools 07, 10 and 16

---

## Installation and Usage

1. Download the `.bat` file from the latest release.
2. Right-click it and choose **Run as administrator**, or let it relaunch itself.
3. On the first run, set a password and a security question.
4. After logging in, review the startup summary and press any key.
5. Type a tool number and press Enter. `7` and `07` both work.

Tools that run CHKDSK (03, 07 and 11) ask for a drive letter. Type `2` to check two drives.

| Where | Command | Action |
|-------|---------|--------|
| Login prompt | `help` | Show the command list |
| Login prompt | `reset_pass` | Reset the password with the security question |
| Login prompt | `exit` | Close the program |
| Main menu | `admin` | Open the admin menu |
| Main menu | `help` | Show the command list |
| Main menu | `back` | Return to the login screen |
| Main menu | `exit` | Close the program |

---

## Files It Creates

| File | Location |
|------|----------|
| Credentials (salted SHA-256 hashes, never the password itself) | `%APPDATA%\Microsoft\Windows\NlsData0414.bin` |
| Activity log | `SystemCheckup_Log.txt` on the Desktop |
| Energy and battery reports (tool 08) | Desktop |
| `CleanBoot_Backup` folder and `run.bat` (tool 14) | Desktop |
| `PendingRestart_backup.txt` (tool 20) | Desktop |

"Desktop" means the Desktop you actually see, including one that OneDrive redirects.

---

## Security Notes

- Passwords and security answers are stored only as salted SHA-256 hashes.
- Three failed attempts - wrong passwords or wrong security answers - lock the login for 30 seconds, even if the window is closed and reopened.
- The password keeps out casual users; it is not a security boundary. Anyone with administrator rights can delete the credentials file or edit the script.
- Avoid the `!` character in passwords and security answers.

---

## Version History

| Version | Highlights |
|---------|------------|
| v6.2.1 | Login fixes: a blank entry can no longer reuse the previous password or security answer, empty passwords are rejected, wrong security answers count toward the lockout, and the lockout now survives a restart. Cleanup expanded to 50 steps and made safer (it keeps Zoom chat keys, paused Steam downloads and pinned jump lists). Tool 07 creates its restore point first, tool 11 no longer deletes restore points, tool 14 became reversible, tool 20 now only clears a stuck restart queue, tool 02 no longer resets the firewall, and tools 15, 16 and 22 were fixed. DISM now runs before SFC, Enter defaults to "no", and Desktop files follow OneDrive redirection. |
| v6.1 | Added tool 22 (Broken Shortcut Cleaner). Cleanup expanded from 17 to 25 steps. Confirmation and warning screens added to all tools. Fixed the Disk Cleanup settings dialog order and the tool 13 exit bug. CPU fix moved into a shared subroutine. |
| v6.0 | Complete code overhaul: subroutine architecture, startup summary screen, admin menu, salted SHA-256 hashing, persistent lockout, timestamped log file, all `wmic` calls replaced with PowerShell, consistent console layout across all tools. |
| v5.0 | SHA-256 password hashing, security-question recovery, failed-attempt lockout, expanded network reset, and 9 new tools (System Info, Speed Test, Windows Version, Reset Windows Update, Registry Repair, RAM Optimizer, service disabler). |
| v3.4.7 | Automatic restart as Administrator, `timeout` instead of `ping` delays, restore point deletion command, Wi-Fi SSID error handling, Memory Diagnostic (13) and Clean Boot (14). |
| v3.4.5 | NVIDIA and app-specific cache paths in cleanup, dual-drive CHKDSK, Disk Cleanup settings prompt, improved menu input validation. |
| v3.3.1 | Initial release: SFC, DISM, CHKDSK, DNS flush, Disk Cleanup, BIOS restart, battery report, Explorer CPU fix, Winget upgrade and the full fix (tool 07). |

---

## Disclaimer

This tool performs low-level system operations, including file deletion, registry changes, service configuration and system restarts. **Use it at your own risk.**

By using SystemCheckup, you acknowledge and agree that:

- You are solely responsible for any outcome of running this script on your system
- The author provides no guarantee of fitness for any particular purpose or environment
- No liability is accepted for data loss, system instability or any other damage, direct or indirect, caused by the use or misuse of this tool
- Creating a **system restore point** before running repair or cleanup tools is strongly recommended (tools 07, 11 and 14 create one automatically)

This script is provided as-is, for personal and educational use.

---

## License

MIT License

Copyright (c) 2026 Lior Lazary

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
