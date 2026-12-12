# Availability: getting the data out

Each player fills in **User › My availability › My week** (click or drag over the cells, then **Save**). The
grids travel through the guild like everything else; everyone sees the heat map in **Whole guild**.

## Getting the data (two ways)

**1. The button (easiest)**
1. User › My availability › **Export (JSON)**.
2. The text is already selected: **Ctrl+C**.
3. Paste it into a file `availability.json`, or straight into Claude.

**2. The saved variables file (automatic)**
After a `/reload` or a logout, everything your add-on received is written to:
`World of Warcraft\_forever_\WTF\Account\<YOUR ACCOUNT>\SavedVariables\AngryOwlNest.lua`
(`AngryOwlNestDB.export.json`: the full export). Claude Code can read this file directly.

## The format

```json
{ "format": "angry-owl-nest/export", "version": 1,
  "sections": { "availability": [ { "player": "Ana Costa", "characters": ["ana-costa", "ana-reroll"],
      "utc_offset_minutes": 60, "note": "not on even weeks",
      "week": { "mon": "000000000000000000002222", "...": "..." } } ] } }
```

The full format is in `contracts/export-1.schema.json`. **Settings › Export everything (JSON)** gives every section at once.

- Each day = 24 characters, from 0:00 to 23:00, **in server time** (grids saved before 0.9.0-dev100 or
  by older builds: the player's local time). `utc_offset_minutes` says which clock: always use it.
- `2` available, `1` if needed, `0` unavailable.
- `utc_offset_minutes` = the offset of that clock (the server's since D68; 60 = Paris in winter).
- One player = one grid, even with several characters.

## Asking Claude for a schedule

> Here is my guild's availability (JSON). Find the 3 best 3-hour slots per week for a 10-player raid,
> counting "if needed" as half, and tell me who is missing each time.
