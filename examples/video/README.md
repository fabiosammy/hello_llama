# Video

Video is the heaviest task here, and the one where a modest GPU shows most.
This example uses [Wan 2.1 T2V 1.3B](https://huggingface.co/Wan-AI/Wan2.1-T2V-1.3B)
(Apache 2.0) on the same ComfyUI as [`image/`](../image/README.md): its authors
say it needs 8.19 GB of GPU memory for 480p and takes about 4 minutes for 5
seconds on an RTX 4090. A laptop GPU is several times slower, so the default
here is a short clip: **832×480, 33 frames (2 s at 16 fps), 30 steps**.

| File | Size |
|------|------|
| `wan2.1_t2v_1.3B_fp16.safetensors` (video model) | 2.8 GB |
| `umt5_xxl_fp8_e4m3fn_scaled.safetensors` (text encoder, used only at the start) | 6.7 GB |
| `wan_2.1_vae.safetensors` | 0.3 GB |

These are the files of ComfyUI's official "Wan 2.1 text to video" template, and
the workflow follows it node by node (shift 8, `uni_pc`, cfg 6, Wan's
recommended negative prompt), saving a WebM instead of an MP4.

## Setup

```bash
bin/comfyui-download video                 # ~10 GB into comfyui/models, resumable
docker compose --profile media up -d       # see image/README.md for the ComfyUI images
```

On a 6 GB GPU set `COMFYUI_ARGS=--lowvram` in `.env` and `docker compose --profile media up -d` again.

## Script

```bash
bin/example video/generate_video.rb "a fox running through a snowy forest, tracking camera"
bin/example video/generate_video.rb --expand "a paper boat drifting down a river"
bin/example video/generate_video.rb --frames 17 --steps 20 "waves on a beach at sunset"   # quick test
```

Saves `video-<seed>.webm`. The frame count must be 4n+1 (17, 33, 49, 81: 81
is the model's 5 s). Fewer frames and steps are the two knobs that cut time
the most; the resolution of the 1.3B model should stay at 832×480 (or 480×832).

## Expectations

- Minutes per clip, not seconds. Start with `--frames 17 --steps 20` to
  check that it works, then go up.
- Small video models are best at simple scenes with one clear movement and a
  camera instruction. Text in the image, hands and fast action are weak.
- Written without a GPU: tested against a fake ComfyUI, not run on the
  laptops. On the RX 6600M (ROCm 6) video is where ROCm is least tested.
