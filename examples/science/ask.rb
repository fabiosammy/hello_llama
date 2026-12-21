# Answers a question with the passages of science-index.json closest to it,
# citing them as [1], [2]...  bin/example science/ask.rb "your question"
require "json"
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/modelfile"

question = ARGV.first or abort 'Usage: bin/example science/ask.rb "question"'
abort "Run bin/example science/index.rb first" unless File.exist?("science-index.json")

TOP = 4
index = JSON.parse(File.read("science-index.json"))
api = OllamaAPI.new

def cosine(a, b)
  dot = a.zip(b).sum { |x, y| x * y }
  dot / (Math.sqrt(a.sum { |x| x * x }) * Math.sqrt(b.sum { |x| x * x }))
end

query = api.embed("search_query: #{question}", model: index["model"]).first
best = index["chunks"].max_by(TOP) { |chunk| cosine(query, chunk["vector"]) }

sources = best.each_with_index.map { |chunk, i| "[#{i + 1}] (#{chunk['source']})\n#{chunk['text']}" }.join("\n\n")
writer = Modelfile.load("science-writer")
prompt = "Sources:\n\n#{sources}\n\nQuestion: #{question}"
api.chat(writer.messages({ role: "user", content: prompt }), model: writer.from, options: writer.options) do |chunk|
  print chunk["message"]["content"]
end
puts "", "", "Sources:", best.each_with_index.map { |chunk, i| "[#{i + 1}] #{chunk['source']}" }
