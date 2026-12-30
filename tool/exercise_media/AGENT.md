# Adding or correcting exercises

Work in `tool/exercise_media/`. The files `library/01.yaml` to `library/25.yaml` hold every exercise of the app, 50 in a file. Each document has its id, name, other names, muscles, steps and the movement the pictures are drawn from.

Read these first, completely:

1. `TEMPLATE.yaml`: every line you can use and every word the tool knows. Other words do not work.
2. `EXAMPLES.yaml`: finished exercises of every kind. Always start from the nearest one and change it.

## For each exercise

1. Read its name, other names, steps and its equipment. Decide what the movement really is. The name counts most: some steps are too general.
2. Fill in `body` and `equipment`, add what it needs (`on`, `bench angle`, `handle`, `pulls from height`, `machine moves`, `camera` …), and write `start` and `end`. Leave out every line you don't need. Leave out `machine turns at`.

Rules:

- **Never change an `id`.** People's workout history hangs on it. Don't remove or reorder exercises. A new one goes at the end of the last file, with `new exercise: yes`.
- The app shows `name`, `other names` and `steps`: change them only when they are wrong, and say so in your report.
- Touch only the exercises you were asked about.
- Two exercises that differ (grip, angle, one arm, stance) must look different. Don't copy one movement to all of them.
- Pick the camera that shows the movement and the main muscle: mostly `left`; `front` for movements out to the side; `back` or `back left` for pulldowns and the back.
- Three steps are right for nearly everything. Use `middle` or `positions` only when the way between is not a straight one.
- If the tool can't show an exercise, write what is missing, `waiting for: a sled to push`, and it is skipped. Don't draw something that is wrong.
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

When all are right: `python3 tool/exercise_media/to_app.py`.

## Report after each file

How many are finished, which are still waiting and why, and which pictures you are not sure about.
