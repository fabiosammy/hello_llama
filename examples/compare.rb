# Runs the tasks of the examples (compare/tests.yaml) on several models with
# promptfoo and shows the answers side by side, with checks. Needs Node.js 20+.
#   bin/compare                        the models of your MODEL_TIER
#   bin/compare qwen3:4b gemma4:e2b    these models
#   bin/compare qwen3:4b --repeat 3    promptfoo eval options after the models
#   GRADER=qwen3:8b bin/compare ...    the judge of the llm-rubric checks (default qwen3:4b)
#   bin/compare view                   the results in the browser
# Writes compare/promptfooconfig.yaml (git-ignored). Nothing leaves this machine:
# no telemetry, no sharing. Exits 1 when a check fails.
require "rbconfig"
require "yaml"
require_relative "../ruby-ollama/ollama_api"
require_relative "lib/modelfile"

PROMPTFOO = "promptfoo@0.128.0".freeze
DIR = File.expand_path("../compare", __dir__)

if %w[-h --help].include?(ARGV.first)
  puts File.read(__FILE__)[/\A(#.*\n)+/].gsub(/^# ?/, "")
  exit
end

def npx(*args, env: {})
  system(env, "npx", "-y", PROMPTFOO, *args, chdir: DIR)
  abort "FAIL bin/compare needs Node.js 20 or newer (npx): https://nodejs.org" if $?.nil? || $?.exitstatus == 127
  exit $?.exitstatus || 1
end

api = OllamaAPI.new
env = {
  "OLLAMA_BASE_URL" => api.url, # for the judge, promptfoo's own Ollama provider
  "PROMPTFOO_RUBY" => RbConfig.ruby, # with this bundle (RUBYOPT from bin/example)
  "PROMPTFOO_DISABLE_TELEMETRY" => "1", "PROMPTFOO_DISABLE_SHARING" => "1", "PROMPTFOO_DISABLE_UPDATE" => "1"
}
npx("view", *ARGV.drop(1), env: env) if ARGV.first == "view"

models = ARGV.take_while { |arg| !arg.start_with?("-") }
options = ARGV.drop(models.size)
models = Modelfile.all.reject(&:file?).map(&:from).uniq if models.empty?
grader = ENV.fetch("GRADER", "qwen3:4b")

begin
  pulled = api.list_models["models"].to_a.map { |m| m["name"] }
rescue SystemCallError, SocketError => e
  abort "FAIL Ollama is not answering at #{api.url} (#{e.message}): docker compose up -d"
end
missing = (models + [grader]).uniq.reject { |m| pulled.include?(m.include?(":") ? m : "#{m}:latest") }
abort "FAIL not pulled: #{missing.join(', ')}. Pull them: bin/pull #{missing.join(' ')}" if missing.any?

config = {
  "description" => "hello_llama tasks: #{models.join(', ')}",
  "prompts" => ["{{ task }}"], # provider.rb builds the messages from the test's vars
  "providers" => models.map { |m| { "id" => "file://provider.rb", "label" => m, "config" => { "model" => m } } },
  "defaultTest" => {
    "options" => {
      "provider" => { "id" => "ollama:chat:#{grader}", "config" => { "temperature" => 0, "think" => false, "format" => "json" } }
    }
  },
  # One request at a time: a small GPU holds one model, and parallel requests make
  # Ollama swap models (and the times mean nothing). No cache: fresh answers and times.
  "evaluateOptions" => { "maxConcurrency" => 1, "cache" => false },
  "sharing" => false,
  "tests" => "file://tests.yaml"
}
File.write(File.join(DIR, "promptfooconfig.yaml"),
           "# Written by bin/compare (examples/compare.rb): edit compare/tests.yaml instead.\n#{config.to_yaml}")
puts "Comparing #{models.join(', ')} (judge: #{grader})"
npx("eval", *options, env: env)
