# Images

Ollama does not generate images, so this example adds
[ComfyUI](https://github.com/comfyanonymous/ComfyUI) as an optional service
(`--profile media`), with [Z-Image-Turbo](https://huggingface.co/Tongyi-MAI/Z-Image-Turbo)
(Tongyi-MAI, Apache 2.0): a distilled model that makes a 1024×1024 image in 8 steps.

| File | Size | Why this one |
|------|------|--------------|
| `z_image_turbo_int8_convrot.safetensors` (image model) | 6.2 GB | int8 instead of the 12.3 GB bf16 |
| `qwen_3_4b_fp8_mixed.safetensors` (text encoder) | 5.6 GB | fp8 instead of 8 GB; used only at the start, then moved off the GPU |
| `ae.safetensors` (VAE) | 0.3 GB | |

They are the files of ComfyUI's official "Z-Image-Turbo Int8" template.
ComfyUI loads one part at a time and moves the others to RAM, so the peak is
around the 6.2 GB of the image model: it fits 8 GB; on 6 GB set
`COMFYUI_ARGS=--lowvram` in `.env`.

## Setup

```bash
bin/comfyui-download image                 # ~12 GB into comfyui/models, resumable
docker compose --profile media up -d       # ComfyUI on http://localhost:8188 (CUDA, ROCm or CPU image by bin/setup)
```

The ComfyUI images are [`yanwk/comfyui-boot`](https://github.com/YanWenKun/ComfyUI-Docker):
`cu132-slim` for NVIDIA RTX 20xx/GTX 16xx and newer, `cu126-slim` for GTX 10xx
and older (CUDA 13 dropped them; `bin/setup` picks it), `rocm6` for AMD (its author's
recommendation for RDNA2 cards like the RX 6600M) and `cpu` without a GPU
(minutes per image). They are big (6–8 GB) and the first start installs more.

## Sharing one GPU with Ollama

Ollama keeps a model in GPU memory for 5 minutes after using it, and ComfyUI
keeps its models until told otherwise: on an 8 GB card they do not fit
together. So `--expandir` asks Ollama to unload the text model right after
writing the prompt (`keep_alive: 0`), and the script asks ComfyUI to unload its
models after saving the image (`POST /free`). `--manter` skips the second step
when you are generating many images in a row and not using Ollama meanwhile.
A chat open in Open WebUI also holds a model: `docker compose exec ollama ollama ps`
shows what is loaded and `ollama stop <model>` frees it.

## Script

```bash
bin/example image/gerar_imagem.rb "a lighthouse on a cliff at sunset, watercolor"
bin/example image/gerar_imagem.rb --expandir "um gato astronauta"     # qwen3:8b writes the detailed prompt
bin/example image/gerar_imagem.rb --tamanho 768 --seed 42 "a red bicycle in the rain"
```

The workflow is [`workflows/z_image_turbo_int8.json`](workflows/z_image_turbo_int8.json)
in ComfyUI's API format; the script changes the prompt (node 27), the size
(13) and the seed (3), queues it with [`lib/comfyui.rb`](../lib/comfyui.rb)
(`POST /prompt`, waits on `/history`, downloads from `/view`) and saves
`imagem-<seed>.png`. `--expandir` is the trick for small image models: they
follow long, concrete prompts much better than short ideas, and a text model
writes those well.

## In Open WebUI

*Admin Panel → Settings → Images*: engine ComfyUI, URL `http://comfyui:8188`,
upload `workflows/z_image_turbo_int8.json` and map the nodes: prompt → `27`
(`text`), model → `28` (`unet_name`), width and height → `13`, steps and seed → `3`.
Then the image button appears in the chat.

## Not checked yet

Written without a GPU: the script is tested against a fake ComfyUI, and the
workflow follows the official template node by node, but it did not run. On
the RX 6600M (ROCm 6, RDNA2) the int8 model may not have fast kernels; if it
fails or crawls, try the bf16 file (12.3 GB, change node 28) with `--lowvram`.
