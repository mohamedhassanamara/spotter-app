# Your job: describe exercises so the tool can draw them

Work in `tool/exercise_media/`. The files `library/01.yaml` to `library/25.yaml` hold every exercise of the app, 50 in a file. Each one already has its id, name, other names, muscles and steps. What is missing is **the movement**. You write that.

Read these first, completely:

1. `TEMPLATE.yaml`: every line you can use and every word the tool knows. Other words do not work.
2. `EXAMPLES.yaml`: 73 finished exercises of every kind. Always start from the nearest one and change it.

## For each exercise with a `waiting for:` line

1. Read its name, other names, steps and the comment `# the app says: …` (the equipment). Decide what the movement really is. The name counts most: some steps are too general.
2. Fill in `body` and `equipment`, add what it needs (`on`, `bench angle`, `handle`, `pulls from height`, `machine moves`, `camera` …), and write `start` and `end`. Leave out every line you don't need. Leave out `machine turns at`.
3. Take out the `waiting for:` line.

Rules:

- **Never change an `id`.** People's workout history hangs on it. Don't add, remove, rename or reorder exercises.
- Leave `name`, `other names`, `muscles` and `steps` as they are. If one is clearly wrong, don't change it: put it in your report.
- Don't touch exercises that have no `waiting for:` line. They are finished.
- Two exercises that differ (grip, angle, one arm, stance) must look different. Don't copy one movement to all of them.
- Pick the camera that shows the movement and the main muscle: mostly `left`; `front` for movements out to the side; `back` or `back left` for pulldowns and the back.
- Three steps are right for nearly everything. Use `middle` or `positions` only when the way between is not a straight one.
- If the tool can't show an exercise, keep it waiting and say why: `waiting for: a sled to push`. Don't draw something that is wrong.
- Change only files in `library/`. Don't change the tool, and don't commit.

## Check your work, one file at a time

Run these from the project's main folder:

```bash
tool/exercise_media/images.sh --check tool/exercise_media/library/01.yaml
```

Correct every `PROBLEM`. Then draw them:

```bash
tool/exercise_media/images.sh tool/exercise_media/library/01.yaml
```

**Look at every picture**: `build/exercise_media/<id>/positions.webp`. A document without mistakes can still show the wrong movement. Ask yourself:

- Would someone who trains recognise this exercise without its name?
- Is the start the start, and the end the end?
- Are the grip, the bench angle and the side the cable comes from right?
- Does a weight, a bar or an arm go through the body? Look twice at everything under `LOOK AT THESE`.

Correct it and draw it again until it is right. Only then start the next file.

## Report after each file

How many are finished, which are still waiting and why, and which pictures you are not sure about.
