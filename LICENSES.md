# Third-party assets

Files in this repository that were made by someone else, with their source and licence. (Packages carry their own licences: the app lists them
through Flutter's licence registry, under Settings, About.)

| Asset | Where it is used | Source | Licence | Changes |
|---|---|---|---|---|
| Barlow, Barlow Condensed (`assets/fonts/`) | Text | Google Fonts | SIL OFL 1.1: [Barlow](docs/licenses/Barlow-OFL.txt), [Barlow Condensed](docs/licenses/BarlowCondensed-OFL.txt) | None |
| Body figure paths (`assets/body_map.json`) | Muscle figures in 2D | react-native-body-highlighter | MIT: [licence](docs/licenses/react-native-body-highlighter-LICENSE.txt) | Converted, joined and shaded |
| Body mesh and skeleton (inside `assets/three/body.bin`) | The figure in the exercise demos | MakeHuman base mesh, skeleton and targets | CC0 1.0 (public domain; no credit needed) | Head replaced, muscles painted and shaped, hands closed, triangles reduced (`tool/body3d/build_body.py`) |
| Exercise names, equipment and written steps (`assets/library/library.json`) | Exercise library | exercises-dataset by Hasan Emir Yıldırım | MIT (© 2026 Hasan Emir Yıldırım) | Cleaned, muscles reviewed, 27 exercises rewritten |

**Not in the app:** the animations and stills that belong to Gym visual. They stay out until a licence is confirmed (`lib/core/content.dart`).

**Made for this app, nothing to credit:** the app icon (`tool/icon/`), the three sounds (`tool/sound/make_sounds.py`), the rank emblems, Spotter and
everything Spotter wears, the 27 exercise demos (poses, equipment, renderer and light: `lib/features/tutorials/three/`, `lib/core/three/`), the starter
plans, the themes, the shaders `flame.frag` (streak fire), `impact.frag` (shockwaves), `orb.frag` (Engine orb) and the particles.
