# Fantasy fiction

| GPU | Model | Size |
|-----|-------|------|
| 8 GB | `gemma4:e4b` | 6.6 GB |
| 6 GB, 4 GB or CPU (`MODEL_TIER=6gb` or `4gb`) | `gemma4:e2b` | 4.6 GB |

Gemma 4 writes well for its size, in many languages. The settings are in
[`models/storyteller.Modelfile`](../../models/storyteller.Modelfile):
temperature 1 (varied prose; for fiction a low temperature makes it repetitive),
16k of context, and a narrator system prompt that ends each scene with three options.

```bash
bin/pull gemma4:e4b   # or bin/pull: the models of your MODEL_TIER
```

## Scripts

```bash
bin/example fantasy/world.rb "a city built on the back of a giant turtle"
bin/example fantasy/adventure.rb
```

- `world.rb` asks for **structured output**: a JSON schema with the world's
  name, magic, regions, factions, conflict and protagonist. Saves `world.json`.
- `adventure.rb` is a choose-your-own-adventure in the terminal, streamed. It
  keeps the chat history but only the last 8 turns: small models lose the
  thread in long contexts, and the context costs memory. The world stays
  pinned at the start, so names and facts are kept.

## In Open WebUI

```bash
bin/example create_models.rb   # creates storyteller (and the others) with your MODEL_TIER's model
```

Pick `storyteller` and write "Start the adventure".

## Tips

- Thinking is off in the scripts (`think: false`): reasoning does not make the
  prose better and costs time.
- To tune the style, edit the `SYSTEM` of the Modelfile (first person, darker,
  for children...) and run the scripts again: they read it every time.
