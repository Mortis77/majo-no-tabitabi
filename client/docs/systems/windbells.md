# Return bells

The shared Godot client owns the rule on desktop, Android and the web. It is new to this client. There are no earlier web physics constants to carry over. The system places postal props on existing terrain and changes no heights, story anchors, settlements, water levels or race gates.

## Crossing and landing

Each row of `Windbells.ROUTES` defines a horizontal ellipse, a walking polyline and the index of its hillside post. A closed ellipse extends through all flight altitudes. The game warns a mounted visitor inside a 66 m approach band. `Player.mount_broom` checks permission before changing state or starting effects. The normal broom tick checks again before input and after movement, so arriving from another area, crossing at boost and being repositioned while mounted all work.

The return wind dismisses the broom and borrows the existing glide pose and floor and swimming transitions. Steering is optional at up to 6 m/s. Sink speed eases from 18 m/s at altitude to 3 m/s near the surface. A single tapered spiral mesh follows the interpolated position during descent, then fades and stops processing. The return wind requires neither a wing unlock nor stamina and ignores lift. Changing state releases the assistance. Saves made in descent record the floor as they do for a mounted player. Broom lessons pause on entry without marking the lesson complete. Map and travel notes remain available. Ordinary wing use, falls and broom abilities are unchanged. Outside any closed ellipse the original rules apply immediately.

## Trail and story

| ID | Foot (x, z) | Stamp (x, z) | Bell (x, z) | Rise |
| --- | --- | --- | --- | --- |
| post | 1130, −164 | 1000, −64 | 858, −4 | 25 m |
| snow | 214, −530 | 278, −586 | 366, −658 | 67 m |
| pass | −842, −538 | −864, −632 | −848, −754 | 92 m |
| south | 1660, 422 | 1582, 518 | 1474, 532 | 92 m |
| sea | 210, 522 | 104, 542 | 36, 552 | 60 m |

Use the red mailbox on foot, pass the middle marker on the ground, then interact under the bell. The box and bell use the shared interact action within 4.25 m. A 13 m horizontal and 9 m vertical tolerance at the middle stamp accommodates a detour around rocks. Walking around the ward remains possible. Riders cannot wake it by landing directly at the top. Each completed ascent enables the broom in that area for this journey, in any order, without granting an unearned broom ability.

The map draws closed boundaries and the three stops over the discovery veil. Copper bell pins move to the next stop. Green pins remain after completion. The temporary objective and compass pin leave the tracked quest intact. Ring races own the tracker while active. Opening the journal shows the local letter and then its account. The fifth delivery adds a letter home.

Episode one foreshadows the trip in the mother's farewell. Episode two introduces the ward at the camp and changes the inscription at the western pass according to progress. A traveller who missed the camp learns the custom with the first delivery. In episode three the home conversation can recall the post hill bakery. All text is original. The episodes and the five deliveries can progress independently.

## Persistence and checks

The existing journey flags `wind_<id>_seen`, `_taken`, `_passed`, `_awake` and `wind_law` are optional booleans. Missing flags mean a sleeping bell. The map, quest HUD and props read the same stage, independent of global settings. Each stamp requests a silent save. The story step list, save key and schema stay unchanged.

Run from `client/` after preparing the normal game assets.

```sh
tools/test.sh --only=windbells
tools/godot.sh --headless --fixed-fps 30 --path . -s res://tests/runner.gd -- --only=windbells --walk_bells
```

The first run checks discovery, premature interactions, a simulated save round trip, descent and mandatory flight locations. The second uses camera and movement input from each mailbox to its bell, including the actual interaction and dialogue. No journey files are written. A future terrain rebake should rerun both. Device performance and the physical Android controls require a device pass.
