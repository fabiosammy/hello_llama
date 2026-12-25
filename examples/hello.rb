# The smallest example: which Ollama answers, which models it has, and a
# streamed answer.  bin/example hello.rb ["your question"]
require_relative "../ruby-ollama/ollama_api"
require_relative "lib/modelfile"

api = OllamaAPI.new
puts "Ollama #{api.version['version']}"
puts "Models: #{api.list_models['models'].map { |m| m['name'] }.join(', ')}"

question = ARGV.first || "Say hello in one short sentence."
puts "\n> #{question}\n\n"
api.ask(question, model: Modelfile.load("assistant").from) { |chunk| print chunk["response"] }
puts
