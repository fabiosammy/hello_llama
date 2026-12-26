# Pulls the models the examples need for your MODEL_TIER: the model of each
# Modelfile, the embeddings (science search, Continue) and the voice (audio).
# Skips those already pulled and shows the progress of the others.
#   bin/pull                          the models of your MODEL_TIER
#   bin/pull qwen2.5-coder:1.5b-base  these models instead (this one: Continue's autocomplete)
#   MODEL_TIER=4gb bin/pull           another tier
# Then: bin/check. Exits 1 when a pull failed.
require_relative "../ruby-ollama/ollama_api"
require_relative "lib/modelfile"

if ARGV.any? { |arg| arg.start_with?("-") }
  puts File.read(__FILE__)[/\A(#.*\n)+/].gsub(/^# ?/, "")
  exit
end

def gigabytes(bytes) = format("%.1f GB", bytes.to_i / 1e9)

# One line per model: rewritten in place on a terminal, one line per step otherwise.
def show(model, chunk, last)
  step = chunk["status"].to_s.sub(/ [0-9a-f]{12,}\z/, "") # "pulling 3b8a..." -> "pulling"
  text = step
  text += " #{gigabytes(chunk['completed'])} / #{gigabytes(chunk['total'])}" if chunk["total"].to_i.positive?
  if $stdout.tty?
    print "\r     #{model}: #{text}\e[K"
  elsif step != last
    puts "     #{model}: #{text}"
  end
  step
end

api = OllamaAPI.new
begin
  pulled = api.list_models["models"].to_a.map { |m| m["name"] }
rescue SystemCallError, SocketError => e
  abort "FAIL Ollama is not answering at #{api.url} (#{e.message}): docker compose up -d"
end

models = if ARGV.empty?
           Modelfile.all.reject(&:file?).map(&:from) + [OllamaAPI::EMBED_MODEL, OllamaAPI::AUDIO_MODEL]
         else
           ARGV
         end
tier = ENV.fetch("MODEL_TIER", "")
puts "Models for MODEL_TIER=#{tier}:" if ARGV.empty? && !tier.empty?

failed = []
models.uniq.each do |model|
  if pulled.include?(model.include?(":") ? model : "#{model}:latest")
    puts "ok   #{model} (already pulled)"
    next
  end

  last = nil
  api.pull(model) { |chunk| last = show(model, chunk, last) }
  print "\r\e[K" if $stdout.tty?
  puts "ok   #{model}"
rescue OllamaAPI::Error, SystemCallError, Net::ReadTimeout => e
  print "\r\e[K" if $stdout.tty?
  failed << model
  puts "FAIL #{model}: #{e.message}"
end

puts "", "Next: bin/check. For Open WebUI and `ollama run`: bin/example create_models.rb"
exit 1 if failed.any?
