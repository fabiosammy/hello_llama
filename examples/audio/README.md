# Audio: speech and transcription

| Use | Model | Size |
|-----|-------|------|
| Text to speech, speech to text, speech translation (18 languages, Portuguese included) | `lfm3-audio` | 1.7 GB |
| Writing the podcast script | `qwen3:8b` | 5.2 GB |

[LFM3-Audio-2B](https://ollama.com/library/lfm3-audio) (Liquid AI, [LFM Open
License](https://www.liquid.ai/lfm-license)) fits any GPU here and runs on Linux.
Ollama's other speech model, `phonon`, **only runs on Apple Silicon** (its
packages are MLX).

```bash
docker compose exec ollama ollama pull lfm3-audio
docker compose exec ollama ollama show lfm3-audio    # capabilities: audio, speech
```

## Scripts

```bash
bin/example audio/falar.rb "Olá! Este áudio foi gerado no meu notebook."      # -> fala.wav
bin/example audio/transcrever.rb fala.wav pt                                     # and back to text
bin/example audio/transcrever.rb fala.wav --para=en                              # translated to English
bin/example audio/podcast.rb "a história do café no Brasil"                      # -> podcast.wav
```

- `falar.rb` uses `/v1/audio/speech`. The API takes up to 4,096 characters per
  request, so [`lib/speech.rb`](../lib/speech.rb) splits long texts at sentences,
  asks for raw PCM and writes one WAV (16-bit mono 24 kHz) with the pieces.
- `transcrever.rb` uploads a **WAV** to `/v1/audio/transcriptions` (or
  `/v1/audio/translations`). Other formats: `ffmpeg -i in.mp3 -ar 16000 -ac 1 in.wav`.
  Long recordings are split at pauses by Ollama itself.
- `podcast.rb` chains two models: `qwen3:8b` writes a one-minute script for
  reading aloud (no markdown, numbers in words), `lfm3-audio` reads it.

From Ruby, directly:

```ruby
api = OllamaAPI.new
File.binwrite("oi.wav", api.speech("Oi, tudo bem?"))
api.transcribe("oi.wav", language: "pt")
api.translate("oi.wav", to: "en")
```

## In Open WebUI

Open WebUI transcribes the microphone out of the box with its own Whisper on
the CPU. To use `lfm3-audio` for both directions instead, in *Admin Panel →
Settings → Audio* (environment names in parentheses):

- Speech to text: engine OpenAI (`AUDIO_STT_ENGINE=openai`), URL
  `http://ollama:11434/v1`, key `ollama`, model `lfm3-audio`.
- Text to speech: engine OpenAI (`AUDIO_TTS_ENGINE=openai`), same URL and key,
  model `lfm3-audio`, and a voice that `ollama show lfm3-audio` lists: Ollama
  answers 400 to a voice the model does not have.

## Not checked yet

Nothing here ran against the real model (no GPU in the environment where it
was written): the scripts are tested against a fake Ollama. To confirm on the
laptop: that Portuguese text comes out in a Portuguese voice, and the Open WebUI
settings above.
