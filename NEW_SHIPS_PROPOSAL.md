# New Ships Proposal — 5 New Player Ships

Date: 2026-12-09. Ben approved the names: all five display names stay **lowercase, no dashes**.
Status: **PROPOSAL ONLY — not yet in the game.** The sprite PNGs are ready below.
`data/ships.json` was deliberately **NOT edited** (the parallel balance/settings batch owns it),
and no code or smoke run was touched. To add these ships, append the JSON entries
below to `data/ships.json` and upload the PNGs with the other binary assets.

## Sprites (background removed to transparent, ~4px margin, native resolution)

| id | Display name | File | Size | Look |
|----|--------------|------|------|------|
| `nova` | nova | `assets/ships/nova/nova.png` | 1066×1157 | Purple twin-pronged striker, violet engine glow |
| `vega` | vega | `assets/ships/vega/vega.png` | 912×1568 | Cyan-white needle interceptor, pale blue flames |
| `lyra` | lyra | `assets/ships/lyra/lyra.png` | 1376×1198 | Red/orange dart, swept wings, orange flames |
| `astra` | astra | `assets/ships/astra/astra.png` | 1314×1239 | Green armoured gunship, bulky hull, green flames |
| `solis` | solis | `assets/ships/solis/solis.png` | 1680×1221 | Gold broad-winged flagship, golden flames |

All five are single ships, nose up, same neon top-down style as `aurora` — no text,
no watermark, no extra objects. Verified: corners fully transparent (alpha 0),
ships solid, transparent margin on all sides.

### Working-id mapping (generation names → final ids)

The sprites were first generated under working ids and renamed to the final ids:
`nova` (purple) kept its name; `comet` (cyan-white) → `vega`; `falcon` (red/orange) → `lyra`;
`titan` (green) → `astra`; `phoenix` (gold) → `solis`.

## Proposed `data/ships.json` entries

Stats use the existing 1–5 scale (Celestia, the current best, is firepower 5 / hull 4 /
speed 4 / fire_rate 4). The new ships trade off within that scale instead of
exceeding it, with `solis` maxing the scale as the 50,000-coin flagship.
No level gate on any of them — Celestia's level-50 gate is untouched.

```json
{"bonus_shield_charges": 0, "cost": 25000, "description": "Twin-pronged strike craft. Blistering speed, balanced guns.", "fire_rate": 4, "firepower": 5, "hull": 4, "id": "nova", "name": "nova", "special": "Nova Burst", "speed": 5, "unlock_text": "25000 coins", "unlocked": false},
{"bonus_shield_charges": 0, "cost": 30000, "description": "Needle-nosed interceptor. The fastest guns in the fleet.", "fire_rate": 5, "firepower": 5, "hull": 4, "id": "vega", "name": "vega", "special": "Star Lance", "speed": 5, "unlock_text": "30000 coins", "unlocked": false},
{"bonus_shield_charges": 0, "cost": 35000, "description": "Red dart interceptor. Heavy hits, steady handling.", "fire_rate": 4, "firepower": 5, "hull": 5, "id": "lyra", "name": "lyra", "special": "Crimson Dart", "speed": 4, "unlock_text": "35000 coins", "unlocked": false},
{"bonus_shield_charges": 1, "cost": 40000, "description": "Armoured gunship. Starts every run with an extra shield charge.", "fire_rate": 5, "firepower": 5, "hull": 5, "id": "astra", "name": "astra", "special": "Aegis Frame", "speed": 3, "unlock_text": "40000 coins", "unlocked": false},
{"bonus_shield_charges": 1, "cost": 50000, "description": "The golden flagship. The best of everything.", "fire_rate": 5, "firepower": 5, "hull": 5, "id": "solis", "name": "solis", "special": "Solar Crown", "speed": 5, "unlock_text": "50000 coins", "unlocked": false}
```

## Progression (for reference)

Current fleet: 0 / 5000 / 8000 / 12000 / 16000 / 20000 (Celestia, level-50 gate).
New fleet continues: 25000 nova → 30000 vega → 35000 lyra → 40000 astra → 50000 solis.
