# Close foliage and meadow contact

These are components of [World](world.md) and [Look](look.md). The island bake
still determines species, placements, story states and the palette. The far
silhouettes are described in [Canopy](canopy.md). This pass uses original
indexed geometry generated from the existing prototype data.

## From a branch to a crown

`systems/world/botany.gd` receives each 20-float instance block after terrain
and site fixes. For a broadleaf prototype, `botanical_mesh.gd` subtracts the
baked UV2 offsets to recover the branch tips. It seats each spray on the nearest
piece of the original trunk and adds tapered joints, folded leaves, a midrib,
secondary veins and lighter tips. The silhouettes include cleft maple leaves,
ginkgo fans, pendulous willow shoots, conifer needles and fruit. The conifers
keep the original boughs under the needle layer.

The same builder makes three kinds of wildflower clump, fern fronds with curled
shoots and two reed stands. Wildflowers have a tapered stem, side shoots,
leaves, buds, sepals, tilted petal cups and raised anthers. The prototype
`flora_flower1` has 4 triangles in the source and 2,748 in the close mesh.
The independent ring sprays have triangular stems and five triangles per
petal nearby. The chapter-three flower sea keeps its story-controlled
lifecycle and painted species. Its primary living flower folds at the rim.

## Streaming and rendering

| Layer | High and ultra outer radius |
| --- | --- |
| Field flowers, reeds, ferns | 11 m |
| Shrubs and hedges | 16 m |
| Conifer needles | 22 m |
| Broadleaf trees | 27 m |
| Ancient landmark | 63 m |

Medium uses 68% of those distances. Low retains the original baked flora.
Detail shrinks toward its own branch or plant root through the outer 43% of
the radius. In the middle distance a mixture of world-oriented and
camera-facing sprays carries the silhouette. Distant trees, sun shadows and
mirror passes retain the cheaper shapes. High and ultra also add a geometric
ridge to the nearest ring of grass.

A worker builds private packed arrays once per prototype from a snapshot of
its mesh. The main thread publishes the resulting surface. Templates are
shared by site and wilderness trees. A 24 m grid gathers candidate roots.
The camera's four side planes reject off-screen bounds, with a margin for
the 1.5 m travel and roughly 3.4 degree rotation between updates. One
MultiMesh per nearby species or fruit part reuses its capacity. Visibility
and tint follow the source MultiMesh, including scorch, felling and rewind.
A falling tree takes the same template on its own pivot. Unloading a chunk
drops its spatial groups. Synchronous world settlement waits for pending
geometry before a capture or teleport.

## Contact

`systems/world/meadow_motion.gd` sweeps the grounded player's stride across
a 64 × 64 wrapping field with 16 cm cells. The normal radius is 49 cm,
growing by up to 29 cm at speed. A hard landing adds up to 56 cm. Only live
cells integrate the damped spring at 60 Hz. A brief rebound subsides after
the player leaves. A settled stance stops uploading the field. Teleports
over 3 m reset the trail. Pausing suspends simulation, and a mounted or
airborne player leaves no new foot pressure.

`render/meadow.gdshaderinc` reconstructs weighted contact height so a bridge
does not press the ground below. Grass bends along a circular arc, preserving
length under the sole. Stems and bushes are stiffer. Existing blast, burn,
frost and broom wake maps supply their own longer-lived effects. The field
models local visual contact. It does not add rigid bodies, animal footprints
or saved changes to the terrain.

## Verification

Run `tools/test.sh --only=botany` and repeat with a real off-screen renderer
for MultiMesh reads. The dummy renderer does not keep per-instance data.
The GPU checks exercise the matching live tree, its falling copy and its
colour and transform after restoration.

```sh
tools/godot.sh --path . --fixed-fps 60 --resolution 1x1 --position -30000,-30000 \
  -s res://tests/runner.gd -- --offscreen --size=960x540 --nosave --only=test_botany

tools/godot.sh --path . --fixed-fps 60 --disable-render-loop --disable-vsync \
  --resolution 1x1 --position -30000,-30000 -- --offscreen --size=1600x900 \
  --take=res://tools/look/botany_take.gd --take-out=.tmp/botany/take --nosave
```

The take orbits a crown, approaches a flower clump and uses the player
controller for the run and jump. Review the ground after the feet leave,
the shade under the leaves, and the transition to the next distance band.

## Five fixed views

One paired run at 1280 × 720 on Apple M5, Godot 4.7.2 Metal Forward+, high.
The table shows the median GPU draw interval in milliseconds from
`tools/perf/probe.gd` for 44 measured frames per view after warmup.
The baseline at `fbaf88f` printed a ResourceLoader error on the first
settle. Both runs completed all views. The new synchronous scan avoided
that error. Treat small differences as noise, especially in the first view.

| View | Before | After |
| --- | ---: | ---: |
| Meadow | 26.33 | 25.99 |
| Wood | 48.44 | 50.45 |
| Flowers | 47.26 | 48.23 |
| City | 19.95 | 20.19 |
| Water | 28.30 | 31.07 |

Reported video memory in the wood grew from 904 to 1,007 MB. The recording
uses fixed steps and can play at 60 fps independently of the draw cost.
The take and performance probe reported three RefCounted objects at exit.
The isolated Metal foliage test exited cleanly.
