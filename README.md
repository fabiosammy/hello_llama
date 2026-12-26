# WebUi

<img src="./readme/webui-screenshot.png">

# Requirements

* Tested on a laptop with an AMD GPU, the Radeon RX 6600M.
* Tested on a laptop with an NVIDIA GPU, the RTX 4050
* At least 100GB of free space
* Versions: Ollama `0.40.25`, Open WebUI `v0.14.3` (pinned in the compose files)

Take a look on the presentation about this project:
* [Google Slides](https://docs.google.com/presentation/d/16DHr4MDp82253BK_NwK5WyROz9VydePBUGW5eSJQvqg/edit?usp=sharing)
* [Youtube video](https://www.youtube.com/live/2p0q78q7DuQ)

# Installing

`docker-compose.yaml` runs everything on the CPU (slow, but works anywhere). For a GPU, an override file goes on top of it:

- For NVIDIA: `docker-compose-nvidia.yaml` (prepare the environment below first)
- For AMD: `docker-compose-amd.yaml` (ROCm; for a card other than an RDNA2 like the RX 6600M, set `HSA_OVERRIDE_GFX_VERSION` in `.env`)

`bin/setup` detects the GPU and writes the choice (`COMPOSE_FILE`) to `.env`, so every command below is just `docker compose ...`.

<img src="https://upload.wikimedia.org/wikipedia/sco/thumb/2/21/Nvidia_logo.svg/351px-Nvidia_logo.svg.png?20150924223142" width="50" heigth="50"> If you use NVIDIA, prepare your environment:

1. Configure the repository

```bash
curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey \
    | sudo gpg --dearmor -o /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg
curl -s -L https://nvidia.github.io/libnvidia-container/stable/deb/nvidia-container-toolkit.list \
    | sed 's#deb https://#deb [signed-by=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg] https://#g' \
    | sudo tee /etc/apt/sources.list.d/nvidia-container-toolkit.list
sudo apt-get update
```

2. Install the NVIDIA Container Toolkit packages

```bash
sudo apt-get install -y nvidia-container-toolkit
```

3. Configure Docker to use Nvidia driver

```bash
sudo nvidia-ctk runtime configure --runtime=docker
sudo systemctl restart docker
```
4. If you encounter the

`no nvidia devices detected by library /usr/lib/x86_64-linux-gnu/libcuda.so`

you can solve by editing `/etc/nvidia-container-runtime/config.toml` as:

```bash
sudo nano  /etc/nvidia-container-runtime/config.toml
```

change `no-cgroups = false`

save the file and restart docker:

```bash
sudo systemctl restart docker
```

more about it: https://github.com/ollama/ollama/issues/6840

5. Older cards (GTX 10xx "Pascal" like the GTX 1060 6 GB and GTX 1080 8 GB, and GTX 9xx):

* Ollama uses them with driver **570 or newer**, and **580 is the last driver branch NVIDIA ships for them**: stay on 570–580.
* CUDA 13 no longer supports them, so ComfyUI (images and video) needs its CUDA 12.6 image: `bin/setup` reads the GPU's compute capability and picks it (`COMFYUI_IMAGE` in `.env`).
* They have no fast FP16, bf16 or int8/fp8 units: text models run well (Ollama's quantized kernels use the int8 dot product Pascal has), image and video models run slowly.

Now you can run the project

First, create the `.env` file: it picks the compose files for your GPU and generates the Open WebUI secret key (it signs the logins, so it must not change between restarts):

```bash
bin/setup          # detects the GPU; or: bin/setup amd | nvidia | cpu
```

It also shows the GPU, its memory, compute capability and driver, the RAM and the free disk, and warns about known problems (an old driver, a GPU CUDA 13 no longer supports). Then it fits the setup to the GPU memory:

* `MODEL_TIER`: `8gb`, `6gb` or `4gb` (a 4 GB GPU or the CPU). Each Modelfile in `models/` has its 8 GB model in `FROM` and a smaller one per tier (`# tier 6gb: gemma4:e2b`); the examples use the model of your tier, and `bin/setup` lists them with the command to pull them.
* Under 9 GB and on the CPU, Ollama's memory savers: `OLLAMA_NUM_PARALLEL=1` (every parallel request gets its own context memory), flash attention and a `q8_0` K/V cache (half the memory of the context, little quality loss); `bin/check` confirms Ollama got them.
* On 6 GB or less, `COMFYUI_ARGS=--lowvram` for images and video.

Running it again keeps the key and every value you set by hand, and updates the rest.

Then, spin up the services, ollama and open-webui:

```bash
docker compose up
```

Now, in a new terminal, connect to the ollama container, and then download the models that you need, we recommend the combination below:

```
docker compose exec ollama bash
ollama pull qwen3:8b
ollama pull qwen2.5-coder:1.5b-base
ollama pull nomic-embed-text:v1.5
```

The qwen3 model for chat (about 5GB, fits a 6GB/8GB laptop GPU), the qwen2.5-coder base model for autocomplete and the nomic-embed-text model for embeddings (an approach to reduce the complexity).
If you have more VRAM, try `qwen3:14b` or `gemma4:12b` for chat and `qwen2.5-coder:7b-base` for autocomplete.

You can check more models here: [https://ollama.com/library](https://ollama.com/library)

Then check the machine with the services running:

```bash
bin/check          # or: bin/check qwen3:4b gemma4:e2b   or: MODEL_TIER=4gb bin/check
```

It says whether Ollama answers and runs with the memory savers of `.env` (from its log: it warns when the container was not recreated after a change, or when the GPU does not support flash attention), which models of your `MODEL_TIER` are missing, and, for each pulled one, the load time, the prompt and answer speed in tokens per second, and how much of it fits in the GPU at the context of its Modelfile (below 100%, the rest runs on the CPU). It also tries the embeddings, the voice and ComfyUI when they are there. It unloads the loaded models first, to measure one model at a time, and exits 1 when something fails.

Then, go to [http://localhost:8080](http://localhost:8080) and setup your account and then start using ollama after selecting the model on the list in the left upper corner.

Also, check the `continue-config.yaml` file in the root of this repo for more information about how to configure the continue extension.
Copy it to `~/.continue/config.yaml` (the old `config.json` format is deprecated by Continue).
To keep the code local, also turn off the Continue telemetry in the extension settings.
You can grab more information about the continue integration with ollama [here](https://ollama.com/blog/continue-code-assistant) and [here](https://www.continue.dev/)

# Deepseek variance

The openai breaker, easy:

```bash
docker compose exec ollama bash
ollama pull deepseek-r1:8b
exit
```

The continue will list the new model in the vscode. Or you could just try it our in the container

```bash
docker compose exec ollama bash
ollama run deepseek-r1:8b
>>> Send a message (/? for help)
>>> Hey, can you give me a ruby example on how to interact with the ollama api?
...
>>> /bye
exit
```

# Muse Glimmer 1.5 (a big model)

[Muse Glimmer 1.5](https://ollama.com/library/muse-glimmer-1.5) is Meta's open model (Apache 2.0) for coding and agents: 30B parameters, image input, tool calling, reasoning effort levels (`low`, `medium`, `high`, `xhigh` by default) and up to 1M tokens of context. It needs Ollama `0.40.25` or newer.

It is made for a **24 GB GPU or a 32 GB Mac** (19 GB download). On the 6–8 GB laptop GPUs it still runs, with Ollama splitting it between GPU and CPU, but it needs about 24 GB of RAM + VRAM and it is dense (all 30B parameters work on every token), so expect a few tokens per second.

```bash
docker compose exec ollama ollama pull muse-glimmer-1.5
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
3. **Halve the context cache**: `OLLAMA_FLASH_ATTENTION=1` and `OLLAMA_KV_CACHE_TYPE=q8_0` in `.env` (`bin/setup` sets them on GPUs under 9 GB), then `docker compose up -d`. Small gain for this model (32k of context ≈ 0.2 GB in q8), bigger for others, and it applies to every model.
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

The GitHub Actions CI (`.github/workflows/ci.yml`) runs these tests (`bin/check` against a fake Ollama) and checks the compose files and `bin/setup`.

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

Dependabot (`.github/dependabot.yml`) opens a PR when there are new versions of the images in the compose files and of the Ruby gems.
Read the release notes before merging an Open WebUI upgrade, and follow the "Upgrading" steps above.

# Troubleshooting

* you can check the files on [https://github.com/open-webui/open-webui](https://github.com/open-webui/open-webui) to see if anythings there help you own setup

# TODO:

* Detect the AMD GFX version for `HSA_OVERRIDE_GFX_VERSION` in `bin/setup` (today it assumes RDNA2).

