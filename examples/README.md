# Examples for modest hardware

Each folder is one kind of task, with the models that fit a **6–8 GB laptop GPU**
(the RX 6600M and RTX 4050 this project was tested on), Modelfiles with the
settings for that task, and Ruby scripts to try it.

| Category | Folder | Models | Memory |
|----------|--------|--------|--------|
| Code: review, commit messages | [`code/`](code/README.md) | `qwen2.5-coder:7b` | 4.7 GB |
| Fantasy fiction: worlds, interactive adventure | [`fantasy/`](fantasy/README.md) | `gemma4:e4b` (8 GB) / `gemma4:e2b` (6 GB) | 6.6 / 4.6 GB |
| Scientific text: answers grounded on your sources, with citations | [`science/`](science/README.md) | `qwen3:8b` + `nomic-embed-text` | 5.2 + 0.3 GB |
| Essay (ENEM *redação*, in Portuguese): topics and grading on the 5 competencies | [`redacao/`](redacao/README.md) | `gemma4:e4b` (8 GB) / `gemma4:e2b` (6 GB) | 6.6 / 4.6 GB |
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

Each script unloads the models it no longer needs, so a modest GPU holds one
at a time (`docker compose exec ollama ollama ps` shows what is loaded).

A "Memory" column says how much the model needs; above the GPU memory Ollama
splits it between GPU and CPU, which works but is slower (see "Muse Glimmer on
modest hardware" in the main README for the general tricks).
