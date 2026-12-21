require 'minitest/autorun'
require_relative '../ollama_api'
require_relative 'support/fake_server'

class OllamaAPITest < Minitest::Test
  STREAM = [
    { model: "qwen3:8b", response: "Hel", done: false },
    { model: "qwen3:8b", response: "lo!", done: false },
    { model: "qwen3:8b", response: "", done: true, eval_count: 2 }
  ].map(&:to_json).join("\n") + "\n"

  CHAT_STREAM = [
    { message: { role: "assistant", content: "O" }, done: false },
    { message: { role: "assistant", content: "i" }, done: true }
  ].map(&:to_json).join("\n") # no final newline

  def setup
    @fake = FakeServer.new(
      "/api/generate" => [200, STREAM, 5],
      "/api/chat" => [200, CHAT_STREAM, 3],
      "/api/tags" => [200, { models: [{ name: "qwen3:8b" }] }.to_json],
      "/api/ps" => [200, { models: [] }.to_json],
      "/api/version" => [200, { version: "0.40.25" }.to_json]
    )
    @api = OllamaAPI.new(host: '127.0.0.1', port: @fake.port)
  end

  def teardown
    @fake.stop
  end

  def test_ask_without_block_sends_stream_false
    @fake = replace("/api/generate" => [200, { response: "Hello!", done: true }.to_json])

    assert_equal "Hello!", @api.ask("Hi")["response"]
    assert_equal ["POST", "/api/generate", { "model" => "qwen3:8b", "prompt" => "Hi", "stream" => false, "think" => false }],
                 @fake.requests.last.to_a.values_at(0, 1, 4)
  end

  def test_ask_with_block_streams_the_chunks
    text = +""
    last = @api.ask("Hi") { |chunk| text << chunk["response"] }

    assert_equal "Hello!", text
    assert_equal true, last["done"]
    assert_equal 2, last["eval_count"]
    assert_equal true, @fake.requests.last.body["stream"]
  end

  def test_chat_streams_and_handles_a_last_line_without_newline
    text = +""
    @api.chat([{ role: "user", content: "Oi" }], think: true) { |chunk| text << chunk["message"]["content"] }

    assert_equal "Oi", text
    body = @fake.requests.last.body
    assert_equal [{ "role" => "user", "content" => "Oi" }], body["messages"]
    assert_equal true, body["think"]
  end

  def test_stream_raises_on_http_error
    @fake = replace("/api/generate" => [404, { error: "model 'nope' not found" }.to_json])

    error = assert_raises(OllamaAPI::Error) { @api.ask("Hi", model: "nope") { |_| } }
    assert_match(/404.*not found/, error.message)
  end

  def test_stream_raises_on_error_chunk
    @fake = replace("/api/generate" => [200, { response: "a" }.to_json + "\n" + { error: "out of memory" }.to_json + "\n"])

    error = assert_raises(OllamaAPI::Error) { @api.ask("Hi") { |_| } }
    assert_equal "out of memory", error.message
  end

  def test_options_think_level_and_images_are_sent
    @fake = replace("/api/chat" => [200, { message: { content: "ok" }, done: true }.to_json])

    @api.chat([{ role: "user", content: "Hi", images: ["aW1n"] }],
              model: "muse-glimmer-1.5", think: "low", options: { num_ctx: 32_768 })
    body = @fake.requests.last.body
    assert_equal "low", body["think"]
    assert_equal({ "num_ctx" => 32_768 }, body["options"])
    assert_equal ["aW1n"], body["messages"].first["images"]
  end

  def test_think_nil_and_no_options_are_left_out
    @fake = replace("/api/generate" => [200, { response: "ok", done: true }.to_json])

    @api.ask("Hi", think: nil)
    refute_includes @fake.requests.last.body.keys, "think"
    refute_includes @fake.requests.last.body.keys, "options"
  end

  def test_system_and_format_are_sent
    @fake = replace("/api/generate" => [200, { response: '{"ok":true}', done: true }.to_json])
    schema = { type: "object", properties: { ok: { type: "boolean" } }, required: ["ok"] }

    @api.ask("Hi", system: "Be brief.", format: schema)
    body = @fake.requests.last.body
    assert_equal "Be brief.", body["system"]
    assert_equal JSON.parse(schema.to_json), body["format"]
  end

  def test_embed_returns_the_vectors
    @fake = replace("/api/embed" => [200, { embeddings: [[0.1, 0.2], [0.3, 0.4]] }.to_json])

    assert_equal [[0.1, 0.2], [0.3, 0.4]], @api.embed(%w[a b])
    assert_equal({ "model" => "nomic-embed-text:v1.5", "input" => %w[a b] }, @fake.requests.last.body)
  end

  def test_embed_raises_on_http_error
    @fake = replace("/api/embed" => [404, { error: "model not found" }.to_json])

    assert_raises(OllamaAPI::Error) { @api.embed("a") }
  end

  def test_speech_raises_on_unknown_voice
    @fake = replace("/v1/audio/speech" => [400, { error: { message: "unknown voice" } }.to_json])

    error = assert_raises(OllamaAPI::Error) { @api.speech("Oi", voice: "Nope") }
    assert_match(/400.*unknown voice/, error.message)
    assert_equal({ "model" => "lfm3-audio", "input" => "Oi", "voice" => "Nope", "response_format" => "wav" },
                 @fake.requests.last.body)
  end

  def test_keep_alive_and_unload
    @fake = replace("/api/generate" => [200, { response: "", done: true }.to_json],
                    "/api/chat" => [200, { message: { content: "" }, done: true }.to_json])

    @api.ask("Hi", keep_alive: "10m")
    assert_equal "10m", @fake.requests.last.body["keep_alive"]
    @api.chat([{ role: "user", content: "Hi" }], keep_alive: 0)
    assert_equal 0, @fake.requests.last.body["keep_alive"]
    @api.unload("qwen3:8b")
    assert_equal({ "model" => "qwen3:8b", "keep_alive" => 0 }, @fake.requests.last.body)
    @api.ask("Hi")
    refute_includes @fake.requests.last.body.keys, "keep_alive"
  end

  def test_ollama_host_env
    {
      nil => "http://localhost:11434",
      "" => "http://localhost:11434",
      "gpu-box" => "http://gpu-box:11434",
      "gpu-box:8080" => "http://gpu-box:8080",
      "http://10.0.0.5:11434/" => "http://10.0.0.5:11434"
    }.each do |env, url|
      with_env("OLLAMA_HOST" => env) do
        assert_equal url, OllamaAPI.new.instance_variable_get(:@api_url), env.inspect
      end
    end
    with_env("OLLAMA_HOST" => "gpu-box:8080") do
      assert_equal "http://other:1", OllamaAPI.new(host: "other", port: 1).instance_variable_get(:@api_url)
    end
  end

  def test_get_endpoints
    assert_equal ["qwen3:8b"], @api.list_models["models"].map { |m| m["name"] }
    assert_equal [], @api.running_models["models"]
    assert_equal "0.40.25", @api.version["version"]
  end

  private

  def with_env(vars)
    old = vars.keys.to_h { |k| [k, ENV[k]] }
    vars.each { |k, v| ENV[k] = v }
    yield
  ensure
    old.each { |k, v| ENV[k] = v }
  end

  def replace(responses)
    @fake.stop
    fake = FakeServer.new(responses)
    @api = OllamaAPI.new(host: '127.0.0.1', port: fake.port)
    fake
  end
end
