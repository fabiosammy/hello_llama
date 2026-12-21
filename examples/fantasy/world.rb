# Creates a fantasy world as structured output and saves it to world.json,
# which adventure.rb then uses.  bin/example fantasy/world.rb ["theme"]
require "json"
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/modelfile"

theme = ARGV.first || "um arquipélago onde a magia vem das marés"
named = { type: "object", properties: { name: { type: "string" }, description: { type: "string" } },
          required: %w[name description] }
SCHEMA = {
  type: "object",
  properties: {
    name: { type: "string" },
    magic: { type: "string", description: "how magic works and what it costs" },
    regions: { type: "array", items: named, minItems: 3, maxItems: 5 },
    factions: { type: "array", items: named, minItems: 2, maxItems: 4 },
    conflict: { type: "string", description: "the tension that starts the story" },
    protagonist: named
  },
  required: %w[name magic regions factions conflict protagonist]
}.freeze

storyteller = Modelfile.load("storyteller")
response = OllamaAPI.new.chat(
  [{ role: "user", content: "Crie um mundo de fantasia original com o tema: #{theme}. Em português do Brasil." }],
  model: storyteller.from, format: SCHEMA, options: storyteller.options
)
abort "Ollama: #{response.code} #{response.body}" unless response.success?

world = JSON.parse(response["message"]["content"])
File.write("world.json", JSON.pretty_generate(world))

puts "# #{world['name']}", "", "Magia: #{world['magic']}", ""
puts "Regiões:", world["regions"].map { |r| "- #{r['name']}: #{r['description']}" }, ""
puts "Facções:", world["factions"].map { |f| "- #{f['name']}: #{f['description']}" }, ""
puts "Conflito: #{world['conflict']}", "Protagonista: #{world['protagonist']['name']}", ""
puts "Saved to world.json. Now: bin/example fantasy/adventure.rb"
