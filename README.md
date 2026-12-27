# hello_llama

Local language models on a modest machine: [Ollama](https://ollama.com) and [Open WebUI](https://github.com/open-webui/open-webui) by docker compose, [Continue](https://www.continue.dev/) in the editor, a small Ruby client and examples by task (code, fiction, scientific text, essays, audio, images, video) sized for **4–8 GB GPUs**.

<img src="./readme/webui-screenshot.png">

# What it is, and what it is not

hello_llama is a hands-on guide in a repository. It takes one machine with a modest GPU (NVIDIA or AMD) from the install to choosing a model. It measures that machine with `bin/check` and `bin/compare`, and it shows real tasks with settings sized for 4–8 GB. The code is small on purpose: read it, copy what you need, change it.

It is not:

* **A platform with many services.** There is one stack: Ollama and Open WebUI, plus ComfyUI and voice when you turn them on. To swap backends (llama.cpp, vLLM) and frontends with one command, use [Harbor](https://github.com/av/harbor).
* **An automation or RAG platform.** It has no workflows, vector database or agents. For those, see [n8n's self-hosted AI starter kit](https://github.com/n8n-io/self-hosted-ai-starter-kit) or [local-ai-packaged](https://github.com/coleam00/local-ai-packaged) (n8n, Supabase, Qdrant, Flowise, Langfuse...).
* **A desktop app.** It needs a terminal and Docker on Linux. Without them, try [LM Studio](https://lmstudio.ai), which tells you whether a model fits before you download it, [Jan](https://jan.ai), or [AnythingLLM](https://anythingllm.com) for chatting with your documents.
* **A server for other people.** It is one person's machine: the ports listen on localhost, and the Ollama API has no authentication (see [Security](#security)).
* **A Ruby gem.** `ruby-ollama` is one small file on top of httparty, and it covers only what the examples use. For a complete client, use [ollama-ruby](https://github.com/flori/ollama-ruby). For one API over many providers, Ollama included, use [RubyLLM](https://rubyllm.com).
* **A benchmark or a leaderboard.** `bin/check` and `bin/compare` measure your machine on your tasks, so the numbers do not carry over to other machines. To guess before you download or buy:
  * VRAM calculators such as [modelfit.io](https://modelfit.io) or [llmhardware.io](https://www.llmhardware.io).
  * Speed across GPUs: [LocalScore](https://www.localscore.ai) or [geerlingguy/ai-benchmarks](https://github.com/geerlingguy/ai-benchmarks).

# Quick start

```bash
bin/setup                          # detects the GPU and writes .env
docker compose up -d               # Ollama and Open WebUI
(cd ruby-ollama && bundle install) # once: the gems of the scripts below
bin/pull                           # the models of your GPU's tier
bin/check                          # is it working, and how fast
bin/example hello.rb "Why is the sky blue?"
```

Then open [http://localhost:8080](http://localhost:8080), create your account and pick a model in the upper left corner. For the editor, see [Continue](#continue).

On NVIDIA, install the container toolkit first ([NVIDIA](#nvidia)). The scripts need Ruby 4 (`ruby-ollama/.ruby-version`); without it, pull the models `bin/setup` lists with `docker compose exec ollama ollama pull <model>`.

# Requirements

* Docker with the compose plugin, on Linux.
* At least 100 GB of free disk (the models live in `ollama/`).
* A GPU helps a lot but is optional: everything runs on the CPU, slowly.
* Only for `bin/compare`: Node.js 20 or newer (`npx`).
* Tested on laptops with an AMD Radeon RX 6600M and an NVIDIA RTX 4050; tuned for a GTX 1060 6 GB and a GTX 1080 8 GB too.
* Versions: Ollama `0.40.25`, Open WebUI `v0.14.3` (pinned in the compose files).

Take a look on the presentation about this project:
* [Google Slides](https://docs.google.com/presentation/d/16DHr4MDp82253BK_NwK5WyROz9VydePBUGW5eSJQvqg/edit?usp=sharing)
* [Youtube video](https://www.youtube.com/live/2p0q78q7DuQ)

# Setup

## bin/setup

`docker-compose.yaml` runs everything on the CPU (slow, but works anywhere). For a GPU, an override file goes on top of it: `docker-compose-nvidia.yaml` or `docker-compose-amd.yaml` (ROCm). `bin/setup` detects the GPU and writes the choice (`COMPOSE_FILE`) to `.env`, so every command is just `docker compose ...`:

```bash
bin/setup          # detects the GPU; or: bin/setup amd | nvidia | cpu
```

It shows the GPU, its memory, compute capability and driver, the RAM and the free disk, warns about known problems (an old driver, a GPU CUDA 13 no longer supports), generates the Open WebUI secret key (`WEBUI_SECRET_KEY`: it signs the logins, so it must not change between restarts) and fits the setup to the GPU:

* `MODEL_TIER`: `8gb`, `6gb` or `4gb` (a 4 GB GPU or the CPU). Each Modelfile in `models/` has its 8 GB model in `FROM` and a smaller one per tier (`# tier 6gb: gemma4:e2b`); the examples, `bin/pull` and `bin/check` use the model of your tier. The table is in [`examples/README.md`](examples/README.md#models-per-gpu).
* Under 9 GB and on the CPU, Ollama's memory savers: `OLLAMA_NUM_PARALLEL=1` (every parallel request gets its own context memory), flash attention and a `q8_0` K/V cache (half the memory of the context, little quality loss); `bin/check` confirms Ollama got them.
* On 6 GB or less, `COMFYUI_ARGS=--lowvram` for images and video.
* NVIDIA: the ComfyUI image for the GPU's CUDA version (`COMFYUI_IMAGE`). AMD: `HSA_OVERRIDE_GFX_VERSION` from the GPU's GFX version.

Running it again keeps the key and every value you set by hand, and updates the rest. After changing `.env`, `docker compose up -d` recreates the containers that use it.

## NVIDIA

Install the NVIDIA Container Toolkit, so Docker can hand the GPU to the containers:

1. Configure the repository

```bash
curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey \
    | sudo gpg --dearmor -o /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg
curl -s -L https://nvidia.github.io/libnvidia-container/stable/deb/nvidia-container-toolkit.list \
    | sed 's#deb https://#deb [signed-by=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg] https://#g' \
    | sudo tee /etc/apt/sources.list.d/nvidia-container-toolkit.list
sudo apt-get update
```

2. Install the packages

```bash
sudo apt-get install -y nvidia-container-toolkit
```

3. Configure Docker to use the NVIDIA runtime

```bash
sudo nvidia-ctk runtime configure --runtime=docker
sudo systemctl restart docker
```

If Ollama then says `no nvidia devices detected by library /usr/lib/x86_64-linux-gnu/libcuda.so`, set `no-cgroups = false` in `/etc/nvidia-container-runtime/config.toml` and restart Docker (`sudo systemctl restart docker`). More about it: https://github.com/ollama/ollama/issues/6840

Older cards (GTX 10xx "Pascal" like the GTX 1060 6 GB and GTX 1080 8 GB, and GTX 9xx):

* Ollama uses them with driver **570 or newer**, and **580 is the last driver branch NVIDIA ships for them**: stay on 570–580.
* CUDA 13 no longer supports them, so ComfyUI (images and video) needs its CUDA 12.6 image: `bin/setup` reads the GPU's compute capability and picks it (`COMFYUI_IMAGE` in `.env`).
* They have no fast FP16, bf16 or int8/fp8 units: text models run well (Ollama's quantized kernels use the int8 dot product Pascal has), image and video models run slowly.

## AMD

ROCm runs only on the cards it lists. `bin/setup` reads the GPU's GFX version from `/sys/class/kfd` and sets `HSA_OVERRIDE_GFX_VERSION` in `.env`, so ROCm accepts a card it does not list as the closest one it does: the RX 6600M (gfx1032) runs as a gfx1030 (`10.3.0`), RDNA3 iGPUs like the 780M as a gfx1100 (`11.0.0`). On a laptop it takes the discrete GPU, not the one in the CPU. A card ROCm lists gets no override.

# Models

`bin/pull` downloads the models of your `MODEL_TIER`: the model of each Modelfile, `nomic-embed-text:v1.5` for embeddings (science search, Continue) and `lfm3-audio` for audio. It skips those already pulled and shows the progress. With names, it pulls those instead:

```bash
bin/pull                          # the models of your tier
bin/pull qwen2.5-coder:1.5b-base  # Continue's autocomplete model
MODEL_TIER=4gb bin/pull           # another tier
```

With more VRAM, try `qwen3:14b` or `gemma4:12b` for chat and `qwen2.5-coder:7b-base` for autocomplete. A reasoning model: `bin/pull deepseek-r1:8b`, then `docker compose exec ollama ollama run deepseek-r1:8b` (`/bye` leaves); Open WebUI and Continue list it too. More models: [https://ollama.com/library](https://ollama.com/library)

# Checking

With the services running:

```bash
bin/check          # or: bin/check qwen3:4b gemma4:e2b   or: MODEL_TIER=4gb bin/check
```

It says whether Ollama answers and runs with the memory savers of `.env` (from its log: it warns when the container was not recreated after a change, or when the GPU does not support flash attention), which models of your `MODEL_TIER` are missing, and, for each pulled one, the load time, the prompt and answer speed in tokens per second, and how much of it fits in the GPU at the context of its Modelfile (below 100%, the rest runs on the CPU). It also tries the embeddings, the voice and ComfyUI when they are there. It unloads the loaded models first, to measure one model at a time, and exits 1 when something fails.

# Comparing models

`bin/check` measures speed. To see which model answers better on your machine, `bin/compare` runs the tasks of the examples on several models with [promptfoo](https://www.promptfoo.dev) and shows the answers side by side:

```bash
bin/pull qwen3:4b gemma4:e2b llama3.2:3b     # the models, and qwen3:4b, the judge
bin/compare qwen3:4b gemma4:e2b llama3.2:3b  # a table in the terminal (no models: those of your MODEL_TIER)
bin/compare view                             # the answers side by side in the browser
```

* The tasks are in [`compare/tests.yaml`](compare/tests.yaml): a sum, a code review, an essay grade, a cited answer from the science sources, a fantasy scene, some of them in Portuguese. Each one runs with the system prompt and the parameters of its Modelfile in `models/`, through the Ruby client, the same as the examples (`compare/provider.rb`). Add your own tasks there: they say more about your use than any public benchmark.
* Each answer gets checks: plain ones (the right time, the three options of the scene, valid JSON for the essay) and `llm-rubric`, where a local model grades the answer. That judge is small (`qwen3:4b`, `GRADER=qwen3:8b bin/compare ...` for a better one), so read the answers yourself before choosing.
* One request at a time, so the times mean something; Ollama may still swap models between tasks when they do not fit together in the GPU.
* Everything stays on your machine: no telemetry and no sharing (`bin/compare` turns them off). Any `promptfoo eval` option works after the models, e.g. `bin/compare qwen3:4b --repeat 3`.

Other ways to compare:

* Speed of the weights alone, with llama.cpp: [`llama-bench`](https://github.com/ggml-org/llama.cpp/tree/master/tools/llama-bench) (prompt and generation tokens per second, at several context depths). Its numbers are higher than Ollama's on the same GPU: compare one tool with itself.
* Your own blind votes: the Arena model of [Open WebUI's evaluation](https://docs.openwebui.com/features/evaluation) picks a model at random for each answer and ranks them by your thumbs up or down.
* Standard benchmarks on local models: [Inspect](https://inspect.aisi.org.uk/providers.html) (`--model ollama/qwen3:4b`, with [inspect_evals](https://ukgovernmentbeis.github.io/inspect_evals/)) and EleutherAI's [lm-evaluation-harness](https://github.com/EleutherAI/lm-evaluation-harness) (generative tasks through Ollama's OpenAI API). Use `--limit`: a whole benchmark takes hours on a small GPU.
* Other people's numbers: [LocalScore](https://www.localscore.ai) compares GPUs, the [Open PT LLM Leaderboard](https://huggingface.co/spaces/eduagarcia/open_pt_llm_leaderboard) compares models in Portuguese (ENEM, OAB...).

# Open WebUI

[http://localhost:8080](http://localhost:8080): create your account (the first one is the admin) and pick a model in the upper left corner. To get the models of the examples there, with their settings and system prompts (`storyteller`, `essay-grader`, `code-reviewer`...), create them in Ollama with your tier's model:

```bash
bin/example create_models.rb
```

# Continue

`continue-config.yaml` configures the [Continue](https://www.continue.dev/) extension for VS Code and JetBrains: chat with any model Ollama has (`AUTODETECT`), autocomplete with `qwen2.5-coder:1.5b-base` and embeddings with `nomic-embed-text:v1.5`. Pull the autocomplete model (`bin/pull qwen2.5-coder:1.5b-base`) and copy the file to `~/.continue/config.yaml` (the old `config.json` format is deprecated by Continue). To keep the code local, also turn off the Continue telemetry in the extension settings. More about it [here](https://ollama.com/blog/continue-code-assistant) and [here](https://www.continue.dev/).

# Muse Glimmer 1.5 (a big model)

[Muse Glimmer 1.5](https://ollama.com/library/muse-glimmer-1.5) is Meta's open model (Apache 2.0) for coding and agents: 30B parameters, image input, tool calling, reasoning effort levels (`low`, `medium`, `high`, `xhigh` by default) and up to 1M tokens of context. It needs Ollama `0.40.25` or newer.

It is made for a **24 GB GPU or a 32 GB Mac** (19 GB download). On the 6–8 GB laptop GPUs it still runs, with Ollama splitting it between GPU and CPU, but it needs about 24 GB of RAM + VRAM and it is dense (all 30B parameters work on every token), so expect a few tokens per second.

```bash
bin/pull muse-glimmer-1.5
docker compose exec ollama ollama run muse-glimmer-1.5 --verbose   # prints the tokens/s
docker compose exec ollama ollama ps                               # how much went to the GPU
```

In Open WebUI pick it on the model list (you can attach screenshots); in Continue it shows up through `AUTODETECT` (keep the small coder model for autocomplete). From Ruby:

```ruby
require "base64"
api = OllamaAPI.new
api.chat([{ role: "user", content: "Explain this error",
            images: [Base64.strict_encode64(File.binread("error.png"))] }],
         model: "muse-glimmer-1.5", think: "low", options: { num_ctx: 32_768 }) do |chunk|
  print chunk["message"]["content"]
end
```

**Context size.** Ollama uses 4k tokens by default below 24 GB of VRAM, short for code. Raise it per request (`options: { num_ctx: 32_768 }`, or `/set parameter num_ctx 32768` in `ollama run`) or for every model with `OLLAMA_CONTEXT_LENGTH` in `.env` (then `docker compose up -d`). Each token of context costs this model roughly 13 KB of memory (estimate from its config, f16 cache): 32k ≈ 0.4 GB, 128k ≈ 1.7 GB, the full 1M ≈ 14 GB.

## Muse Glimmer on modest hardware

No version fits a 6–8 GB GPU: the smallest quantization is 10.7 GB. But it can get lighter and answer sooner. From the biggest gain to the smallest:

1. **Lower the reasoning effort.** The default, `xhigh`, writes a long reasoning before each answer, and every token is slow on a small GPU. Use `think: "low"` (Ruby) or `"think": "low"` (API). It costs no memory.
2. **Use the lite model** (`models/muse-glimmer-lite.Modelfile`): a 3-bit quantization from [unsloth](https://huggingface.co/unsloth/Muse-Glimmer-1.5-30B-GGUF) (UD-IQ3_XXS, Apache 2.0) with only the weights: 13.1 GB instead of the 19 GB of the official package, which also carries the vision projector (1.7 GB) and a draft model (1.9 GB). It keeps the official prompt format and parser, so tools and reasoning levels work; it loses image input. Below 3 bits the quality drops a lot for code; with more memory, `UD-Q3_K_XL` (14.1 GB) is a bit better.

   ```bash
   curl -L -C - -o models/Muse-Glimmer-1.5-30B-UD-IQ3_XXS.gguf \
     https://huggingface.co/unsloth/Muse-Glimmer-1.5-30B-GGUF/resolve/main/Muse-Glimmer-1.5-30B-UD-IQ3_XXS.gguf
   docker compose up -d   # mounts ./models in the ollama container
   docker compose exec ollama ollama create muse-glimmer-lite -f /models/muse-glimmer-lite.Modelfile
   docker compose exec ollama ollama show muse-glimmer-lite   # capabilities: completion, tools, thinking
   docker compose exec ollama ollama run muse-glimmer-lite --verbose
   ```

   `ollama create` copies the weights into `ollama/`, so you can delete the `.gguf` in `models/` afterwards.
3. **Halve the context cache**: `OLLAMA_FLASH_ATTENTION=1` and `OLLAMA_KV_CACHE_TYPE=q8_0` in `.env` (`bin/setup` sets them on GPUs under 9 GB), then `docker compose up -d` (`bin/check` confirms Ollama got them). Small gain for this model (32k of context ≈ 0.2 GB in q8), bigger for others, and it applies to every model.
4. **The draft model** of the official package speeds up the generation (it guesses tokens the big model only checks) but takes 1.9 GB. Which is better on your machine, only measuring says: turn it off with `/set parameter draft_num_predict 0` in `ollama run`, or `options: { draft_num_predict: 0 }` from Ruby, and compare the tokens/s of `--verbose`.
5. **The machine**: what runs on the CPU is limited by the RAM speed, since each token reads all the weights. 32 GB of RAM, dual channel, plugged in, performance mode, and close the browser (it uses the GPU too).

For daily interactive use, two better options: run it on a machine with a 24 GB GPU or a 32 GB Mac and reach it through an SSH tunnel (the ports listen only on localhost):

```bash
ssh -N -L 11434:localhost:11434 user@big-machine
```

or use a mixture-of-experts model, which reads only a part of its weights per token and suffers less on the CPU (e.g. `qwen4:35b-a3b`, 3B active parameters).

# Ruby example

The `ruby-ollama` folder has a tiny client for the Ollama API (Ruby 4, see `.ruby-version`):

```bash
cd ruby-ollama
bundle install
bundle exec irb -r ./ollama_api.rb
```

```ruby
api = OllamaAPI.new
api.ask("Why is the sky blue?")["response"]
api.chat([{ role: "user", content: "Hi!" }])["message"]["content"]
api.ask("What is 17 * 23?", think: true)["thinking"] # reasoning models only
api.list_models
api.ask("Hi", system: "Answer like a pirate.")
api.ask("List 3 colors", format: { type: "array", items: { type: "string" } }) # structured output
api.embed(["first text", "second text"])                          # one vector per text

# streaming: pass a block, each piece is printed as it arrives
api.ask("Tell me a short story") { |chunk| print chunk["response"] }
api.chat([{ role: "user", content: "Hi!" }]) { |chunk| print chunk["message"]["content"] }
```

Tests (they use a fake Ollama, no GPU needed):

```bash
cd ruby-ollama
bundle exec ruby test/all.rb
```

The client uses `OLLAMA_HOST` (`host:port`), like the `ollama` CLI, when it is set.

# Examples by task

[`examples/`](examples/README.md) has one folder per kind of task, with the models that fit a 4–8 GB GPU (by `MODEL_TIER`), their settings and Ruby scripts to try them: `bin/example hello.rb`.

The GitHub Actions CI (`.github/workflows/ci.yml`) runs these tests (`bin/check` and `bin/compare` against a fake Ollama) and checks the compose files and `bin/setup`.

# Upgrading

Before changing the image versions, back up the data folders, Open WebUI migrates its database on start:

```bash
docker compose down
cp -a webui webui.bak
docker compose pull
docker compose up
```

The downloaded models (`ollama/`) are kept between versions.

# Security

* The ports (`11434` for the Ollama API and `8080` for the WebUI) listen only on `127.0.0.1`.
  The Ollama API has no authentication: if you open it to the network, anybody there can use your GPU.
  To reach the WebUI from another machine, change `127.0.0.1:8080:8080` to `8080:8080` on purpose.
* `.env` is git-ignored: never commit the secret key.

# Keeping it up to date

[Renovate](https://docs.renovatebot.com) (`renovate.json`) opens PRs when there are new versions:

* The images in the compose files, and the versions this README quotes: one PR a week.
* Ruby (`ruby-ollama/.ruby-version`) and the gems: one PR a month.
* The CI actions, the CI's Node and the promptfoo version of `bin/compare` (`examples/compare.rb`): one PR a month.

Its "Dependency Dashboard" issue lists everything that is out of date. Major versions come in PRs of their own.

It does not cover:

* The ComfyUI images. Their tags (`cpu`, `rocm6`, `cu132-slim`, `cu126-slim`) follow the latest build, so `docker compose pull` gets it.
* The models. A new model is a choice, not an update: see [Comparing models](#comparing-models).

To run it on a fork, install the [Renovate GitHub app](https://github.com/apps/renovate) on the repository. It is free, and Mend hosts it.

Read the release notes before merging an Open WebUI upgrade, and follow the "Upgrading" steps above.

# Troubleshooting

* **Ollama runs on the CPU** (`bin/check` shows `in GPU` at 0%, or `docker compose exec ollama ollama ps` says `100% CPU`): check that `COMPOSE_FILE` in `.env` has the GPU's override file (`bin/setup` again) and read `docker compose logs ollama` from the start. NVIDIA: the container toolkit and the `no-cgroups` fix above, and a driver of 570 or newer on GTX 10xx. AMD: `HSA_OVERRIDE_GFX_VERSION` (see [AMD](#amd)).
* **A model is slow**: when `bin/check` shows less than 100% in the GPU, the rest runs on the CPU. A smaller `MODEL_TIER`, a smaller `num_ctx`, or closing programs that use the GPU (the browser too) helps.
* **A change in `.env` did nothing**: `docker compose up -d` recreates the containers with it; `bin/check` warns when Ollama still runs with the old values.
* **Everybody was logged out of Open WebUI**: `WEBUI_SECRET_KEY` changed. Keep it stable (`bin/setup` never replaces it).
* **The disk is full**: the models are in `ollama/`. `docker compose exec ollama ollama list` shows them with their sizes, `docker compose exec ollama ollama rm <model>` removes one.
* Open WebUI problems: its issues and docs at [https://github.com/open-webui/open-webui](https://github.com/open-webui/open-webui).

# License

[MIT](LICENSE): the code, the scripts, the Modelfiles and the examples. The models, images and tools this project downloads have licenses of their own. Each model's page on [ollama.com/library](https://ollama.com/library) names its license.
