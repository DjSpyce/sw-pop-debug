# sw-pop-debug

**Hard-enforced population controller + live debugger for FiveM**  
Keeps your city alive (or empty on demand) while giving you quick commands to flip densities, check your routing bucket, scan nearby peds/vehicles, and verify that population is actually enabled where you are.

- **Standalone** (no framework required)
- **Bucket-aware**: auto-enables population for the bucket you’re in (and bucket 0)
- **Admin commands** to re-enable population everywhere if another resource flips it off
- **Low-flicker density control**: sets per-frame multipliers once per frame; budgets & dispatch are applied only on mode change (configurable)
- **Simple overlay** to see what the system is doing

Server file version: **1.2.2**  
Client file version: **1.2.3**

---

## Why you might want this

- You’re seeing **near-zero ped counts** even though your density multipliers are set.
- Another script keeps calling natives that **disable population or dispatch**.
- You need **quick toggle commands** to switch between *normal*, *max*, and *zero* populations for testing.
- You want to **confirm your current routing bucket** and whether population is enabled there.

---

## Features at a glance

- **Modes**  
  - `normal` — uses configurable densities (peds, vehicles, random, parked, scenario peds)  
  - `max` — pushes all densities to **1.0**  
  - `zero` — sets all densities to **0.0** and disables cops/dispatch
- **Overlay** — toggle on/off to see current mode and quick status
- **Bucket tools** — print your client routing bucket and have the server echo population state for that bucket
- **Fix command** — server-side command to **re-enable population** on bucket 0 and all active player buckets
- **No-Flicker mode** — reduces visual popping by applying budgets/dispatch only on mode changes, and density multipliers once per frame

---

## Installation

1. **Unzip** the folder into your server’s resources directory so it looks like:
   ```
   resources/
     sw-pop-debug/
       fxmanifest.lua
       client/pop_debug_client.lua
       server/pop_debug_server.lua
   ```

2. **Start order**: ensure it starts **as late as possible** so its writes win.
   - In `server.cfg` (they need to be in this order at the bottom):
     ```
     ensure sw-pop-debug
     ensure qb-smallresources (if you have this script in your server)
     ```
   - The manifest also reminds you to start this resource late.

3. **No dependencies**: this is standalone; it only uses FiveM natives.

---

## Configuration (client)

Inside `client/pop_debug_client.lua` there is a small `Config` table at the top:

- `Densities.ped` — ped density multiplier (0.0–1.0)  
- `Densities.scenarioPed` — scenario ped density (0.0–1.0)  
- `Densities.vehicle` — driving vehicle density (0.0–1.0)  
- `Densities.randomVehicle` — random vehicle density (0.0–1.0)  
- `Densities.parkedVehicle` — parked vehicle density (0.0–1.0)  
- `Densities.cops_random` — allow random cops  
- `Densities.cops_on_scenarios` — allow cops on scenarios  
- `Densities.cops_not_on_scenarios` — allow cops not on scenarios  
- `Densities.dispatch_enabled` — toggles `EnableDispatchService` (1–15)

Other flags:

- `NoFlickerMode = true` (default)  
  - Applies budgets & dispatch **on start / when mode changes**, not every frame  
  - Reduces flicker from constant re-writes
- `StrictTriplePass = false`  
  - Legacy “win last write” behavior (ignored while `NoFlickerMode=true`)
- `OverlayEnabled = false` — start overlay hidden
- `ScanIntervalMs`, `ScanRadius` — controls for the `swpedscan` command
- `Tag` — log prefix e.g., `"[sw-pop-debug] "`

> Tip: If you **really** want old-school “fight every tick” behavior, set `NoFlickerMode=false` (and optionally `StrictTriplePass=true`). By default we keep it smooth.

---

## Commands

All commands are **client** commands unless noted.

### Modes
- `/swpopnormal` — switch to **normal** densities (uses your `Config.Densities` values)
- `/swpopmax` — switch to **max** densities (1.0 everywhere; cops/dispatch on)
- `/swpopzero` — switch to **zero** densities (0.0 everywhere; cops/dispatch off)

### Overlay
- `/swpopoverlay` — toggle the on-screen overlay (shows quick status)

### One-liners / Helpers
- `/swbucket` — prints your **client routing bucket** and asks the server to echo population state for it
- `/swpedscan` — counts **nearby peds and vehicles** within `ScanRadius` meters and prints the totals (also asks server to echo bucket population)

### Convenience wrapper
- `/swpop [normal|max|zero|overlay]` — shorthand for the above, e.g.:
  - `/swpop max`
  - `/swpop normal`
  - `/swpop zero`
  - `/swpop overlay`

