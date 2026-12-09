# Hardened Bosses Proposal — 5 Milestone Bosses

Date: 2026-12-09. Ben's idea, approved on the evening voice call: keep the 7 regular
bosses exactly the same, and add an EXTRA hardened boss at every 5-level milestone
(waves 5, 10, 15, 20, 25, ...), a different, tougher boss appearing at the last wave
of each 5-level set. Ben asked Ruhi to generate them (not supply them himself),
based on the existing boss designs but different, more powerful, nice-looking.

Status: **PROPOSAL ONLY — 4 of 5 sprites ready, NOT yet in the game.** `data/enemies.json`,
`scripts/systems/spawner.gd` and `scripts/enemies/enemy_config.gd` were deliberately
**NOT edited** (the parallel batch-5 agent owns those files), and no smoke run was done.
All numbers below are PROPOSED, not decided — the wiring step must re-scale them
against batch 5's boss time-to-kill rebalance before they go in.

## Sprites (background removed to transparent, ~4px+ margin, native resolution)

All five are single large capital ships, nose DOWN toward the bottom of the frame,
same neon top-down style as `omega` (the style reference), symmetrical, no text,
no watermark, no extra objects. Verified: corners fully transparent (alpha 0),
ships solid, transparent margin on all sides, prow pointing down.

| id | Proposed name | Milestone wave | File | Size | Look |
|----|---------------|----------------|------|------|------|
| `sentinel` | SENTINEL | 5 | `assets/enemies/bosses/sentinel.png` | 2213×998 | Dark steel-and-crimson fortress ship, heavy armour plates, glowing red core |
| `juggernaut` | JUGGERNAUT | 10 | `assets/enemies/bosses/juggernaut.png` | 2342×972 | Massive gunmetal-and-orange siege ship, huge forward cannons, orange glow |
| `leviathan` | LEVIATHAN | 15 | `assets/enemies/bosses/leviathan.png` | 1570×978 | Deep-sea dark teal-and-violet serpentine ship, sweeping fins, violet glow |
| `behemoth` | BEHEMOTH | 20 | `assets/enemies/bosses/behemoth.png` | 1942×1016 | Brutal dark green-and-magma warship, jagged spiked hull, molten orange cracks |
| `dreadnought` | DREADNOUGHT | 25 | `assets/enemies/bosses/dreadnought.png` | 1967×1024 | Black-and-gold dreadnought, ornate crown-like prow, glowing golden core, the most imposing of the five |

**Dreadnought is now generated** (2026-12-09 ~21:45, follow-up generation after the 4-per-response cap): black-and-gold, crown prow, golden core, prow down, background removed to transparent with 8–12px margins on all sides, corners alpha 0. All five hardened-boss sprites are complete.

## Proposed boss defs (shape matches the existing `data/enemies.json` boss entries)

Existing bosses for scale (live file, 2026-12-09): Classic wave 4 HP 120 / 1000,
Overlord wave 7 HP 160 / 1500, Destroyer wave 10 HP 200 / 2000, Void Lord wave 13
HP 240 / 2500, Ravager wave 16 HP 280 / 3000, Eclipse wave 19 HP 320 / 3500,
Omega wave 22 HP 400 / 5000. Hardened bosses scale ABOVE Omega and rise with the
milestones. Attack patterns below are placeholders in the classic shape (radial
bursts, then radial + aimed spread below half health) — the wiring step should
tune them per boss and re-check HP against batch 5's 2–3 minute boss TTK math;
do not treat these HP numbers as final.

