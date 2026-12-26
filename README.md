# Scripts

PowerShell and Bash scripts for Microsoft 365, Exchange, Entra ID, Azure, Azure Virtual Desktop,
Intune and Windows administration, plus a few home server backup jobs.

| Folder | What's in it |
|---|---|
| `Powershell/365 and Exchange` | Mailboxes, groups, user names and Exchange URLs |
| `Powershell/Azure and Entra` | Disk uploads, app secret expiry report |
| `Powershell/AVD` | FSLogix, storage and agent setup for session hosts |
| `Powershell/Intune` | Device settings, drive mapping, app install and detection |
| `Powershell` | DFS, DNS, printers, time zone and Teams |
| `Bash` | rclone and rsync backups, CrowdStrike install on macOS |

## Before you run anything

These scripts were written for specific jobs over several years. Read a script and try it on a test
system first. The ones with built-in help (`Get-Help .\script.ps1 -Full`) take parameters, and
`-WhatIf` shows what they would change. Many of the others have placeholder values to replace and
change settings without asking, and a few still use modules Microsoft has retired (MSOnline).

## Credits

- `ConfigureExchangeURLs.ps1` by Paul Cunningham, MIT license (in the file).
- `OneDrive-AutoMapper.ps1` by Michael Mardahl, MIT license (stated in the file).
