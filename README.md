# DruidWatch

DruidWatch 1.4.225 provides per-character reminders for druids in World of Warcraft: Forever (Interface 16001).

- Select Bear, Cat, Moonkin, Travel or Aquatic Form separately for the open world, dungeons, raids and PvP. Override the selection in combat.
- Track Mark of the Wild or Gift of the Wild and optionally Thorns on yourself. Left-click a buff alert to dismiss it until the buff returns.
- Search settings, preview alerts and move or resize the animated warning icon.

## Installation

Copy the [DruidWatch](DruidWatch/) folder into your Forever client's Interface/AddOns directory. The file should be at Interface/AddOns/DruidWatch/DruidWatch.toc. Restart the client after first installation and open settings with `/dw`.

For local updates, run `.\Update-DruidWatch.ps1` from the repository root. Use `-AddOnsPath` for a custom AddOns directory or `-WhatIf` to preview changes. Reload the UI with `/reload`. The update verifies installed files with SHA-256.

Run **Check-DruidWatch.ps1** from the project root to verify Lua 5.1 syntax and version consistency. The check needs Node.js on PATH and uses the bundled luaparse 0.3.1 parser offline.

See the [user guide](DruidWatch/README.txt) for commands, defaults and alert priority.