```json
{"base_hp": 500, "burst_count": 16, "burst_interval": 2.4, "burst_interval_p2": 1.7, "burst_speed": 250, "display_name": "SENTINEL", "id": "sentinel", "name": "Sentinel", "phases": [{"attacks": ["radial"], "description": "Phase 1: 16-bullet radial bursts every 2.4 s.", "threshold": 1.0}, {"attacks": ["radial", "aimed_spread"], "description": "Phase 2 (below 50% health): bursts every 1.7 s plus a 5-missile aimed spread every 2.2 s.", "threshold": 0.5}], "score": 6000, "special": "Hardened milestone boss — wave 5. Heavy armour, red core, radial bursts that quicken below half health.", "spread_count": 5, "spread_interval": 2.2, "spread_speed": 280, "sprite": "res://assets/enemies/bosses/sentinel.png", "strategy": "Keep moving sideways through the gaps in each radial burst, and hit it between volleys. No scripted weakness — sustained fire wins.", "telegraph": 0.5, "wave": 5}
{"base_hp": 650, "burst_count": 18, "burst_interval": 2.4, "burst_interval_p2": 1.7, "burst_speed": 250, "display_name": "JUGGERNAUT", "id": "juggernaut", "name": "Juggernaut", "phases": [{"attacks": ["radial"], "description": "Phase 1: 18-bullet radial bursts every 2.4 s.", "threshold": 1.0}, {"attacks": ["radial", "aimed_spread"], "description": "Phase 2 (below 50% health): bursts every 1.7 s plus a 5-missile aimed spread every 2.2 s.", "threshold": 0.5}], "score": 8000, "special": "Hardened milestone boss — wave 10. Siege cannons, orange core, heavier bursts than any regular boss.", "spread_count": 5, "spread_interval": 2.2, "spread_speed": 280, "sprite": "res://assets/enemies/bosses/juggernaut.png", "strategy": "Keep moving sideways through the gaps in each radial burst, and hit it between volleys. No scripted weakness — sustained fire wins.", "telegraph": 0.5, "wave": 10}
{"base_hp": 800, "burst_count": 18, "burst_interval": 2.2, "burst_interval_p2": 1.6, "burst_speed": 260, "display_name": "LEVIATHAN", "id": "leviathan", "name": "Leviathan", "phases": [{"attacks": ["radial"], "description": "Phase 1: 18-bullet radial bursts every 2.2 s.", "threshold": 1.0}, {"attacks": ["radial", "aimed_spread"], "description": "Phase 2 (below 50% health): bursts every 1.6 s plus a 5-missile aimed spread every 2.0 s.", "threshold": 0.5}], "score": 10000, "special": "Hardened milestone boss — wave 15. Serpentine fins, violet core, faster bursts than the regular bosses.", "spread_count": 5, "spread_interval": 2.0, "spread_speed": 290, "sprite": "res://assets/enemies/bosses/leviathan.png", "strategy": "Keep moving sideways through the gaps in each radial burst, and hit it between volleys. No scripted weakness — sustained fire wins.", "telegraph": 0.5, "wave": 15}
{"base_hp": 1000, "burst_count": 20, "burst_interval": 2.2, "burst_interval_p2": 1.6, "burst_speed": 260, "display_name": "BEHEMOTH", "id": "behemoth", "name": "Behemoth", "phases": [{"attacks": ["radial"], "description": "Phase 1: 20-bullet radial bursts every 2.2 s.", "threshold": 1.0}, {"attacks": ["radial", "aimed_spread"], "description": "Phase 2 (below 50% health): bursts every 1.6 s plus a 6-missile aimed spread every 2.0 s.", "threshold": 0.5}], "score": 12000, "special": "Hardened milestone boss — wave 20. Spiked magma hull, molten core, the densest bursts yet.", "spread_count": 6, "spread_interval": 2.0, "spread_speed": 290, "sprite": "res://assets/enemies/bosses/behemoth.png", "strategy": "Keep moving sideways through the gaps in each radial burst, and hit it between volleys. No scripted weakness — sustained fire wins.", "telegraph": 0.5, "wave": 20}
{"base_hp": 1300, "burst_count": 20, "burst_interval": 2.0, "burst_interval_p2": 1.5, "burst_speed": 270, "display_name": "DREADNOUGHT", "id": "dreadnought", "name": "Dreadnought", "phases": [{"attacks": ["radial"], "description": "Phase 1: 20-bullet radial bursts every 2.0 s.", "threshold": 1.0}, {"attacks": ["radial", "aimed_spread"], "description": "Phase 2 (below 50% health): bursts every 1.5 s plus a 6-missile aimed spread every 1.8 s.", "threshold": 0.5}], "score": 15000, "special": "Hardened milestone boss — wave 25. The ultimate dreadnought, black and gold, the toughest fight in the game.", "spread_count": 6, "spread_interval": 1.8, "spread_speed": 300, "sprite": "res://assets/enemies/bosses/dreadnought.png", "strategy": "Keep moving sideways through the gaps in each radial burst, and hit it between volleys. No scripted weakness — sustained fire wins.", "telegraph": 0.5, "wave": 25}
```

## How they slot in (proposed, not decided)

- Regular bosses stay unchanged: Classic 4, Overlord 7, Destroyer 10, Void Lord 13,
  Ravager 16, Eclipse 19, Omega 22, then cycling tougher (Classic again at 25).
- Hardened bosses are EXTRA encounters on milestone waves 5, 10, 15, 20, 25:
  - Waves 5, 15, 20 are currently regular waves (no boss), so the hardened boss is
    that wave's boss — the wave becomes a boss wave, or the boss appears at the
    end of the wave after the regular enemies are cleared (wiring decision).
  - Waves 10 and 25 already have a regular boss (Destroyer at 10; Classic again
    at 25), so the hardened boss appears as an ADDITIONAL boss on that wave —
    after the regular boss is defeated is the natural reading of Ben's "extra
    hardened boss" — not a replacement.
- The spawner will need a milestone check (wave % 5 == 0) separate from the
  regular boss-wave check (first boss wave 4, then every 3rd). Hardened bosses
  must NOT join the regular `get_boss_order()` cycle — they are tied to their
  milestone wave only, and should repeat (tougher, like the regular cycle) if
  the player passes wave 25 and the milestones come around again (waves 30, 35,
  40, ... — wiring decision; Ben's pattern is "every five level after every
  five level").
- Boss HP note: batch 5 is rebalancing regular boss HP for a 2–3 minute
  time-to-kill at expected player power. Hardened-boss HP above must be
  re-derived from the same TTK math at wiring time — a hardened boss should
  take at least as long as the regular boss of its wave, and longer at the
  higher milestones.
- The Enemy Database should list the hardened bosses with their milestone waves
  once wired (same "first appearance" treatment as the regular bosses).
- These 5 finished PNGs are new binary assets in the working tree — they cannot
  go through push-files and will need the browser binary-upload route for
  GitHub, like the earlier art batches.
