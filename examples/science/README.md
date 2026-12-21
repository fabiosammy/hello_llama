# Scientific text, grounded on your sources

Small models make up facts and references. The cure is to give them the
sources: this example indexes your texts and answers from the passages closest
to the question, citing them (**RAG**, retrieval-augmented generation).

| Use | Model | Size |
|-----|-------|------|
| Writing the answer | `qwen3:8b` (`qwen3:4b` with `MODEL_TIER=4gb`) | 5.2 GB (2.5 GB) |
| Finding the passages (embeddings) | `nomic-embed-text:v1.5` | 0.3 GB |

Both are already in the main README's recommended set. Settings in
[`models/science-writer.Modelfile`](../../models/science-writer.Modelfile):
temperature 0.3, and a system prompt that only allows what the sources say,
with citations, and asks it to say what is missing instead of guessing.

## Scripts

```bash
bin/example science/index.rb                          # the sample sources/ (quantization, K/V cache, MoE)
bin/example science/ask.rb "Why does a MoE model run better on the CPU?"
bin/example science/ask.rb "Who invented quantization?"   # not in the sources: it should say so

bin/example science/index.rb ~/my-notes                # your own .md / .txt files
```

- `index.rb` splits each file into passages of up to ~1200 characters
  (paragraphs together), turns them into vectors with `nomic-embed-text` and
  saves `science-index.json`.
- `ask.rb` turns the question into a vector, takes the 4 closest passages
  (cosine similarity), numbers them and streams the answer, then lists the sources.

`nomic-embed-text` expects the prefixes `search_document:` and `search_query:`;
without them the search gets worse. PDFs: convert to text first
(`pdftotext paper.pdf`).

## Tips

- For harder questions turn on reasoning: `think: true` in `ask.rb` (slower).
- Check the citations: the model can still misquote a source. The sources are
  printed at the end so you can compare.
- In Open WebUI the same idea is built in: upload files to a chat or a
  Knowledge collection and pick `science-writer`
  (`bin/example create_models.rb` creates it with your `MODEL_TIER`'s model).
