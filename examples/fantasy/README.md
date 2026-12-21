# Fantasy fiction

| GPU | Model | Size |
|-----|-------|------|
| 8 GB | `gemma4:e4b` | 6.6 GB |
| 6 GB | `gemma4:e2b` (change the `FROM` of the Modelfile) | 4.6 GB |

Gemma 4 writes good Portuguese for its size. The settings are in
[`models/storyteller.Modelfile`](../../models/storyteller.Modelfile):
temperature 1 (varied prose; for fiction a low temperature makes it repetitive),
16k of context, and a narrator system prompt that ends each scene with three options.

```bash
docker compose exec ollama ollama pull gemma4:e4b
```

## Scripts

```bash
bin/example fantasy/world.rb "uma cidade construída nas costas de uma tartaruga gigante"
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
docker compose exec ollama ollama create storyteller -f /models/storyteller.Modelfile
```

Pick `storyteller` and write "Comece a aventura".

## Tips

- Thinking is off in the scripts (`think: false`): reasoning does not make the
  prose better and costs time.
- To tune the style, edit the `SYSTEM` of the Modelfile (first person, darker,
  for children...) and run the scripts again: they read it every time.
