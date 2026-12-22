# Third-party assets

Files in this repository that were made by someone else, with their source and licence. (Packages carry their own licences: the app lists them
through Flutter's licence registry.)

| Asset | Where it is used | Source | Licence | Changes |
|---|---|---|---|---|
| `assets/animations/noto_fire.json` | Streak flame C, only in the Animation lab for now | Google, Noto Animated Emoji "Fire" (U+1F525): <https://googlefonts.github.io/noto-emoji-animation/>, file `https://fonts.gstatic.com/s/e/notoemoji/latest/1f525/lottie.json`, downloaded 22 December 2026 | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/legalcode). Google's FAQ on that site answers yes for commercial use in apps | Gradient colors mapped to the app's flame tones; name field changed |
| Barlow, Oxanium (`assets/fonts/`) | Text | Google Fonts | SIL OFL 1.1: [Barlow](docs/licenses/Barlow-OFL.txt), [Oxanium](docs/licenses/Oxanium-OFL.txt) | None |
| Body figure paths | Body map | react-native-body-highlighter | [Licence](docs/licenses/react-native-body-highlighter-LICENSE.txt) | Converted to Dart |

**If flame C is chosen**, CC BY requires visible credit in the app (for example under Settings → About): "Fire animation: Noto Emoji by Google,
CC BY 4.0, recolored."

Made for this app, nothing to credit: `shaders/flame.frag` (flames A and B) and the particle system (`lib/core/ui/particles.dart`).
