# A promptfoo provider (https://www.promptfoo.dev/docs/providers/ruby/): runs a
# task of tests.yaml on one model (config.model) the way the examples do, with
# the system prompt and the parameters of models/<vars.role>.Modelfile, through
# the Ruby client. promptfoo loads this file for each request (bin/compare).
require_relative "../ruby-ollama/ollama_api"
require_relative "../examples/lib/modelfile"

SOURCES = File.expand_path("../examples/science/sources", __dir__)

# vars.sources ("kv-cache, moe"): the science writer's sources, numbered like
# examples/science/ask.rb does, before the question.
def task_message(vars)
  return vars["task"] unless vars["sources"]

  sources = vars["sources"].split(",").map(&:strip).each_with_index.map do |name, i|
    "[#{i + 1}] (#{name}.md)\n#{File.read(File.join(SOURCES, "#{name}.md")).strip}"
  end
  "Sources:\n\n#{sources.join("\n\n")}\n\nQuestion: #{vars['task']}"
end

def call_api(_prompt, options, context)
  vars = context["vars"]
  model = options.dig("config", "model")
  role = Modelfile.load(vars["role"], tier: "") # only its SYSTEM and PARAMETERs
  api = OllamaAPI.new
  answer = +""
  # streamed: no read timeout while a slow GPU writes a long answer
  last = api.chat(role.messages({ role: "user", content: task_message(vars) }),
                  model: model, options: role.options, format: vars["format"]) do |chunk|
    answer << chunk["message"]["content"]
  end
  completion = last["eval_count"].to_i
  seconds = last["eval_duration"].to_i / 1e9
  {
    output: answer,
    tokenUsage: { prompt: last["prompt_eval_count"].to_i, completion: completion,
                  total: last["prompt_eval_count"].to_i + completion },
    metadata: { tokensPerSecond: seconds.positive? ? (completion / seconds).round(1) : nil }
  }
rescue OllamaAPI::Error => e
  { error: "#{model}: #{e.message}" }
rescue SystemCallError, SocketError, Net::ReadTimeout => e
  { error: "Ollama at #{api.url}: #{e.message}" }
end
