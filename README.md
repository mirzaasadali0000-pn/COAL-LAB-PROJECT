# Super Mario Engine

A 16-bit side-scrolling platform game written in x86 Assembly
(NASM, DOS `.COM`, VGA Mode 13h), made for the EL2003 COAL semester project (Fall 2026).

Repository: `COAL_Project_BSE_A_25F-3044_25F-3085_25F-3047`

---

## Team

Section: BS-SE 3A
Lab Instructor: *(instructor name)*

| Member | Roll No. | Modules | Work |
|---|---|---|---|
| Abdul Rehman | 25F-3044 | 1–5 | Program skeleton and build, VGA Mode 13h and colours, level map and tile drawing, sprites, off-screen frame buffer |
| Mirza Asad Ali | 25F-3085 | 6–10 | Camera and scrolling, keyboard interrupt handler, timer and game clock, player movement and physics, collision detection |
| Umair Bilal | 25F-3047 | 11–15 | Enemies and shells, blocks, coins and power-ups, score, health, lives and HUD, game states and screens, win, lose, restart and clean exit |

---

## Files

| File / Folder | Contents |
|---|---|
| `mario.asm` | The whole game in one file, split into the 15 modules of the manual (each starts with a `MODULE n` banner) |
| `BUILD.BAT` | Builds `MARIO.COM` inside DOSBox |
| `MARIO.COM` | The ready-to-run game |
| `MARIO.LST` | Assembler listing made by `BUILD.BAT` (not kept in Git, see `.gitignore`) |
| `Report/` | Project report (Word and PDF) |
| `Screenshots/` | Screenshots of every test in Section 7.6 of the manual |

---

## Build and Run

Inside DOSBox (v0.74-3 or later), with NASM on the path:

```
mount c c:\path\to\project
c:
BUILD
MARIO
```

`BUILD.BAT` runs `nasm -f bin mario.asm -o MARIO.COM -l MARIO.LST`.

You can also build it outside DOSBox with the same NASM command.
We suggest `cycles max` (or Ctrl+F12 a few times) in DOSBox so the game always gets its 30 frames per second.

---

## Controls

| Key | Action |
|---|---|
| Left / Right arrow | Walk |
| Left Shift (held) | Run |
| Space | Jump (hold for a higher jump) |
| Up / Down arrow, Enter | Menu |
| P | Pause / resume |
| Esc | Back to title; on the title it exits |

### Debug Keys

Allowed by Section 7.7 of the manual, only for testing in the demo.

| Key | Where | What it does |
|---|---|---|
| **C** | Title screen | Shows the colour test screen (Module 2) |
| **F1** | While playing | Sets the time to 5 seconds |
| **F2** | While playing | Adds 99 coins |

---

## Memory Choices

- A .COM program gets one 64 KB segment for code, data and stack.
- The frame buffer needs 64,000 bytes, so it cannot fit in the same segment.
- At start-up we shrink our program to 64 KB with **INT 21h, AH = 4Ah** (BX = 1000h paragraphs).
- Then we ask DOS for a new block of 4000 paragraphs (64,000 bytes) with **INT 21h, AH = 48h**. The segment DOS gives back is saved in `fb_seg`.
- Everything is drawn into this buffer and copied to video memory (A000h) once per frame with `REP MOVSW`.
- On exit the block is given back with **INT 21h, AH = 49h**.
- If DOS has no memory, the game prints an error message and quits before changing anything.
- The big tables (key tables, working map, enemy and item tables) are in `section .bss`, so they are not stored in the .COM file. `InitProgram` fills them with zeros.
- The level map has two copies: `orig_map` (never changed) and `work_map` (changed while playing). `ResetMap` copies the original back with one `REP MOVSB`.

---

## Game States

The game uses a state variable `game_state` and a jump table `state_table`. Every frame, `RunState` calls the handler of the current state.

