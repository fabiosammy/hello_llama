// A promptfoo provider that calls Ollama's /api/chat like the Ruby examples do,
// with the settings prompt.js takes from the Modelfile (promptfoo's own ollama
// provider drops them). One per model: { id: "file://ollama.js", config: { model } }.
class OllamaChat {
  constructor(options) {
    this.model = options.config.model;
  }

  id() {
    return `ollama:${this.model}`;
  }

  async callApi(prompt, context) {
    const { options, think, format } = context.prompt.config.ollama;
    const url = `${process.env.OLLAMA_BASE_URL || "http://localhost:11434"}/api/chat`;
    const request = { model: this.model, messages: JSON.parse(prompt), stream: false, think, format, options };
    let response, body;
    try {
      response = await fetch(url, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(request),
      });
      body = await response.json();
    } catch (error) {
      return { error: `Ollama at ${url}: ${error.message}` };
    }
    if (!response.ok || body.error) return { error: `${this.model}: HTTP ${response.status} ${body.error || ""}` };

    const completion = body.eval_count || 0;
    const seconds = (body.eval_duration || 0) / 1e9;
    return {
      output: body.message.content,
      tokenUsage: { prompt: body.prompt_eval_count || 0, completion, total: (body.prompt_eval_count || 0) + completion },
      metadata: { tokensPerSecond: seconds > 0 ? Math.round((completion / seconds) * 10) / 10 : null },
    };
  }
}

module.exports = OllamaChat;
