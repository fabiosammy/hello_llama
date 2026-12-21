require 'minitest/autorun'
require 'socket'
require_relative '../ollama_api'

# A fake Ollama: answers each request with the canned response of its path,
# and records the requests. A streamed response is written in pieces, cutting
# the JSON lines in the middle, the way the network can deliver them.
class FakeOllama
  attr_reader :port, :requests

  def initialize(responses)
    @responses = responses
    @requests = []
    @server = TCPServer.new('127.0.0.1', 0)
    @port = @server.addr[1]
    @thread = Thread.new { loop { serve(@server.accept) } }
  end

  def stop
    @thread.kill
    @server.close
  end

  private

  def serve(client)
    method, path = client.gets.split
    headers = {}
    while (line = client.gets) && line != "\r\n"
      name, value = line.split(': ', 2)
      headers[name.downcase] = value.strip
    end
    body = headers['content-length'] ? JSON.parse(client.read(headers['content-length'].to_i)) : nil
    @requests << [method, path, body]

    status, content, pieces = @responses.fetch(path)
    client.write "HTTP/1.1 #{status} X\r\nContent-Type: application/json\r\nTransfer-Encoding: chunked\r\nConnection: close\r\n\r\n"
    content.chars.each_slice((content.size / (pieces || 1).to_f).ceil) do |piece|
      piece = piece.join
      client.write "#{piece.bytesize.to_s(16)}\r\n#{piece}\r\n"
      client.flush
    end
    client.write "0\r\n\r\n"
  ensure
    client.close
  end
end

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
    @fake = FakeOllama.new(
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
                 @fake.requests.last
  end

  def test_ask_with_block_streams_the_chunks
    text = +""
    last = @api.ask("Hi") { |chunk| text << chunk["response"] }

    assert_equal "Hello!", text
    assert_equal true, last["done"]
    assert_equal 2, last["eval_count"]
    assert_equal true, @fake.requests.last[2]["stream"]
  end

  def test_chat_streams_and_handles_a_last_line_without_newline
    text = +""
    @api.chat([{ role: "user", content: "Oi" }], think: true) { |chunk| text << chunk["message"]["content"] }

    assert_equal "Oi", text
    body = @fake.requests.last[2]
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
    body = @fake.requests.last[2]
    assert_equal "low", body["think"]
    assert_equal({ "num_ctx" => 32_768 }, body["options"])
    assert_equal ["aW1n"], body["messages"].first["images"]
  end

  def test_think_nil_and_no_options_are_left_out
    @fake = replace("/api/generate" => [200, { response: "ok", done: true }.to_json])

    @api.ask("Hi", think: nil)
    refute_includes @fake.requests.last[2].keys, "think"
    refute_includes @fake.requests.last[2].keys, "options"
  end

  def test_get_endpoints
    assert_equal ["qwen3:8b"], @api.list_models["models"].map { |m| m["name"] }
    assert_equal [], @api.running_models["models"]
    assert_equal "0.40.25", @api.version["version"]
  end

  private

  def replace(responses)
    @fake.stop
    fake = FakeOllama.new(responses)
    @api = OllamaAPI.new(host: '127.0.0.1', port: fake.port)
    fake
  end
end
