# Interactive choose-your-own-adventure: the model narrates a scene and offers
# three options; type a number or your own action ("sair" to stop). Uses
# world.json from world.rb when it exists.  bin/example fantasy/adventure.rb
require "json"
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/modelfile"

KEEP_TURNS = 8 # older scenes are dropped, so the context (and memory) stays small

storyteller = Modelfile.load("storyteller")
api = OllamaAPI.new
setting = File.exist?("world.json") ? "Use este mundo:\n#{File.read('world.json')}" : "Invente um mundo de fantasia original."
opening = { role: "user", content: "#{setting}\n\nComece a aventura com a primeira cena." }
history = []

loop do
  messages = storyteller.messages(opening, *history.last(KEEP_TURNS * 2))
  scene = +""
  api.chat(messages, model: storyteller.from, options: storyteller.options) do |chunk|
    text = chunk["message"]["content"]
    scene << text
    print text
  end
  history << { role: "assistant", content: scene }

  print "\n\n> "
  action = $stdin.gets&.strip
  break if action.nil? || action.empty? || action.casecmp?("sair")

  history << { role: "user", content: action.match?(/\A[1-3]\z/) ? "Escolho a opção #{action}." : action }
  puts
end
puts "\nFim da aventura."
