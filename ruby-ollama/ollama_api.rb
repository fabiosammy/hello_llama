require 'httparty'
require 'json'

class OllamaAPI
  DEFAULT_MODEL = "qwen3:8b"

  def initialize(host: 'localhost', port: 11434)
    @host = host
    @port = port
    @api_url = "http://#{@host}:#{@port}"
  end

  # https://github.com/ollama/ollama/blob/main/docs/api.md#generate-a-completion
  # think: true makes reasoning models (qwen3, deepseek-r1, ...) return their
  # reasoning in the "thinking" field, apart from the "response".
  def ask(prompt, model: DEFAULT_MODEL, stream: false, think: false)
    post("/api/generate", model: model, prompt: prompt, stream: stream, think: think)
  end

  # https://github.com/ollama/ollama/blob/main/docs/api.md#generate-a-chat-completion
  # messages: [{ role: "user", content: "Hi" }, ...]; the reply is in ["message"]["content"].
  def chat(messages, model: DEFAULT_MODEL, stream: false, think: false)
    post("/api/chat", model: model, messages: messages, stream: stream, think: think)
  end

  def list_models
    HTTParty.get(@api_url + "/api/tags")
  end

  def running_models
    HTTParty.get(@api_url + "/api/ps")
  end

  def version
    HTTParty.get(@api_url + "/api/version")
  end

  private

  def post(path, params)
    HTTParty.post(
      @api_url + path,
      headers: { 'Content-Type' => 'application/json' },
      body: params.to_json
    )
  end
end
