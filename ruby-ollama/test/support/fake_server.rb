require 'socket'
require 'json'

# A fake HTTP server (Ollama, ComfyUI...): answers each request with a canned
# response and records the requests. A response is [status, body, pieces,
# content_type] or a Proc called with the request that returns one. Keys are
# "METHOD /path", "/path" (query string ignored) or a Regexp on the full path.
# The body is written in `pieces` chunks, cutting JSON lines in the middle,
# the way the network can deliver them.
class FakeServer
  Request = Struct.new(:method, :path, :headers, :raw_body, :body)

  attr_reader :port, :requests

  def initialize(responses)
    @responses = responses
    @requests = []
    @server = TCPServer.new('127.0.0.1', 0)
    @port = @server.addr[1]
    @thread = Thread.new { loop { serve(@server.accept) } }
  end

  def url
    "http://127.0.0.1:#{@port}"
  end

  def stop
    @thread.kill
    @server.close
  end

  private

  def serve(client)
    request = read_request(client)
    @requests << request
    status, content, pieces, content_type = respond_to_request(request)
    content = content.to_s.b
    client.write "HTTP/1.1 #{status} X\r\nContent-Type: #{content_type || 'application/json'}\r\n" \
                 "Transfer-Encoding: chunked\r\nConnection: close\r\n\r\n"
    unless content.empty?
      content.bytes.each_slice((content.bytesize / (pieces || 1).to_f).ceil) do |piece|
        client.write "#{piece.size.to_s(16)}\r\n#{piece.pack('C*')}\r\n"
        client.flush
      end
    end
    client.write "0\r\n\r\n"
  rescue StandardError => e
    warn "FakeServer: #{e.class}: #{e.message}"
  ensure
    client.close
  end

  def read_request(client)
    method, path = client.gets.split
    headers = {}
    while (line = client.gets) && line != "\r\n"
      name, value = line.split(': ', 2)
      headers[name.downcase] = value.strip
    end
    raw = headers['content-length'] ? client.read(headers['content-length'].to_i) : nil
    body = raw && headers['content-type'].to_s.include?('json') ? JSON.parse(raw) : raw
    Request.new(method, path, headers, raw, body)
  end

  def respond_to_request(request)
    bare = request.path.split('?').first
    response = @responses["#{request.method} #{bare}"] || @responses[bare] ||
               @responses.find { |key, _| key.is_a?(Regexp) && key.match?(request.path) }&.last
    raise "no canned response for #{request.method} #{request.path}" unless response

    response.respond_to?(:call) ? response.call(request) : response
  end
end