- **TITLE** - shown at start, after Game Over and after Level Complete. Up/Down moves the highlight. Enter on START GAME starts a new game. Enter on EXIT or Esc quits.
- **PLAYING** - the normal game. P goes to PAUSED, Esc goes to TITLE. If Mario dies it goes to DYING. If he touches the flag pole it goes to WIN SEQUENCE.
- **PAUSED** - the picture stays with "PAUSED" on it. Nothing moves and the clock is stopped. P goes back to PLAYING, Esc goes to TITLE.
- **DYING** - the death animation (about 1.5 s). Then lives - 1, and it goes to LIFE LOST or GAME OVER.
- **LIFE LOST** - shows WORLD 1-1, a Mario picture and lives left for about 2 s, then the level restarts.
- **WIN SEQUENCE** - Mario slides down the pole and walks into the castle (about 2 s).
- **LEVEL COMPLETE** - shows score, coins, time left, time bonus and final score. Enter goes to TITLE.
- **GAME OVER** - shows the final score. Enter goes to TITLE.
- **EXIT** - timer and keyboard are restored, text mode is set and the program returns to DOS.
- **COLOUR TEST** - debug screen (key C on the title). Enter or Esc goes back to TITLE.

---

## Screenshots

All screenshots are taken from `MARIO.COM`.

| | |
|---|---|
| ![Title](Screenshots/01_title.png) **1. Title screen.** START GAME / EXIT menu and team details. | ![HUD](Screenshots/02_gameplay_hud.png) **2. Gameplay with the full HUD.** Score, coins, world, time, lives and two hearts. |
| ![Start](Screenshots/03_scroll_start.png) **3. Camera at the level start** (camera_x = 0). | ![Later](Screenshots/04_scroll_later.png) **4. Camera moved right.** The world has scrolled left. |
| ![Small](Screenshots/05_small_mario.png) **5. Small Mario.** HP 1: one filled heart. | ![Super](Screenshots/06_super_mario.png) **6. Super Mario after the mushroom.** +1000, HP 2: two filled hearts. |
| ![Coin block](Screenshots/07_coin_block.png) **7. "?" block hit.** The coin pops out (+200, COINS 01) and the block becomes empty. | ![Mushroom](Screenshots/08_mushroom.png) **8. Mushroom block hit.** The mushroom appears and starts moving. |
| ![Brick break](Screenshots/09_brick_break.png) **9. Super Mario breaks a brick.** +50. | ![Brick bump](Screenshots/10_small_brick_bump.png) **10. Small Mario bumps a brick.** The brick stays, no points. |
| ![Stomp](Screenshots/11_goomba_stomp.png) **11. Goomba stomped.** Flat sprite, +100. | ![Double stomp](Screenshots/11b_double_stomp.png) **11b. Two Goombas in one jump.** Stomp chain 100 + 200. |
| ![Shell](Screenshots/12_koopa_shell.png) **12. Koopa stomped into a shell.** | ![Shell kill](Screenshots/13_shell_kill.png) **13. Kicked shell (+400) slides into a Goomba** (+500). |
| ![Hurt](Screenshots/14_hurt_blink.png) **14. Hurt while Super.** The sliding shell came back; Mario shrinks to Small (one heart) and blinks for 2 s. | ![Enemy death](Screenshots/15_enemy_death.png) **15. Death by enemy.** Small Mario touched a Goomba: death hop. |
| ![Time](Screenshots/15b_time_running_out.png) **15b. Debug key F1.** Time set to 5 seconds. | ![Time death](Screenshots/15c_death_time.png) **15c. Death when the clock reaches 0.** |
| ![Pit](Screenshots/16_death_pit.png) **16. Death by pit as Super Mario** (pits kill at any health). | ![Life lost](Screenshots/17_life_lost.png) **17. Life-lost screen.** World name, Mario icon and lives left. |
| ![Flag high](Screenshots/18_flag_high.png) **18. Flag pole touched at the top.** +5000. | ![Flag slide](Screenshots/18b_flag_slide.png) **18b. Mario and the flag slide down the pole.** |
| ![Flag low](Screenshots/19_flag_low.png) **19. Flag pole touched near the bottom.** +100. | ![Level complete](Screenshots/20_level_complete.png) **20. Level Complete.** 254 s left x 50 = 12700 bonus, final score 21000. |
| ![Pause](Screenshots/21_pause.png) **21. Pause screen.** The picture stays; updates and clock are frozen. | ![Game over](Screenshots/22_game_over.png) **22. Game Over screen.** Final score and PRESS ENTER. |

---

## How the Manual's Requirements Are Met

