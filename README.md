# UNFORGOTTEN

A 2D pixel-art **1v1 adaptive boss-rush action platformer** built in **Godot 4.7**, pitting an agile Knight against the **AW - Lich King**—a boss that remembers how you fight across rounds and adapts mid-battle.

---

## Core Mechanics

- **Responsive Knight Combat (`player.gd`):**
  - 3-hit melee combo (`attack_1`, `attack_2`, `attack_3`), aerial slashes (`jump_attack`), and an armored diving slam (`down_slam`) with an expanding ground shockwave.
  - Tight platformer controls featuring coyote time (`0.1s`), jump buffering (`0.1s`), variable jump height, one-way platform drop-through, roll i-frames, and timed parry-into-Riposte critical strikes.
- **Attack Feint & Bait System:**
  - Cancel early attack startup frames into `Roll` or `Parry`.
  - If the Lich King initiates an evade or counter-strike in response to your windup, feinting triggers a **`BAITED!`** recovery window where your next hit deals `1.5x` critical punish damage with hitstop and camera shake.
- **Cross-Round Adaptive AI (`scripts/BossMemory.gd`):**
  - Persists round history, move frequencies, and Markov transition predictions in `user://boss_memory.json`.
  - **Strict Dodge Learning:** The Lich King only uses `TeleportOut` -> `TeleportIn` dodges against moves overused in prior rounds (or mid-fight shifts), chaining into `StaffSweep` or `SummonCircle` punishes—forcing you to rotate your moveset.
- **Phase 2 Adaptation Shift (< 50% HP):**
  - Transitions the Lich King from the **Blood** palette to the **Soul** palette, plays `Taunt`, and learns your most-used move of the current round as a mid-fight counter.
- **Memory Shatter:**
  - Landing **3 distinct attack types consecutively** (`attack_1`, `attack_2`, `attack_3`, `down_slam`, `jump_attack` without repeats) triggers **Memory Shatter**, staggering the Lich and temporarily suppressing one learned dodge or trait for the remainder of the round.
- **Rally Health & 2-Card Mutation Draft:**
  - Damage taken enters a `2.5s` decaying orange Rally pool behind your HP bar; landing melee strikes converts Rally HP back into real health.
  - Between rounds, choose 1 of 2 randomized mutations:
    - **Glass Cannon:** `+35%` outgoing melee damage and `+35%` incoming damage.
    - **Vampiric Rhythm:** `attack_3` finishers restore `12 HP` (clamped to max HP).
    - **Shadow Decoy:** Rolling leaves a decoy (`8.0s` cooldown) that misdirects boss tracking and predictions.
    - **Forgotten Technique:** Removes `1` learned dodge move for the run while boosting boss speed by `+15%`.

---

## Controls

| Action | Keys / Mouse |
| :--- | :--- |
| Move Left / Right | `A` / `D` or `Left` / `Right` |
| Jump | `Space` / `W` / `Up` |
| Drop Through Platform | `S` + `Space` |
| Attack / Combo | `J` / `Z` / `Left Click` |
| Down Slam (Mid-air) | `S` + `Attack` |
| Roll (Dodge / Feint Cancel) | `Shift` / `K` / `X` |
| Parry (Deflect / Feint Cancel) | `L` / `C` / `Right Click` |
| Choose Mutation Card | `1` / `2` or Click |
| Retry / Next Round (Post-Match) | `R` |

---

## Project Structure

```text
├── arena.tscn / arena.gd         # 1v1 arena, TileMapLayer, parallax backdrop, round loop
├── arena_camera.gd               # Dynamic framing camera with screen shake
├── player.tscn / player.gd       # Knight FSM, combos, feints, rally recovery, parry
├── boss.tscn / boss.gd           # AW - Lich King AI (Blood/Soul phases, jumps, teleports, spells)
├── hud.tscn / hud.gd             # Toxic Dark HUD, Rally bar, wrapped adaptation badges, 2-card draft
├── scripts/
│   └── BossMemory.gd             # Autoload singleton persisting boss learning & hitstop control
├── components/
│   ├── hitbox.tscn / .gd         # Modular melee/hazard Area2D hitbox
│   ├── hurtbox.tscn / .gd        # Invincibility-aware hurtbox Area2D
│   ├── soul_bolt.tscn / .gd      # Necrotic SoulBolt projectile + SoulBolt_Impact burst
│   ├── summon_circle.tscn / .gd  # Ground rune telegraph (0-5f) & peak hazard (6-9f)
│   ├── shockwave.tscn / .gd      # Down-slam ground shockwave
│   ├── shadow_decoy.tscn / .gd   # Roll decoy target for Shadow Decoy mutation
│   ├── floating_number.tscn/.gd  # Pixel-sprite damage, crit, and heal popups
│   └── combat_fx.gd              # Shared Nearest-filtered one-shot slash VFX & SFX helper
├── assets/
│   ├── AW_Lich_King_v1.0/        # Lich King Blood/Soul SpriteFrames, Shadow, and FX
│   ├── player/, environment/, audio/
├── sword-slash-pixel-fx-v1/      # Slash VFX v1 SpriteFrames & swing SFX
├── sword-slash-pixel-fx-v2/      # Ember, Frost, and Violet slash VFX v2 SpriteFrames
├── sword-slash-pixel-fx-v2-sounds/ # Slash SFX WAVs (flick, sweep, thrust, cleave)
└── toxic_dark_ui_pack_v2/        # Toxic Dark theme, bars, rarity slots, 16x16 icons, dmg_* digits
```

---

## Running the Project

1. Open **Godot Engine 4.7** (tested on `v4.7.2.stable`).
2. Import `project.godot`.
3. Press **F5** (main scene: `res://arena.tscn`).
4. Use **Reset Memory** in the top-right HUD at any time to wipe `user://boss_memory.json` and restart from Round 1.

---

## Asset Credits

- **Boss Sprites & Spell FX:** *AW - Lich King v1.0* by artistworld
- **Slash VFX & Combat SFX:** *Sword Slash Pixel FX v1 / v2 & Sounds* by Skulitom Rivskiy (CC0)
- **HUD & UI Pack:** *Toxic & Decayed Dark Fantasy RPG UI Pack v2*
