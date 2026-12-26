# Checks this machine with the services running, and how fast it is:
# - Ollama answers, and runs with the memory savers of .env (read from its log)
# - the models of your MODEL_TIER are pulled
# - for each one: load time, prompt and answer speed, and how much of it fits in
#   the GPU (the rest runs on the CPU, slower), at the context of its Modelfile
# - the embeddings and the voice, when pulled, and ComfyUI, when running
# It unloads what is loaded and measures one model at a time, so each one gets
# the whole GPU.
#   bin/check                       the models of your MODEL_TIER
#   bin/check qwen3:4b gemma4:e2b   only these
#   MODEL_TIER=4gb bin/check        another tier
# Exits 1 when something failed (warnings do not count).
require "json"
require "open3"
require_relative "../ruby-ollama/ollama_api"
require_relative "lib/modelfile"

ROOT = File.expand_path("..", __dir__)
ENV_FILE = ENV.fetch("ENV_FILE", File.join(ROOT, ".env"))
DOCKER = ENV.fetch("DOCKER", "docker")
COMFYUI_URL = ENV.fetch("COMFYUI_URL", "http://localhost:8188")
PROMPT = "Explain in one paragraph how a refrigerator keeps food cold."
TOKENS = 128
SAVERS = %w[OLLAMA_NUM_PARALLEL OLLAMA_FLASH_ATTENTION OLLAMA_KV_CACHE_TYPE].freeze

# One line per check, counting warnings and failures.
class Report
  attr_reader :failures, :warnings

  def initialize
    @failures = 0
    @warnings = 0
  end

  def ok(text) = puts("ok   #{text}")
  def skip(text) = puts("skip #{text}")

  def warning(text)
    @warnings += 1
    puts "warn #{text}"
  end

  def failure(text)
    @failures += 1
    puts "FAIL #{text}"
  end
end
REPORT = Report.new

def seconds(nanoseconds) = nanoseconds.to_i / 1e9

def rate(count, nanoseconds)
  nanoseconds.to_i.positive? ? format("%.1f tok/s", count.to_i / seconds(nanoseconds)) : "-"
end

def env_file
  File.exist?(ENV_FILE) ? File.readlines(ENV_FILE).grep(/^[A-Z_]+=/).to_h { |l| l.chomp.split("=", 2) } : {}
end

def ollama_log
  out, status = Open3.capture2e(DOCKER, "compose", "logs", "--no-color", "ollama", chdir: ROOT)
  out if status.success?
rescue SystemCallError
  nil
end

def truthy?(value) = %w[1 true].include?(value.to_s.downcase)