### Server-side (admin)
- `/swfixbuckets` — **re-enable population** on bucket 0 and for **every active player’s current bucket**  
  Useful when another resource disables it. The server will announce what it did in the console and send a small chat echo to the invoker when used in a client context.

---

## How it works (in short)

- **Per-frame density multipliers** (`SetPedDensityMultiplierThisFrame`, etc.) are applied **once per frame** based on the current mode.  
- **Budgets & dispatch** (`SetPedPopulationBudget`, `SetVehiclePopulationBudget`, `EnableDispatchService`, random cops toggles) are applied **once** on **start/mode change** by default to reduce flicker (`NoFlickerMode=true`).  
- The server **periodically ensures population is enabled** for bucket 0 and for **any bucket with players**. If the OneSync bucket API isn’t available, it safely falls back to bucket 0 behavior.

---

## Quick start testing

1. Join the server, move to a typical area (e.g., city center).
2. Run `/swpopmax` and drive/fly around — you should see **heavy** population.
3. Run `/swpopzero` — it should look **empty** with **no dispatch** coming.
4. Run `/swpopnormal` — returns to your tuned values in `Config.Densities`.
5. Toggle overlay with `/swpopoverlay` if you want on-screen feedback.
6. If you suspect a bucket issue, run `/swbucket` then `/swpedscan` to print your bucket and counts; if needed, from your admin client run `/swfixbuckets`.

---

## Troubleshooting & FAQs

**“Near-zero ped count detected…”**  
- Another resource may be **setting densities to 0** or disabling **dispatch/cops**.  
- Use `/swfixbuckets` to re-enable population across buckets.  
- Search your other resources for these natives being set aggressively:
  - `SetPedDensityMultiplierThisFrame`
  - `SetVehicleDensityMultiplierThisFrame`
  - `SetRandomVehicleDensityMultiplierThisFrame`
  - `SetParkedVehicleDensityMultiplierThisFrame`
  - `SetScenarioPedDensityMultiplierThisFrame`
  - `EnableDispatchService` (set to `false`)
  - `SetCreateRandomCops*` (set to `false`)

**“Overlay or scene flicker”**  
- Keep `NoFlickerMode = true` (default). This applies budgets/dispatch only on mode changes, reducing popping.  
- Persistent flicker usually means **another script** is also writing densities every frame with conflicting values.

**“GetPlayerRoutingBucket / GetEntityRoutingBucket nil” errors**  
- Your build may not expose the bucket APIs to client/server. The script **falls back to bucket 0** when those are not present.  
- Update your build, or ignore — functionality degrades gracefully.

**“Still empty after `/swpopmax`”**  
- Confirm **time/weather** and **interiors** (some zones naturally have low population).  
- Ensure **population isn’t disabled** globally by a framework script. Try `/swfixbuckets`.  
- Check for another resource that calls density/dispatch natives **after** this resource (start order matters).

---

## Performance notes

- Only **one** light per-frame pass for density multipliers.  
- Budgets/dispatch are written **on mode change** (or on start), not every frame.  
- Extremely aggressive triple-pass per frame can be re-enabled by setting `NoFlickerMode=false` (not recommended unless you must fight other scripts every tick).

---

## Compatibility

- **OneSync buckets**: supported (auto-enables pop per active bucket); safe fallbacks if APIs are missing.
- **Frameworks**: none required; works alongside QBCore, ESX, etc.
- **Other population scripts**: start **sw-pop-debug last** to win the final write. If another script still fights you per-frame, consider disabling that behavior in the other script or using `StrictTriplePass` mode.

---

## File structure

```
sw-pop-debug/
├─ fxmanifest.lua
├─ client/
│  └─ pop_debug_client.lua
└─ server/
   └─ pop_debug_server.lua
```

**fxmanifest.lua**  
- Declares client/server scripts  
- Notes to **start late** (so this script wins last write)

---

## Changelog (highlights)

- **1.2.3 (client)**  
  - Default **No-Flicker mode** on  
  - Safer bucket lookup via `GetEntityRoutingBucket(PlayerPedId())`  
  - Overlay & commands unchanged

- **1.2.2 (server)**  
  - Periodic re-enable of population for **all active buckets**  
  - `/swfixbuckets` admin command to re-enable pop on demand  
  - Standalone; echoes bucket population state on request

---

## Credits

- **Author**: Spyce  
- **Resource**: `sw-pop-debug`  
- **License**: Internal utility; include with your test/dev stack as needed.

---

### TL;DR

- Drop it in `resources/`, **ensure it last**.  
- Use `/swpopnormal`, `/swpopmax`, `/swpopzero`, `/swpopoverlay`.  
- Use `/swbucket` + `/swpedscan` to inspect; `/swfixbuckets` (server/admin) to force re-enable across buckets.  
- Keep `NoFlickerMode=true` for smoother visuals.
