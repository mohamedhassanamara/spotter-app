# Third-party assets

Files in this repository that were made by someone else, with their source and licence. (Packages carry their own licences: the app lists them
through Flutter's licence registry.)

| Asset | Where it is used | Source | Licence | Changes |
|---|---|---|---|---|
| Barlow, Oxanium (`assets/fonts/`) | Text | Google Fonts | SIL OFL 1.1: [Barlow](docs/licenses/Barlow-OFL.txt), [Oxanium](docs/licenses/Oxanium-OFL.txt) | None |
| Body figure paths | Body map | react-native-body-highlighter | [Licence](docs/licenses/react-native-body-highlighter-LICENSE.txt) | Converted to Dart |
| Parts of the exercise data (`assets/library/library.json`: names, equipment, target muscles, instructions) | Exercise library | [hasaneyldrm/exercises-dataset](https://github.com/hasaneyldrm/exercises-dataset) | MIT, © 2026 Hasan Emir Yıldırım | Renamed, muscles remapped, steps rewritten where they were wrong |
| Base body (`tool/exercise_media/body.bin`, not in the app) | Drawing the exercise pictures | MakeHuman base mesh | CC0 | Reshaped |

Made for this app, nothing to credit: the exercise pictures (`assets/library/steps/`, `assets/library/small/`), `shaders/flame.frag` (the streak fire), `shaders/impact.frag` (shockwaves), `shaders/orb.frag` (the Engine orb) and the particle system (`lib/core/ui/particles.dart`).
