# Architecture and contracts
Godot 4.3, GDScript, `gl_compatibility` renderer, Android arm64 + x86_64, offline. Total APK < 150 MB.
GDScript uses tabs. Rules code is pure `RefCounted` (no nodes, no randomness except a stored seed) so it runs headless, in threads, and can be saved.

## Conventions
- Squares: 0 = a8 … 7 = h8, 56 = a1 … 63 = h1. World position `Vector3(file-3.5, 0, row-3.5)`, 1 unit = 1 square, Y up. White starts at +Z and faces -Z.
- Colour +1 = white = **Royal Legion** (`legion`), -1 = black = **Undead Dominion** (`undead`). Kinds: 1 pawn, 2 knight, 3 bishop, 4 rook, 5 queen, 6 king.
- Class ids: `pawn knight bishop rook queen king`. Arena ids: `royal crypt forest volcano temple citadel`.
- Text never appears in code. Every string is a key in `locale/*.csv` (`keys,en,es`). Each file has one owner. Neutral Latin American Spanish, real accents.

## Events
Both rule sets return an ordered `Array[Dictionary]` of events from `play()`. The view animates them in order and never computes rules.
`{"t":"move","from","to"}` · `{"t":"attack","from","to","style"}` (attacker strikes; style = class id) · `{"t":"death","at","kind","color","by"}` · `{"t":"castle","from","to"}` (rook) · `{"t":"promote","at","kind"}`
Fantasy adds: `{"t":"ability","id","from","target","squares":[]}` · `{"t":"damage","at","amount","left"}` · `{"t":"block","at"}` · `{"t":"heal","at","amount"}` · `{"t":"status","at","id","turns"}` · `{"t":"summon","at","kind","color"}` · `{"t":"push","from","to"}` · `{"t":"hazard","id","squares":[]}` · `{"t":"hazard_end","id","squares":[]}` · `{"t":"mana","color","amount"}` · `{"t":"end","result","reason"}`

## Fantasy rules API (`scripts/fantasy/fantasy_match.gd`, class_name FantasyMatch)
- `static create(config) -> FantasyMatch`, `legal_actions() -> Array` of `{"type":"move","from","to","promotion","flag"}` or `{"type":"ability","id","from","target"}` or `{"type":"pass"}` only when nothing else is legal
- `play(action) -> Array` events ([] if illegal), `undo() -> bool`, `status() -> String` (`""`, `"white"`, `"black"`, `"draw"`), `reason`
- `snapshot() -> Dictionary` (JSON safe), `static restore(d)`, `unit_at(sq) -> Dictionary` (`{}` if empty) with `kind,color,hp,max_hp,shield,statuses,cooldowns,special`
- `mana(color)`, `max_mana(color)`, `abilities_for(sq) -> Array` of `{"id","cost","cooldown_left","uses_left","ready","targets":[squares]}`, `hazards() -> Array` of `{"id","squares","turns"}`
- `config`: `board` (64 ints, optional), `turn`, `seed`, `mana`, `hazards`, `specials` (`[{"at","id"}]`, defined in `data/specials.json`), `loadouts` (`{"1":loadout,"-1":loadout}`), `victory` (`{"1":cond,"-1":cond}`), `turn_limit`
- `loadout`: `{"army":"legion","skills":{"pawn":["skill_id",…]},"equipment":{"pawn":{"weapon":"id","armor":"id","relic":"id"}}}`
- `cond.type`: `king` (kill/checkmate the king), `survive` (turns), `capture_kind`, `capture_special`, `reach` (squares), `hold` (squares, turns), `annihilate`, `escort` (special reaches squares)

## AI (`scripts/core/chess_ai.gd`, `scripts/fantasy/fantasy_ai.gd`)
`choose(match, difficulty 0..2, budget_ms) -> Dictionary` action. Called on a worker thread with its own copy. Hard must finish within its budget on a phone about 5x slower than CI.

## Data
- `data/abilities.json`, `data/skills.json`, `data/equipment.json`, `data/specials.json`, `data/hazards.json`: mechanics owner.
- `data/campaign.json`, `data/achievements.json`, `data/tutorial.json`: campaign owner. Level: `id, army, index, chapter, name, intro, outro` (keys), `map` ([x,y] 0..1), `arena, fantasy` (bool), `config` (FantasyMatch config or `{"fen":…}`), `difficulty`, `stars` (3 objectives), `hidden` (1 objective), `rewards {gold,xp,item}`, `boss` (bool), `illustration`.

## Autoloads
- `Save` (`scripts/core/save_game.gd`): versioned JSON, 3 slots + settings, atomic write with backup and corruption recovery.
- `Sound` (`scripts/core/sound.gd`): adapted from the shared studio audio module.

## Assets
- `assets/models/characters/<army>_<class>.glb`, `assets/models/arenas/<arena>.glb`, `assets/models/boards/<id>.glb`, `assets/models/props/*.glb`
- `assets/textures/<material>_{albedo,normal,orm}.png` tileable 512 or 1024. `assets/audio/{music,amb,sfx,voice}_*.ogg`
- Everything is made by scripts in `tools/` (ignored by Godot). Each owner writes rows for `assets/manifest.csv` to `tools/manifest_<owner>.csv`; the integrator merges them.

## Ownership
Agents write only in the paths they own and never run git commit, push, checkout, reset or stash. The integrator commits.
