# Examples for modest hardware

Each folder is one kind of task, with the models that fit a **4–8 GB GPU**
(the RX 6600M and RTX 4050 laptops this project was tested on, a GTX 1080 or
1060), Modelfiles with the settings for that task, and Ruby scripts to try it.

## Models per GPU

Each Modelfile in [`models/`](../models) has the model for an 8 GB GPU in `FROM`
and a smaller one for each tier. `bin/setup` writes your tier (`MODEL_TIER` in
`.env`) and `bin/example` passes it to the scripts:

| Modelfile | Used by | `8gb` | `6gb` | `4gb` (or CPU) |
|-----------|---------|-------|-------|----------------|
| `assistant` | hello, podcast, image and video prompts | `qwen3:8b` | `qwen3:8b` | `qwen3:4b` |
| `code-reviewer` | code | `qwen2.5-coder:7b` | `qwen2.5-coder:7b` | `qwen2.5-coder:3b` |
| `storyteller` | fantasy | `gemma4:e4b` | `gemma4:e2b` | `gemma4:e2b` |
| `science-writer` | science | `qwen3:8b` | `qwen3:8b` | `qwen3:4b` |
| `essay-grader` | essay | `gemma4:e4b` | `gemma4:e2b` | `gemma4:e2b` |

`MODEL_TIER=4gb bin/example hello.rb` tries another tier once. Open WebUI and
`ollama run` use models created in Ollama: `bin/example create_models.rb`
creates `storyteller`, `essay-grader`... with your tier's model (pull the base
models first; it says which are missing).

## Categories

| Category | Folder | Models (8 GB / smaller tiers) | Memory |
|----------|--------|--------|--------|
| Code: review, commit messages | [`code/`](code/README.md) | `qwen2.5-coder:7b` / `3b` | 4.7 / 1.9 GB |
| Fantasy fiction: worlds, interactive adventure | [`fantasy/`](fantasy/README.md) | `gemma4:e4b` / `e2b` | 6.6 / 4.6 GB |
| Scientific text: answers grounded on your sources, with citations | [`science/`](science/README.md) | `qwen3:8b` / `4b` + `nomic-embed-text` | 5.2 / 2.5 + 0.3 GB |
| Essay (ENEM rubric): essay prompts and grading on the 5 competencies | [`essay/`](essay/README.md) | `gemma4:e4b` / `e2b` | 6.6 / 4.6 GB |
| Audio: speech, transcription, translation, a narrated podcast | [`audio/`](audio/README.md) | `lfm3-audio` | 1.7 GB |
| Images: text to image, prompt expansion | [`image/`](image/README.md) | Z-Image-Turbo int8 on ComfyUI | 6.2 GB (+5.6 GB encoder, swapped) |
| Video: short text-to-video clips | [`video/`](video/README.md) | Wan 2.1 T2V 1.3B on ComfyUI | 2.8 GB (+6.7 GB encoder, swapped) |

## Running

Start the services (see the main README), pull the models of the category
(each folder's README says which) and run a script through `bin/example`,
which uses the Ruby client's gems:

```bash
bin/example hello.rb "Why is the sky blue?"
```

The scripts talk to `localhost:11434`; set `OLLAMA_HOST=host:port` for another
Ollama. They need Ruby 4 on your machine (`ruby-ollama/.ruby-version`) and a
`bundle install` in `ruby-ollama/` once.

`bin/check` shows which models of your tier are missing and how fast each one
runs here (see the main README).

Each script unloads the models it no longer needs, so a modest GPU holds one
at a time (`docker compose exec ollama ollama ps` shows what is loaded).

A "Memory" column says how much the model needs; above the GPU memory Ollama
splits it between GPU and CPU, which works but is slower (see "Muse Glimmer on
modest hardware" in the main README for the general tricks).
