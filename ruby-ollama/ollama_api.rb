require 'httparty'
require 'json'

class OllamaAPI
  DEFAULT_MODEL = "qwen3:8b"
  EMBED_MODEL = "nomic-embed-text:v1.5"
  AUDIO_MODEL = "lfm3-audio"

  class Error < StandardError; end

  # Without host/port, uses OLLAMA_HOST ("host:port" or "http://host:port"),
  # like the ollama CLI, or localhost:11434.
  def initialize(host: nil, port: nil)
    env_host, env_port = ENV.fetch('OLLAMA_HOST', '').sub(%r{\A\w+://}, '').chomp('/').split(':', 2)
    @host = host || (env_host.to_s.empty? ? 'localhost' : env_host)
    @port = Integer(port || env_port || 11434)
    @api_url = "http://#{@host}:#{@port}"
  end

  # Where it talks to Ollama, e.g. "http://localhost:11434".
  def url
    @api_url
  end

  # https://github.com/ollama/ollama/blob/main/docs/api.md#generate-a-completion
  # think: true makes reasoning models (qwen3, deepseek-r1, ...) return their
  # reasoning in the "thinking" field, apart from the "response". Models with
  # effort levels (muse-glimmer-1.5, gpt-oss, ...) take "low", "medium", "high"...;
  # think: nil leaves it out and the model uses its own default.
  #
  # system: replaces the model's system prompt for this request.
  # format: "json", or a JSON schema (Hash) the answer must follow (structured outputs).
  # keep_alive: how long the model stays in memory afterwards (Ollama's default is
  # "5m"); 0 unloads it at once, freeing the GPU for another model or for ComfyUI.
  #
  # options: model parameters for this request, e.g. { num_ctx: 32768 } for the
  # context size or { temperature: 0.2 }. See
  # https://github.com/ollama/ollama/blob/main/docs/modelfile.md#valid-parameters-and-values
  #
  # With a block, the answer is streamed: each chunk (a Hash, the text in
  # chunk["response"]) is yielded as it arrives, and the last one (with the
  # stats, done: true) is returned.
  #   api.ask("Tell me a joke") { |chunk| print chunk["response"] }
  def ask(prompt, model: DEFAULT_MODEL, stream: block_given?, think: false, options: nil, system: nil, format: nil,
          keep_alive: nil, &block)
    post("/api/generate", { model: model, prompt: prompt, system: system, format: format, keep_alive: keep_alive,
                            stream: stream, think: think, options: options }, &block)
  end

  # https://github.com/ollama/ollama/blob/main/docs/api.md#generate-a-chat-completion
  # messages: [{ role: "user", content: "Hi" }, ...]; the reply is in ["message"]["content"].
  # Streams like #ask when given a block (the text in chunk["message"]["content"]).
  # think, options, format and keep_alive work as in #ask (the system prompt is a
  # { role: "system" } message). Images go in the message, as base64:
  #   { role: "user", content: "What is this?", images: [Base64.strict_encode64(File.binread("a.png"))] }
  def chat(messages, model: DEFAULT_MODEL, stream: block_given?, think: false, options: nil, format: nil,
           keep_alive: nil, &block)
    post("/api/chat", { model: model, messages: messages, format: format, keep_alive: keep_alive,
                        stream: stream, think: think, options: options }, &block)
  end

  # Unloads a model from memory now, like `ollama stop`.
  def unload(model)
    post("/api/generate", { model: model, keep_alive: 0 })
  end

  # Creates (or replaces) a model from another one, like `ollama create` with a
  # Modelfile: https://github.com/ollama/ollama/blob/main/docs/api.md#create-a-model
  # parameters: { temperature: 0.2, num_ctx: 8192 }. The base model must be pulled.
  def create(name, from:, system: nil, parameters: nil)
    response = post("/api/create", { model: name, from: from, system: system, parameters: parameters, stream: false })
    raise Error, "HTTP #{response.code}: #{response.body}" unless response.success?

    response
  end

  # Downloads a model, like `ollama pull`: https://github.com/ollama/ollama/blob/main/docs/api.md#pull-a-model
  # Yields each progress chunk ({ "status" => "pulling ...", "completed" => ..., "total" => ... })
  # and returns the last one ({ "status" => "success" }). A failure raises Error.
  def pull(name, &block)
    post("/api/pull", { model: name, stream: true }, &block)
  end

  # https://github.com/ollama/ollama/blob/main/docs/api.md#generate-embeddings
  # input: a String or an Array of them; returns one vector (Array of Float) per input.
  def embed(input, model: EMBED_MODEL)
    response = post("/api/embed", { model: model, input: input })
    raise Error, "HTTP #{response.code}: #{response.body}" unless response.success?

    response["embeddings"]
  end

  # Text to speech: https://github.com/ollama/ollama/blob/main/docs/capabilities/speech.mdx
  # Returns the audio bytes: "wav" (16-bit mono 24 kHz) or "pcm" (the same samples,
  # no header). Up to 4,096 characters per call. voice: nil is the model's default.
  def speech(text, model: AUDIO_MODEL, voice: nil, format: "wav")
    response = HTTParty.post(@api_url + "/v1/audio/speech",
                             headers: { 'Content-Type' => 'application/json' },
                             body: { model: model, input: text, voice: voice, response_format: format }.compact.to_json)
    raise Error, "HTTP #{response.code}: #{response.body}" unless response.success?

    response.body
  end

  # Speech to text from a WAV file: https://github.com/ollama/ollama/blob/main/docs/capabilities/audio.mdx
  # language: ISO 639-1 code ("pt"), nil lets the model detect it.
  def transcribe(path, model: AUDIO_MODEL, language: nil)
    audio_text("/v1/audio/transcriptions", path, model: model, language: language)
  end

  # Speech in any language to text in another (to: ISO 639-1 code, default English).
  def translate(path, to: "en", model: AUDIO_MODEL, language: nil)
    audio_text("/v1/audio/translations", path, model: model, language: language, to_language: to)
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

  def audio_text(path, file, **fields)
    response = File.open(file, "rb") do |io|
      HTTParty.post(@api_url + path, multipart: true,
                                     body: { file: io, response_format: "json", **fields }.compact)
    end
    raise Error, "HTTP #{response.code}: #{response.body}" unless response.success?

    JSON.parse(response.body)["text"]
  end

  def post(path, params, &block)
    params = params.compact # think: nil / options: nil are left out
    options = {
      headers: { 'Content-Type' => 'application/json' },
      body: params.to_json
    }
    return HTTParty.post(@api_url + path, options) unless params[:stream]

    stream(path, options, &block)
  end

  # Ollama streams one JSON object per line (NDJSON), but the HTTP fragments
  # can cut a line anywhere: keep the rest in a buffer until its newline.
  def stream(path, options)
    buffer = +""
    last = nil
    HTTParty.post(@api_url + path, options.merge(stream_body: true)) do |fragment|
      buffer << fragment
      raise Error, "HTTP #{fragment.code}: #{buffer}" if fragment.code >= 400

      while (line = buffer.slice!(/\A.*\n/))
        next if line.strip.empty?

        last = parse_chunk(line)
        yield last if block_given?
      end
    end
    unless buffer.strip.empty?
      last = parse_chunk(buffer)
      yield last if block_given?
    end
    last
  end

  def parse_chunk(line)
    chunk = JSON.parse(line)
    raise Error, chunk["error"] if chunk["error"]

    chunk
  end
end
