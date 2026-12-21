# Grades an essay on the 5 ENEM competencies, with structured output.
#   bin/example essay/grade.rb examples/essay/sample.txt ["topic"]
require "json"
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/modelfile"

path = ARGV.first or abort 'Usage: bin/example essay/grade.rb <essay.txt> ["topic"]'
essay = File.read(path).strip
topic = ARGV[1]

SCORES = [0, 40, 80, 120, 160, 200].freeze
competency = {
  type: "object",
  properties: {
    score: { type: "integer", enum: SCORES },
    reason: { type: "string" },
    how_to_improve: { type: "string" }
  },
  required: %w[score reason how_to_improve]
}
SCHEMA = {
  type: "object",
  properties: {
    competencies: { type: "array", items: competency, minItems: 5, maxItems: 5 },
    strengths: { type: "string" }
  },
  required: %w[competencies strengths]
}.freeze

words = essay.split.size
warn "Warning: #{words} words. ENEM gives zero to very short texts (under 7 lines)." if words < 80

grader = Modelfile.load("essay-grader")
request = +"Grade the essay below."
request << " Assigned topic: #{topic}." if topic
request << "\n\n#{essay}"
response = OllamaAPI.new.chat(grader.messages({ role: "user", content: request }),
                              model: grader.from, format: SCHEMA, options: grader.options)
abort "Ollama: #{response.code} #{response.body}" unless response.success?

grading = JSON.parse(response["message"]["content"])
scores = grading["competencies"].map { |c| c["score"].to_i.clamp(0, 200) }
grading["competencies"].each_with_index do |c, i|
  puts "Competency #{i + 1}: #{scores[i]}", "  #{c['reason']}", "  To improve: #{c['how_to_improve']}", ""
end
puts "Strengths: #{grading['strengths']}", ""
puts "TOTAL: #{scores.sum} / 1000"
puts "(graded by a small model: use it for practice, not to predict the official score)"
