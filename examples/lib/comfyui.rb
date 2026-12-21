require "httparty"
require "json"
require "securerandom"

# A small client for ComfyUI's API (https://docs.comfy.org/development/comfyui-server/comms_routes):
# queue a workflow in API format, wait for it, download what it saved.
class ComfyUI
  class Error < StandardError; end

  def initialize(url: ENV.fetch("COMFYUI_URL", "http://localhost:8188"), poll: Float(ENV.fetch("COMFYUI_POLL", "2")))
    @url = url
    @poll = poll
    @client_id = SecureRandom.uuid
  end

  def self.workflow(path)
    JSON.parse(File.read(path))
  end

  # Runs the workflow and returns its output files as [[filename, bytes], ...].
  # Prints a dot per poll on stderr while it waits. free: unloads the models
  # afterwards so Ollama gets the GPU back (the next run loads them again from disk).
  def run(workflow, timeout: 3600, free: true)
    files(wait(queue(workflow), timeout))
  ensure
    self.free if free
  end

  # Unloads ComfyUI's models and frees its GPU memory.
  def free
    request(:post, "/free", headers: { "Content-Type" => "application/json" },
                            body: { unload_models: true, free_memory: true }.to_json)
  rescue StandardError => e
    warn "Could not free ComfyUI's memory: #{e.message}" # the result is saved anyway
  end

  def queue(workflow)
    response = request(:post, "/prompt", headers: { "Content-Type" => "application/json" },
                                         body: { prompt: workflow, client_id: @client_id }.to_json)
    raise Error, "ComfyUI refused the workflow (#{response.code}): #{response.body}" unless response.success?

    response["prompt_id"]
  end

  def wait(prompt_id, timeout)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + timeout
    loop do
      entry = request(:get, "/history/#{prompt_id}").parsed_response.to_h[prompt_id]
      if entry
        status = entry["status"] || {}
        raise Error, "ComfyUI failed: #{failure(status)}" if status["status_str"] == "error"
        return entry unless status["completed"] == false
      end
      raise Error, "ComfyUI took more than #{timeout} s" if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      $stderr.print "."
      sleep @poll
    end
  ensure
    $stderr.puts
  end

  def files(entry)
    saved = entry["outputs"].values.flat_map { |output| output["images"].to_a + output["videos"].to_a }
    saved.select { |file| file["type"] == "output" }.map do |file|
      query = { filename: file["filename"], subfolder: file["subfolder"], type: file["type"] }
      [file["filename"], request(:get, "/view", query: query).body]
    end
  end

  private

  def request(method, path, **options)
    HTTParty.public_send(method, @url + path, **options)
  rescue Errno::ECONNREFUSED, SocketError
    raise Error, "ComfyUI is not answering at #{@url}: docker compose --profile media up -d"
  end

  def failure(status)
    error = status["messages"].to_a.find { |type, _| type == "execution_error" }&.last.to_h
    [error["node_type"], error["exception_message"]].compact.join(": ").then { |s| s.empty? ? status.to_json : s }
  end
end
