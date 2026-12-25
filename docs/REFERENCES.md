# References, reuse and licence audit

Checked 2026-12-24 within a 20-call web budget. "Unverified" means nobody opened the evidence. Pages were read through a summarising fetch tool, so open the licence file itself before importing anything. Numeric thresholds are our own targets, not figures from the sources.

## 1. Benchmarks

| Game | Players and critics liked | They disliked | Source |
|---|---|---|---|
| Battle Chess | Inventive, funny fights; choice of board views | Fights go stale after a few games and hold up play; weak AI | [MobyGames](https://www.mobygames.com/game/1950/battle-chess/reviews/) |
| Battle Chess (mobile) | Over-the-top captures; save at any time | Tall pieces hide squares behind them; 2D view clear but ugly; the queen's attack is missing | [Pocket Gamer](https://www.pocketgamer.com/battle-chess/review/) |
| Chess Ultra (Switch) | Preset angles plus small adjustments; whole game playable by touch; ten AI levels; tutorials | Awkward controller sharing (not relevant here) | [Nintendo Life](https://www.nintendolife.com/reviews/switch-eshop/chess_ultra) |
| Regicide (PC) | Brutal kills enliven dull moves; abilities pay off in combination | Kills pall once all are seen; chance-based hits can cost a king; one escort-style level is a wall | [PC Gamer](https://www.pcgamer.com/warhammer-40000-regicide-review) |
| Regicide (mobile) | Rewarding once learned; shows hit chance | Dense at first | [Pocket Gamer](https://www.pocketgamer.com/warhammer-40-000-regicide/review/) |
| Pure Chess (mobile) | Tutorials and checkmate puzzles | Fiddly touch: wrong squares, repeated taps, awkward camera | [Pocket Gamer](https://www.pocketgamer.com/pure-chess/review/) |

Gaps: the 2-3 extra games (candidates: Battle vs. Chess, Lichess, Chess.com) were not researched. No source covered accessibility or skip controls; those criteria come from GAME_DESIGN.md and general practice.

### Acceptance criteria

1. **Capture length:** at most 2.5 s from attack start to board ready at normal speed, 1.2 s at fast; optional cinematic at most 5 s.
2. **Skip:** one tap ends any move, capture, ability or cinematic within 100 ms, with the same final state. An "instant" setting removes them all.
3. **Repetition:** at least 2 attack variants per class, never the same one twice running; full cinematics default to the first capture by each class per match.
4. **Complete combat:** all 72 army/attacker/victim pairings (2 x 6 x 6; king victims occur in fantasy only) play an attack, contact and death. A test fails on any missing clip.
5. **Silhouette:** in flat black at 64 px tall, from the default camera, at least 5 testers each name all 6 classes with 95% accuracy overall.
6. **Occlusion:** at the default angle every square keeps at least 40% of its top face visible in the starting position. A near-top-down preset is one tap away and shows class icons.
7. **Touch accuracy:** at most 1 wrong square in 100 scripted taps at default zoom, both orientations. Dragging shows the target square above the finger. Tap targets are at least 48 dp.
8. **Gesture separation:** one finger on a piece never moves the camera; a two-finger gesture never moves a piece. Drag threshold 12 dp.
9. **Camera:** at least 3 presets, reset in one tap (at most 0.4 s); pitch and zoom clamped so the board never leaves the screen.
10. **Difficulty:** over 100 games per pairing, medium scores at least 75% against easy, and hard at least 75% against medium. Easy never plays an illegal move or stalls.
11. **Fair fantasy rules:** no hidden randomness decides damage or a king's loss. The exact damage, cost and status are shown before confirming.
12. **Campaign walls:** after 3 losses on a level, offer a hint or lower difficulty. The medium AI wins every level at least once in 20 simulated runs.
13. **Learning load:** introduce at most 1 new fantasy mechanic per tutorial step or early level.
14. **Accessibility:** armies differ by shape and brightness, not hue alone; highlights also use shapes; text scales to 130% without clipping; toggles for shake, flashes and slow motion.
15. **Interruptions:** killing the app at any moment, including mid-animation, restores the last completed move.

## 2. Reuse decisions

| Candidate | Licence evidence | Decision |
|---|---|---|
| Stockfish | GPL-3.0; the README requires shipping the licence and the exact source for any distributed binary, and says network data derives from ODbL data. [README](https://github.com/official-stockfish/Stockfish/blob/master/README.md), licence in `Copying.txt` | **Reject.** Linking it in would put GPL terms on the combined app; even as a separate process it adds source-offer and size duties. Keep our own AI (`scripts/chess_ai.gd`). |
| Godot chess code: [andrew-wilkes/godot-chess](https://github.com/andrew-wilkes/godot-chess), [xaviervitor/godotchess](https://github.com/xaviervitor/godotchess) | Unverified | **Reject.** The first is a GUI for UCI engines, the second a complete game. Our rules already pass perft depth 3 and have the event API we need. |
| [GodotTouchInputManager](https://github.com/Federico-Ciuffardi/GodotTouchInputManager) | Unverified | **Reject.** Pinch, twist and drag are a small amount of code, and criterion 8 needs game-specific arbitration. |
| [GodotTouchCamera](https://github.com/DionHo/GodotTouchCamera) | Unverified, as is Godot 4.3 support | **Reject**, same reason. |
| [iso_and_orbit_godot](https://github.com/Maxwell-M1/iso_and_orbit_godot) | MIT per README; `LICENSE` not opened | **Reject.** Built for Godot 4.7 and a walking character. |
| **MakeHuman** base mesh, targets, poses | CC0-1.0 for bundled graphical data (base mesh, proxies, targets, textures, clothes, poses); program code is AGPL. The project claims no rights over exports. [LICENSE.md](https://github.com/makehumancommunity/makehuman/blob/master/LICENSE.md), CC0 text in `LICENSE.ASSETS.md` | **Recommend** as the body source. Realistic proportions suit carved statues; add our own armour, stone materials and decimation. Use only bundled data, not community downloads. The licence page does not mention rigs, so make our own skeleton. Expected mesh path `makehuman/data/3dobjs/base.obj` is unverified. |
| KayKit Adventurers | CC0-1.0 per README. [Repo](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0), `LICENSE.txt` (not opened) | **Reject the models**: low-poly and chibi, wrong for this art bible. **Optional** as a motion source: 75 clips, but retargeting from chibi proportions needs foot and weapon contact cleanup. Clip names and paths unverified. |
| Quaternius horse | Licence unverified | **Reject.** One project using it calls it [stylised and low-poly](https://github.com/NYLLON-SOFTWARE/ascii-engine/blob/main/docs/horse-motion.md) and had to rebuild its leg motion because the hooves and leg chains were disconnected. |
| Quaternius Universal Animation Library | Unverified; no official GitHub copy found | **Hold** until its licence and origin are checked. |

No suitable realistic CC0 horse was found on GitHub. Sculpt and rig an original one; that page's notes on four-beat contact order and distinct fore and hind bend directions are useful guidance.

Any import needs a row in `assets/manifest.csv` with source URL, commit, licence and changes.

## 3. Engine notices

Sources: [Godot 4.3 licence guide](https://docs.godotengine.org/en/4.3/about/complying_with_licenses.html) and [COPYRIGHT.txt, 4.3-stable](https://github.com/godotengine/godot/blob/4.3-stable/COPYRIGHT.txt).

- **Required:** the engine's MIT text must be included with the game. Many bundled libraries also need their own copyright and licence text shown.
- **Accepted places** include a credits or licences screen. The guide also accepts a link to godotengine.org/license, but this game is offline, so show the full text in the app.
- **Implementation:** Settings > Credits > Open-source licences, built at runtime from `Engine.get_license_text()`, `Engine.get_copyright_info()` and `Engine.get_license_info()`. This stays correct when the engine is upgraded; do not hand-copy the list.
- **Expected coverage**, for a spot check: FreeType (FTL), HarfBuzz, ICU (Unicode), Mbed TLS (Apache-2.0), libogg/libvorbis/libtheora/libwebp/PCRE2/zstd (BSD-3-Clause), ENet/Graphite/ThorVG (MIT, listed as Expat), libpng/zlib (Zlib), Mozilla CA certificates (MPL-2.0), Noto Sans (OFL-1.1), Android platform code (Apache-2.0). The list covers the whole engine, including parts not in an Android build; showing extra notices is harmless.
- **FreeType** asks for a visible credit in product documentation. Add: "Portions of this software are copyright The FreeType Project (www.freetype.org). All rights reserved." Wording unverified; check it against the FTL text.
- **Android libraries** pulled in by the export template (AndroidX, Kotlin) may not be in Godot's list. Unverified: inspect the APK and add their Apache-2.0 notices if present.
- **Logo:** the Godot logo is CC-BY-4.0 by Andrea Calabró. Credit it if shown, including on the boot splash.
- **Fonts, audio and art** added by this project need their own entries from the manifest. CC0 needs no credit, but list it anyway.

**Test:** with networking off, the screen opens in English and Spanish, scrolls to the end, and contains the Godot MIT text plus an entry for every item returned by `get_copyright_info()`.