| Manual item | Where in `mario.asm` |
|---|---|
| .COM skeleton, EQU constants, clean exit | Module 1: `Start`, `InitProgram`, `ShutdownProgram` |
| Mode 13h, colours, `PutPixel`, `FillRect` | Module 2: `SetGraphicsMode`, `SetPalette`, `PutPixel`, `FillRect` (y×256 + y×64) |
| Level map, `DrawTile`, `DrawMap`, `GetTile` | Module 3: `orig_map`, `DrawTile`, `DrawMap`, `GetTile`, `SolidAt`, `SetTile` |
| Original map and working map, block-move restore | `orig_map` / `work_map`, `ResetMap` (`rep movsb`) |
| Sprites with mirroring, blinking and clipping on all 4 sides | Module 4: `DrawSprite` (colour 0 is transparent) |
| Off-screen frame buffer | Module 5: `AllocFrameBuffer`, `ClearFrameBuffer` (`rep stosw`), `CopyFrameBuffer` (`rep movsw`) |
| Camera and scrolling rules (Section 5.3) | Module 6: `UpdateCamera`, `WorldToScreen`, `IsOnScreen` |
| Own keyboard ISR, key-state table, E0h handling, EOI | Module 7: `KeyboardISR`, `key_state`, `key_hit`, `KeyHit` |
| Own timer ISR, game speed from the timer | Module 8: `TimerISR`, `WaitTick`, `UpdateClock` |
| 8.8 physics, variable jump, friction, run | Module 9: `UpdateMario`, `ApplyVelocity`, `SetForm` |
| Tile collision, one axis at a time | Module 10: `MoveMarioHorizontal`, `MoveMarioVertical`, `SolidSide` |
| Rectangle overlap, stomp test | Module 10: `RectOverlap`, `MarioOverlaps`, `IsStomp` |
| Enemy records, Goomba and Koopa, shell rules | Module 11: `UpdateEnemies`, `EnemyWalk`, `KickShell`, `ShellHitsEnemies`, `ResolveMarioEnemies` |
| Stomp chain table | `stomp_points`, `StompScore` |
| Blocks, coins, mushroom | Module 12: `ProcessBlockHit`, `CollectMapCoins`, `UpdateItems`, `ResolveMarioItems` |
| 32-bit score with ADD/ADC, decimal by repeated ÷10 | Module 13: `AddScore`, `PrintNumber` |
| HUD | Module 13: `DrawHUD` and our own 8×8 font `font_data` |
| State machine with a jump table | Module 14: `state_table`, `RunState`, `ChangeState` |
| Death, life lost, win, level complete, game over | Module 15: `StartDeath`, `UpdateDeath`, `StartWin`, `UpdateWin`, `CheckDeathAndFlag` |
| Restart without relaunching | `ResetLevel`, `NewGame` |
| Restore vectors, timer rate and text mode on exit | `ShutdownProgram`, `RemoveTimer`, `RemoveKeyboard` |

Every procedure has a comment block (purpose, inputs, outputs, registers kept).
Inputs are passed on the stack, the procedure removes them with `ret n`,
and every register that is not a return value is saved and restored.

---

## Deviations from the Manual

| Deviation | Reason |
|---|---|
| Timer chip (PIT) set to 30 ticks per second | The physics values in Appendix A.5 are for about 30 fps. The normal timer is only 18.2 Hz. The rate is set back to 18.2 Hz on exit. |
| Positions are 16.8 (16-bit whole part + fraction byte) | The 960-pixel level does not fit in an 8-bit whole part. Velocities are 8.8 as in the manual. |
| Two extra tile codes: 13 = castle wall, 14 = castle door (not solid) | To draw a castle at the end of the level for the win walk. |
| Extra COLOUR TEST state | It is the Module 2 test screen; kept as a debug screen. |
| After a Koopa is stomped into a shell, the shell also gets 8 grace frames | So the same stomp cannot kick the shell in the next frame. |
| Kicking a still shell from above also makes Mario bounce | Looks more natural; the +400 rule is the same. |
| Stomp bounce while Space is held uses -5.5 instead of -3.0 | The manual says "jump key held = higher bounce" but gives no number. |
| At most 4 items (mushrooms / coin pops) at the same time | Enough for our level. |
| Some 80186 instructions are used (`push` with a number, `shl/shr` by a number bigger than 1) | NASM accepts them and DOSBox runs them. The manual asks for a 16-bit x86, not only 8086. |

## Bonus Features

- **Walking animation** - Small and Super Mario both have two walking frames, so the legs move while he walks and while he walks to the castle.

## Known Limitations

- Only one level (World 1-1).
- No sound.
- Our font only has capital letters, numbers and a few symbols.
- Mario cannot touch the flag pole while standing on the ground, because the base block stops him. He has to jump onto the pole.
- Everything is in one big source file, so it is long to scroll through.
