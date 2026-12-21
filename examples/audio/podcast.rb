# A short narrated episode: a chat model writes the script, lfm3-audio reads it.
#   bin/example audio/podcast.rb "a história do café no Brasil"
# Needs qwen3:8b and lfm3-audio (5.2 + 1.7 GB): the writer is unloaded before the voice
# loads, so each one gets the whole GPU.
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/speech"

topic = ARGV.first || "por que o céu é azul"
api = OllamaAPI.new

puts "Writing the script..."
system_prompt = "Você escreve roteiros de podcast para serem lidos em voz alta, em português do Brasil: " \
                "frases curtas, tom de conversa, sem títulos, listas, emojis ou markdown, e números por extenso."
script = api.ask("Escreva um episódio de cerca de um minuto (150 palavras) sobre: #{topic}",
                 system: system_prompt, options: { temperature: 0.8 },
                 keep_alive: 0)["response"]
File.write("podcast.txt", script)
puts script, "", "Speaking..."

Speech.to_wav(api, script, "podcast.wav")
puts "Saved podcast.wav and podcast.txt. Play it: ffplay -autoexit podcast.wav"
