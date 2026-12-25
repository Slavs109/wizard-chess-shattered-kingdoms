# Fantasy rules
Source of truth: `scripts/fantasy/fantasy_match.gd` (rules) and `data/{abilities,skills,equipment,hazards,specials}.json` (numbers). `tests/fantasy_test.gd` covers both.

## Turn
One action a turn: a move, a strike or an ability. "Pass" exists only when nothing else is legal. Units move as in chess, including castling, en passant and promotion.
1. The action resolves. Objectives and slain kings are checked.
2. Cooldowns and statuses of the side that acted lose one turn.
3. The other side gains 1 mana (start 2, maximum 10), then terrain, poison, burn and regeneration act on its units.
4. Checkmate is judged.

## Strikes
Moving onto an enemy strikes it. If it survives, the attacker stays where it was.

| Unit | Health | Attack |
|---|---|---|
| Pawn | 20 | 30 |
| Knight, bishop | 30 | 40 |
| Rook | 45 | 50 |
| Queen | 50 | 50 |
| King | 60 | 40 |

Order: attack, +15 empowered, -15 weakened, gear bonuses, +10 if the target is cursed, minus armour, minus Formation; never below 5. Shields (maximum 40) absorb what is left, less any pierce. A ward blocks one strike or spell completely. Poison ignores shields; poison and burn ignore armour.

## Statuses
Stun and freeze stop a unit completely (damage ends freeze), root stops movement, silence stops abilities. Poison and burn cost 10 a turn. Ethereal units cannot strike or be struck. Turns count the affected unit's own turns.

## Armies
| | Royal Legion | Undead Dominion |
|---|---|---|
| Passives | Formation: 5 less damage beside an allied pawn. Devotion: king heals 5 a turn | Soul Harvest: a kill gives 1 mana and heals 5. Dead Flesh: immune to poison |
| Pawn | Shield Wall | Grave Grasp |
| Knight | Lance Charge | Phantom Ride |
| Bishop | Holy Light | Life Drain |
| Rook | Hammer Quake | Grave Chain |
| Queen | Arcane Bolt | Plague Cloud |
| King | Rally | Raise Dead |
| Ultimate, once a battle | Dawn Judgment (queen) | Army of the Dead (king) |

Each of the 12 classes has two skill branches of three tiers, and three equipment slots.

## Terrain
Royal chamber: falling masonry every 3 rounds. Crypt: grave mist. Forest: strangling vines. Volcano: spreading lava. Temple: one-use runes. Citadel: black ice, which slides units on.

## How a battle ends
Slain king, checkmate, no units left, or a level's own goal: survive, capture, reach, hold or escort. 100 actions without damage, a loss or a pawn move is a draw. Bosses marked `mate_immune` cannot be checkmated and must be worn down.

## Balance
Measured with `tests/balance_sim.gd` (both sides the same AI, 60 nodes a move, seeds paired so each side starts equally often). The limit is 58% for either army. Final numbers, 400 games each on seeds never used for tuning (first=200000):

| Gear on both sides | Legion | Undead | Legion share |
|---|---|---|---|
| None | 189 | 209 | 47.5% |
| All skills | 201 | 197 | 50.5% |
| Random items | 178 | 218 | 44.9% |
| Skills and items | 213 | 176 | 54.8% |

Changed to get there: Shield Wall 15 to 10 (Legion won 61% without gear); Undead knight and king skills trimmed; Warding Seal made Legion-only, because Undead kings wearing it won 86% of their games. These numbers compare the armies under this AI. They do not measure how hard a level feels to a person.

Stockfish was rejected: it is GPL-3.0, which would put the whole game under that licence. The classic and fantasy AIs are original GDScript.
