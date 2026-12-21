# Suggests a Conventional Commits message for the staged changes, as structured
# output (a JSON schema the model must follow).
#   git add -p && bin/example code/commit_message.rb
#   git diff | bin/example code/commit_message.rb -     (any diff on stdin)
require "json"
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/modelfile"

diff = ARGV.first == "-" ? $stdin.read : `git diff --staged`
abort "Nothing staged: git add some changes, or pipe a diff with -" if diff.strip.empty?

SCHEMA = {
  type: "object",
  properties: {
    type: { type: "string", enum: %w[feat fix docs style refactor perf test build ci chore] },
    scope: { type: "string" },
    subject: { type: "string", description: "imperative, at most 60 characters, no final period" },
    body: { type: "string", description: "why the change was made, wrapped at 72 columns" }
  },
  required: %w[type subject body]
}.freeze

reviewer = Modelfile.load("code-reviewer")
response = OllamaAPI.new.chat(
  [{ role: "user", content: "Write the commit message for this diff, in English:\n\n#{diff[0, 12_000]}" }],
  model: reviewer.from, format: SCHEMA, options: reviewer.options
)
abort "Ollama: #{response.code} #{response.body}" unless response.success?

message = JSON.parse(response["message"]["content"])
scope = message["scope"].to_s.strip.empty? ? "" : "(#{message['scope']})"
puts "#{message['type']}#{scope}: #{message['subject']}", "", message["body"]
