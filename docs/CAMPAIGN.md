# Campaign, progress and saves

One war told from both sides. Each army has 15 levels in 3 chapters, with a boss at the end of each chapter. The two finales happen at the same moment in the same citadel.

## Story in brief
Statues fight in place of people: when a body of stone breaks, its soul wakes up at home. That works because of the Heartstone. Ludovic, the royal carver, cut it into six shards. Souls that cannot go home can be used, and he sells war to both sides.

- **Royal Legion, "The Oath of the Living".** King Edric, Queen Isaura, Captain Rosalind Ferro (knight), Osric (rook), Mother Odila (bishop), Tam (pawn). They pursue the dead who attacked the palace, find the carver's mark, learn that the names of the fallen were never carved, and free King Morvane, Edric's brother, from the Hollow Crown.
- **Undead Dominion, "The Memory of the Dead".** King Morvane, Nerea (queen), Dame Ilse (knight), Gorm (rook), Brother Cassim (bishop), Nobody (pawn). They fell at the Ashen Pass 20 years ago and look for their names. They defeat Ludovic below while the Legion fights above.
- Tam hums his father's song. Nobody knows the second verse, because he is Joren Arden, Tam's father. The epilogue (`campaign.epilogue_text`) belongs after **both** campaigns.

| Boss level | Special | Character |
|---|---|---|
| legion_05 / 10 / 15 | bone_colossus / gravewarden / lich_sovereign | Ilse's giant / Gorm / Morvane under the Hollow Crown |
| undead_05 / 10 / 15 | griffon_marshal / iron_castellan / sun_sovereign | Rosalind / Osric / Ludovic, the Perfect King |

## Level data (`data/campaign.json`)
Contract fields plus:
- `goal`: `{"text", …}`, shown with `Objectives.describe(level.goal)`.
- Objectives: `{"type", "text", …}` with `n`, `kind`, `id` or `squares`. Types are in `Objectives.met()`. Stars and hidden objectives only count in a won battle.
- Classic `config`: `fen` and `victory`. Types: `checkmate` (optional `limit` in player moves), `survive` (`turns`; a draw also counts), `promote` (the new piece has to survive the reply). `ChessMatch` does not know these, so always ask `Objectives.outcome(match)` whether a battle is over.
- Fantasy levels have an enemy king only in the two finales, so that the goal cannot be skipped by an early checkmate.
- `illustration`: `{"arena", "camera": {"from", "look", "fov"}, "pieces": [{"army", "class", "square", "pose", "yaw"}]}`. World units; `yaw` in degrees added to the army's normal facing; poses `idle walk attack hit`.

The final position of legion_06 is the classic smothered mate, and undead_09 follows the well-known Réti–Tartakower combination (Vienna 1910). The mates in 2 and 3 were checked by exhaustive search and have one solution each.

## Rules of progress (`scripts/core/progress.gd`)
- A level opens when one of the two before it is won. A boss needs three of the chapter's other four levels. A new chapter needs the boss.
- First victory pays the full reward, later ones a fifth. Each new star pays 25 gold; the hidden objective 60 gold and 50 experience.
- Skills cost experience, refunded in full. Equipment and looks cost gold.
- Hardcore: officers (2 knights, 2 bishops, 2 rooks, 1 queen) lost in fantasy levels stay lost until ransomed; recruits (pawns) take their squares. No undo. It cannot get stuck: each army's first level is classic, needs no officers and pays every time. The integrator must also call `finish()` with a loss when a hardcore battle is abandoned.

## Playing a level
```gdscript
var game = Progress.create_match(slot, level.id)
var tracker = Objectives.create(game, level)
# after every action of either side:
tracker.record(colour_that_moved, action, events)     # events from play_events() (classic) or play() (fantasy)
Save.save_match("slot_0", {"mode": "campaign", "level": level.id, "fantasy": level.fantasy, "snapshot": game.snapshot(), "tracker": tracker.to_dict()})
if tracker.outcome(game) != "":
	var gains = Progress.finish(slot, level.id, tracker.report(game))
	Save.clear_match("slot_0")
	Save.save_slot(0, slot)
```
After `game.undo()` call `tracker.undo(number_of_actions)`.

## Saves (`scripts/core/save_game.gd`)
Each file holds schema, revision, checksum and body. Writing: temporary file, read back, current file becomes `.bak`, rename. Loading: the valid copy with the highest revision of `.json`, `.tmp`, `.bak`. Unreadable files are kept as `.broken` when they are next overwritten. To change the format, raise `SCHEMA` and add a step to `migrate()`.

## Tests
- `tests/campaign_test.gd`: `-- quick` for data and logic only; without it an AI plays every level until it wins once (up to 4 tries). `all` plays every try, `hidden` also goes for the hidden objective.
- `tests/save_test.gd`: uses `user://save_test`.