# The settings Ollama started with ("server config" line of its log) against .env,
# and its warnings about flash attention and the K/V cache.
def check_ollama_log(env)
  log = ollama_log
  return REPORT.skip("Ollama log: could not read it (#{DOCKER} compose logs ollama)") unless log

  config = log.lines.grep(/server config/).last
  return REPORT.skip("Ollama log: no \"server config\" line (restarted a long time ago?)") unless config

  SAVERS.each do |name|
    running = config[/#{name}:(\S*)/, 1].to_s
    wanted = env[name].to_s
    next if wanted.empty?

    if running == wanted || (truthy?(running) && truthy?(wanted))
      REPORT.ok "#{name}=#{wanted} (Ollama runs with #{running})"
    else
      REPORT.warning "#{name}=#{wanted} in .env, but Ollama runs with #{running.empty? ? 'its default' : running}: " \
                "docker compose up -d recreates it"
    end
  end
  log.lines.grep(/level=WARN/).grep(/flash|kv.?cache|cache.?type/i).last(3).each do |line|
    REPORT.warning "Ollama log: #{line[/msg="?([^"]*)/, 1] || line.strip}"
  end
end

def pulled?(pulled, model) = pulled.include?(model.include?(":") ? model : "#{model}:latest")

# Generates TOKENS tokens and reads the stats and the GPU share of the model.
def measure(api, model, num_ctx)
  options = { num_predict: TOKENS, temperature: 0, seed: 1, num_ctx: num_ctx }.compact
  stats = api.ask(PROMPT, model: model, options: options) { nil }
  loaded = api.running_models["models"].to_a.find { |m| [m["name"], m["model"]].include?(model) } || {}
  api.unload(model)
  share = loaded["size"].to_i.positive? ? loaded["size_vram"].to_i * 100 / loaded["size"].to_i : nil
  [stats, share, loaded["context_length"] || num_ctx]
end

def report_speed(model, stats, share, context)
  puts format("     %-24s %7s %13s %13s %7s %8s", model, format("%.1f s", seconds(stats["load_duration"])),
              rate(stats["prompt_eval_count"], stats["prompt_eval_duration"]),
              rate(stats["eval_count"], stats["eval_duration"]), share ? "#{share}%" : "?", context || "default")
  return if share.nil? || share == 100

  if share.zero?
    REPORT.warning "#{model} runs all on the CPU: expected without a GPU; with one, see docker compose logs ollama"
  else
    REPORT.warning "#{model}: #{100 - share}% of it runs on the CPU (slower). A smaller MODEL_TIER or num_ctx, " \
              "or closing other programs that use the GPU, helps"
  end
end

def timed
  start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  result = yield
  [result, Process.clock_gettime(Process::CLOCK_MONOTONIC) - start]
end

if ARGV.any? { |arg| arg.start_with?("-") }
  puts File.read(__FILE__)[/\A(#.*\n)+/].gsub(/^# ?/, "")
  exit
end

api = OllamaAPI.new
begin
  REPORT.ok "Ollama #{api.version['version']} at #{api.url}"
rescue SystemCallError, SocketError => e
  REPORT.failure "Ollama is not answering at #{api.url} (#{e.message}): docker compose up -d"
  exit 1
end

env = env_file
tier = ENV.fetch("MODEL_TIER", "")
if tier.empty?
  REPORT.warning "MODEL_TIER is not set: using the 8 GB models (FROM). bin/setup picks the tier of your GPU"
else
  REPORT.ok "MODEL_TIER=#{tier}"
end
check_ollama_log(env)

puts "", "Models#{" for MODEL_TIER=#{tier}" unless tier.empty?}:"
pulled = api.list_models["models"].to_a.map { |m| m["name"] }
by_model = Modelfile.all.reject(&:file?).group_by(&:from)
wanted = by_model.transform_values { |mfs| mfs.map(&:name).join(", ") }
wanted[OllamaAPI::EMBED_MODEL] = "science search"
wanted[OllamaAPI::AUDIO_MODEL] = "audio"
missing = []
wanted.each do |model, users|
  if pulled?(pulled, model)
    REPORT.ok "#{model} (#{users})"
  else
    missing << model
    REPORT.warning "#{model} is not pulled (#{users})"
  end
end
puts "     Pull: for m in #{missing.join(' ')}; do docker compose exec ollama ollama pull \"$m\"; done" if missing.any?

models = ARGV.empty? ? by_model.keys.select { |m| pulled?(pulled, m) } : ARGV
loaded = api.running_models["models"].to_a.map { |m| m["name"] }
if loaded.any? && models.any?
  puts "", "Unloading #{loaded.join(', ')} to measure each model alone."
  loaded.each { |m| api.unload(m) }
end

puts "", "Speed (#{TOKENS} tokens, at the context of the Modelfile):" if models.any?
puts format("     %-24s %7s %13s %13s %7s %8s", "model", "load", "prompt", "answer", "in GPU", "context") if models.any?
models.each do |model|
  next REPORT.failure("#{model} is not pulled") unless pulled?(pulled, model)

  num_ctx = by_model.fetch(model, []).filter_map { |mf| mf.options[:num_ctx] }.max
  report_speed(model, *measure(api, model, num_ctx))
rescue OllamaAPI::Error, SystemCallError, Net::ReadTimeout => e
  REPORT.failure "#{model}: #{e.message}"
end

if ARGV.empty?
  puts
  if pulled?(pulled, OllamaAPI::EMBED_MODEL)
    begin
      vectors, time = timed { api.embed("hello") }
      api.unload(OllamaAPI::EMBED_MODEL)
      REPORT.ok format("embeddings: %d dimensions in %.1f s (with the load)", vectors.first.size, time)
    rescue OllamaAPI::Error => e
      REPORT.failure "embeddings: #{e.message}"
    end
  end
  if pulled?(pulled, OllamaAPI::AUDIO_MODEL)
    begin
      wav, time = timed { api.speech("This is a short test of the voice.") }
      api.unload(OllamaAPI::AUDIO_MODEL)
      raise OllamaAPI::Error, "the answer is not a WAV file" unless wav.start_with?("RIFF")

      REPORT.ok format("voice: %.1f s of speech in %.1f s (with the load)", (wav.bytesize - 44) / 48_000.0, time)
    rescue OllamaAPI::Error => e
      REPORT.failure "voice: #{e.message}"
    end
  end

  begin
    stats = HTTParty.get("#{COMFYUI_URL}/system_stats", timeout: 5)
    device = stats["devices"].to_a.first || {}
    line = format("ComfyUI %s: %s, %d MiB, %d MiB free", stats.dig("system", "comfyui_version"), device["name"],
                  device["vram_total"].to_i / 1_048_576, device["vram_free"].to_i / 1_048_576)
    device["type"] == "cpu" ? REPORT.warning("#{line} (on the CPU: very slow)") : REPORT.ok(line)
  rescue SystemCallError, SocketError, Net::OpenTimeout, Net::ReadTimeout
    REPORT.skip "ComfyUI is not running (images and video: docker compose --profile media up -d)"
  end
end

puts "", "#{REPORT.failures} failed, #{REPORT.warnings} warnings."
exit 1 if REPORT.failures.positive?
