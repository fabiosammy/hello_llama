# Code

| Use | Model | Size | Fits |
|-----|-------|------|------|
| Review, explain, write code (chat) | `qwen2.5-coder:7b` | 4.7 GB | 6 GB and 8 GB GPUs |
| Same, lighter (`MODEL_TIER=4gb`) | `qwen2.5-coder:3b` | 1.9 GB | any |
| Autocomplete in the editor | `qwen2.5-coder:1.5b-base` | 1.0 GB | any (see `continue-config.yaml`) |
| Hard problems, slow | `muse-glimmer-lite` | 13 GB | GPU + CPU, see the main README |

```bash
bin/pull qwen2.5-coder:7b   # or bin/pull: the models of your MODEL_TIER
```

## Scripts

```bash
bin/example code/review.rb ruby-ollama/ollama_api.rb   # streamed review
git add -p && bin/example code/commit_message.rb       # commit message for the staged diff
```

`review.rb` uses the settings of [`models/code-reviewer.Modelfile`](../../models/code-reviewer.Modelfile)
(low temperature, a reviewer system prompt); `commit_message.rb` asks for
**structured output**: a JSON schema (`type`, `scope`, `subject`, `body`) the
answer must follow, so the script can format it without parsing free text.

## The same in Open WebUI and Continue

Create the named model from the Modelfile, and it shows up in the model list of
Open WebUI and of Continue (`AUTODETECT`):

```bash
bin/example create_models.rb   # creates code-reviewer (and the others) with your MODEL_TIER's model
```

## Tips for small GPUs

- Give it only the code that matters: a whole repository does not fit in 16k
  tokens of context, and a bigger `num_ctx` costs memory.
- Coding agents (`ollama launch opencode --model qwen2.5-coder:7b`) work, but a
  7B model gets lost in long multi-step tasks; use them for small, well-defined ones.
