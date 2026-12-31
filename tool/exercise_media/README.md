# Exercise images

`images.sh` reads documents that describe exercises and draws them: three steps that move, the same steps side by side, a small picture for lists, and a 3D picture of the muscles.

It runs on a Mac with an Apple chip, Xcode's command line tools and Google's WebP tools (`brew install webp`). `to_app.py` then puts the result into the app.

```bash
tool/exercise_media/images.sh                          # every document in exercises/
tool/exercise_media/images.sh my_file.yaml             # one file, with one exercise or hundreds
tool/exercise_media/images.sh --check my_file.yaml     # only look for mistakes, draws nothing
```

```bash
python3 tool/exercise_media/to_app.py                  # names, steps and pictures of library/ into assets/library/
```

| Option | What it does |
| --- | --- |
| `--check` | Reads and checks, draws nothing |
| `--fast` | Quick and grainy, to try positions |
| `--new` | Only the exercises that have no images yet |
| `--anyway` | Draws an exercise even when a hand can't reach or a foot is in the floor, to see what is wrong |

## What it makes

In `build/exercise_media/<id>/` (git ignores it; put `OUT=folder` in front for another place). Open `build/exercise_media/index.html` to look through all of them.

| File | What it is |
| --- | --- |
| `steps.webp` | The drawing that moves: 3 steps, there and back, no background |
| `positions.webp` | The steps side by side |
| `small.webp` | One step, for lists |
| `muscles.webp` | The 3D figure with the working muscles in orange |
| `info.json` | Id, name, other names, muscles and steps |

## Writing the documents

- [TEMPLATE.yaml](TEMPLATE.yaml) explains every line and lists every word the tool knows.
- [EXAMPLES.yaml](EXAMPLES.yaml) has finished documents of every kind, with the app's own ids.
- `library/` has all exercises of the app, 50 in a file. This is where their names, steps and movements are kept.
- [AGENT.md](AGENT.md) is what to give an AI agent that adds or corrects some.

A document with `waiting for:` in it is counted and skipped, so a half-finished file can always be run.

The tool names the exercise, the line and the reason when a word is unknown, an id isn't in the app or is used twice, or a position can't be reached. The other exercises are still made. `LOOK AT THESE` means it was drawn but a weight or a foot may go through something.

**Never change an id.** People's workout history points at it. A new exercise gets `new exercise: yes` and an id of its own, and an entry in `assets/library/library.json` (copy a similar one: muscles, equipment and how the weight is logged are kept there).

## Inside

`src/document.swift` reads the documents, `rig.swift` poses the figure, `equipment.swift` builds what it holds, `gym.swift` the benches, cable stations and machines (pads are fitted to the body, weights go up with the movement), `special.swift` the machines with a name of their own and the smaller things in the room, `shader.swift` has the light and the colours, `job.swift` checks and writes `info.json` and the overview, `main.swift` makes the pictures. `body.bin` is made from MakeHuman's CC0 base mesh.
