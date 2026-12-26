# Essay (ENEM rubric)

Argumentative essay practice: the model creates essay prompts and grades on the
five competencies of ENEM (Brazil's national high school exam), from 0 to 200
each.

| GPU | Model | Size |
|-----|-------|------|
| 8 GB | `gemma4:e4b` | 6.6 GB |
| 6 GB, 4 GB or CPU (`MODEL_TIER=6gb` or `4gb`) | `gemma4:e2b` | 4.6 GB |

Gemma 4 is among the small models that write and understand many languages
best, so the essay can be in English, Portuguese or another language: the
feedback comes in the language of the essay. The settings are in
[`models/essay-grader.Modelfile`](../../models/essay-grader.Modelfile):
temperature 0.2 (similar grading every time) and a system prompt with the five
competencies.

```bash
bin/pull gemma4:e4b   # or bin/pull: the models of your MODEL_TIER
```

## Scripts

```bash
bin/example essay/topic.rb "the environment"            # a prompt with supporting texts -> topic.md
bin/example essay/grade.rb examples/essay/sample.txt "The challenges of digital inclusion for older people"
```

- `grade.rb` asks for **structured output**: a JSON with the five competencies,
  each with a score (only 0, 40, 80, 120, 160 or 200), the reason and what to
  do to improve. The script adds up the total, not the model (small models get
  sums wrong).
- `topic.rb` creates the prompt and asks for supporting texts **without
  statistics or survey names**: a small model would make the numbers up.
- `sample.txt` is an essay written for this example, to try the grading.

## Limits

- It is practice, not a prediction of the official score: a 4B parameter model
  is less consistent than the official graders. Grade twice and compare; if the
  scores vary a lot, read the reasons, which are the useful part.
- It does not see the answer sheet: the line rules (at least 7, at most 30) and
  identification rules are not checked. The script only warns when the text is
  very short.

## In Open WebUI

```bash
bin/example create_models.rb   # creates essay-grader (and the others) with your MODEL_TIER's model
```

Pick `essay-grader` and paste the essay. There the answer is free text (not the
script's JSON), but it follows the same competencies.
