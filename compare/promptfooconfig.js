// Runs the tasks of the examples (tests.yaml) on several models and shows the
// answers side by side: bin/compare qwen3:4b gemma4:e2b llama3.2:3b
// See "Comparing models" in the README.
const MODELS = (process.env.COMPARE_MODELS || "qwen3:4b gemma4:e2b").split(/\s+/).filter(Boolean);

module.exports = {
  description: "hello_llama tasks",
  prompts: ["file://prompt.js"],
  providers: MODELS.map((model) => ({ id: "file://ollama.js", label: model, config: { model } })),
  defaultTest: {
    options: {
      // The judge of llm-rubric: small enough for any MODEL_TIER (bin/pull qwen3:4b).
      // A larger one (GRADER=qwen3:8b) judges better, when it fits in your GPU.
      provider: {
        id: `ollama:chat:${process.env.GRADER || "qwen3:4b"}`,
        config: { temperature: 0, think: false, format: "json" },
      },
    },
  },
  evaluateOptions: {
    // One request at a time: a small GPU holds one model, and parallel requests
    // make Ollama swap models (and the times mean nothing).
    maxConcurrency: 1,
  },
  // The results stay on your machine (bin/compare view): never uploaded.
  sharing: false,
  tests: "file://tests.yaml",
};
