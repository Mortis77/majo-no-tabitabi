# Natural wonders

The four large landforms and the solitary waytree use the existing height patch,
tower and sweep rings, trunk transforms and water system. The additions stay
in the landforms worker and the terrain, mist, falls and wonder shaders. No
new gameplay region, per-frame scene traversal or collision body is needed.

## Landscape studies

| Place | Field reference | Choices in the client |
| --- | --- | --- |
| Frostwatch | [Alpe di Siusi and the Dolomites](https://www.dolomites.com/regions-hotspots/dolomites-north-south-tyrol/alpe-di-siusi) | Warm larch pockets interrupt the dark conifers below the walls. White stone shelves carry broken snow above the line. Leave ribs of blue rock between the snow-filled gullies. Small blue flowers edge the tarn. |
| Pillar Bay and the two isles | [Zhangjiajie National Forest Park](https://www.aiyoutravel.com/location/detail/9c5ffbbc63b2c6ba4d01df3011ef1e79) | Asymmetric pines grow into light from actual shelf samples. Patches of golden leaves punctuate the cooler walls. Mist runs in streaks between the feet. Hanging gardens and a broken lower rim give the islands a visible underside. Clear a lane along both spring outlets. |
| Moor Tepui | [Gran Sabana table mountains](https://www.nationalgeographicla.com/historia/2023/02/quienes-son-los-yanomami-y-que-territorio-ocupan-en-la-amazonia) | A continuous dark green rim crowns rust and violet walls. Wet stains, long vertical breaks and descending vines lead the eye down to the spray. The headwater widens before the split plunge. |
| South Cliffs | [Étretat in Normandy](https://www.fabexpat.com/living-in-france/15-most-beautiful-places-to-visit-in-france/) | Pale chalk, dark flint and a weathered tide notch. Break the horizontal ledges into short runs. Sample the sea intersection of each arch foot separately to keep the passage open. |
| Waytree | [Weeping cherries in Japan, including Miharu Takizakura](https://livejapan.com/en/article-a0004906/) | A new lower tier of forking boughs and hanging flower sprays on the old trunk. Roots follow the knoll. Sparse petals and tufts leave gaps of grass between the roots. |

[Dragonspine in-game views](https://store.epicgames.com/uk/news/genshin-impact-winter-camp-in-dragonspine)
informed the value separation of rock and snow.
[Liyue field views](https://m.ruliweb.com/etcs/board/300781/read/58895087)
informed the cool recesses and small warm accents visible through mist.
The terrain layout, meshes, shaders and camera paths are local to this project.
None of the reference images are shipped.

## Build and shading

- `Landforms.setup` creates the detail builder for the live world. The offline
  map bake still works with its smaller ground interface. Placement uses separate
  deterministic random streams for each 185 m group and for the leaf geometry.
  Existing trunk and collision generators keep their seeds.
- `wonder_detail.gd` samples the near rings before they are released. On a
  heightfield, ten bisections find points at different heights on the scarp.
  Avoid steep-bank decorations around the fall mouths. Only the main thread
  builds rendering resources. Worker buffers are cleared after attachment.
- `wonder_mesh.gd` builds tapering limbs, layered projecting shoots, folded
  petals and broken shelves. The vegetation material applies the scene's
  wind, moving light and atmospheric perspective. Stone is a second surface
  of the same mesh with the terrain material. Blue zero marks a stone outcrop
  so a small upward-facing shelf does not turn into a grass platform. Alpha
  sets its relative value. Keep the four generated tint rows in their existing
  order of scree, karst, tepui and chalk.
- The 35 groups include small accents fading at 242 m and wider shapes
  fading at 930 m on high. On low the ranges are 152 m and 630 m, with
  simpler foliage and fewer samples. Small accents cast no shadows.
  The waytree has separate bounds for its original trunk and crown, with
  32 m of extra visibility beyond the added boughs. Otherwise the shared
  broadleaf bounds can hide the trunk on low while the branches remain.
  High builds 588,794 triangles across all five sites, low 108,606. The 15
  matched high views showed a median increase of 3.0% in submitted primitives
  and 13 draws against the previous branch tip. This includes changes in
  streamed content and is a workload sample. Fixed-timestep captures do
  not measure interactive frame rate.

## Water route

The five authored falls keep their sources. The main sheet ends at the spray
and foam, with thinner side streams in the same mesh and a square-root phase
for the falling highlights. The original Frostwatch endpoint was at the tarn
level beneath the hillside. Instead the exposed fall ends around 131 m and a
separate brook bends along the gully into the 88.4 m pool. Brooks sample a
center and both banks, with extra sections at the tepui lip. The water bodies,
swimming rules, terrain heights, far collision and traversal anchors are unchanged.
These ribbons model the appearance of flowing water. They do not simulate
fluid volume or erosion. The small outcrops and roots have no independent
contact surface.

## Reproduction

Run `test_landforms` and `test_wonders` through the wrapper. Repeat on low
with `--quality=low` after the double dash. Tests cover support, water levels,
mesh bounds, finite vertices, index ranges, distances, material assignment,
budgets and the continuity of the upper and lower halves of the frost stream.

```sh
tools/godot.sh --headless --path . -s res://tests/runner.gd -- --nosave --only=test_wonders
tools/audit/sweep/probe.sh wonders_ --shared --probe-setups=res://tools/look/wonders.json
tools/godot.sh --path . --fixed-fps 60 --disable-render-loop --disable-vsync \
  --resolution 1x1 --position -30000,-30000 -- --offscreen --size=1280x720 \
  --take=res://tools/look/wonder_take.gd --take-out=.tmp/wonders/ridge --nosave --wonder-view=ridge
```

The fixed cameras in `tools/look/wonders.json` span 15 views. For the six
moving shots choose `ridge`, `bay`, `isle`, `table`, `arch` or `tree` and a fresh
output directory for each. Each high take includes 210 recorded frames at
60 Hz after 1.65 seconds of warmup.
