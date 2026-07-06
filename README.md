# Lights Fader

A Programming Board script that fades linked lights in when a detection zone
is occupied, and back out when it (and every other presence zone) is empty.

![Lights Fader install](images/screenshot.png)

## Features

- Auto-detects every linked `LightUnit`, `DetectionZoneUnit`, and shutdown
  `ManualSwitch` by class — no slot naming required.
- Smooth multi-step fade in/out (configurable steps and duration).
- Supports **suppression zones**: a zone whose in-game name contains a
  configurable tag (default `ndet`) dims the lights whenever it's occupied,
  even if a main presence zone is still occupied — but does *not* trigger
  shutdown. Only an empty **presence** zone does that.
- Clean shutdown pulse for use with an external power-latch circuit (see
  Wiring below).

## Export Parameters

| Parameter     | Type   | Default | Description                                             |
|---------------|--------|---------|----------------------------------------------------------|
| `Steps`       | number | `50`    | Number of fade steps, off to on.                         |
| `DimTime_s`   | number | `4`     | Fade duration in seconds, off to on.                      |
| `PollPeriod_s`| number | `1`     | How often to poll detection zones for presence.           |
| `NDetTag`     | string | `ndet`  | Substring (case-insensitive) marking a zone as suppression instead of presence. |
| `PulseTime_s` | number | `0.3`   | How long the shutdown switch stays activated.              |
| `R`, `G`, `B` | number | `2.4 / 2.2 / 2.0` | Target light color when fully on.                |
| `HideWidget`  | bool   | `true`  | Hides the PB's in-world widget icon.                       |

## Wiring

Link to the Programming Board, any slot:

- One or more `LightUnit`s — the lights that get faded.
- One or more `DetectionZoneUnit`s — presence zones. If you link more than
  one zone, name any **suppression** zone (e.g. a seat inside a room that
  should dim independently) with the `NDetTag` substring (default `ndet`)
  somewhere in its in-game name, e.g. `"Cockpit ndet"`. With only a single
  zone linked, naming is skipped entirely and it's always treated as
  presence.
- One `ManualSwitch` (recommended) for a clean shutdown pulse.

**Power note:** this PB does not control its own power directly, so it
can't simply be powered by the detection zone(s) — the instant presence
drops, the PB would lose power before it could run the fade-out. The
expected setup is a latch built from a counter:

1. A presence signal **increments** an external counter, which keeps this
   PB powered even after the signal itself stops (e.g. players briefly
   leaving the zone).
2. Once this script decides to shut down (lights fully faded out and no
   presence zone occupied), it activates the linked `ManualSwitch` for
   `PulseTime_s`.
3. Wire that switch to **decrement/reset the same counter back to 0**,
   cutting the PB's actual power.
4. Only after that pulse does the script call `unit.exit()` itself.

## Installation

1. Wire the elements above to a Programming Board (see Wiring).
2. Build (or use the prebuilt output in `out/release/`) and paste the
   resulting script/config into the Programming Board.
3. Power on. Boot prints a one-line summary of detected lights/zones/switch
   to help verify wiring.

## Development

This is a [DU-LuaC](https://github.com/wolfe-labs/DU-LuaC) project. Source
is in `src/lightsdimmer.lua`; `project.json` configures the build. Build
with the DU-LuaC CLI to regenerate `out/release/`.
