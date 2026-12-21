# A short narrated episode: a chat model writes the script, lfm3-audio reads it.
#   bin/example audio/podcast.rb "the history of coffee"
# Needs the assistant model (qwen3:8b, 5.2 GB) and lfm3-audio (1.7 GB): the writer is
# unloaded before the voice loads, so each one gets the whole GPU.
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/speech"
require_relative "../lib/modelfile"

topic = ARGV.first || "why the sky is blue"
api = OllamaAPI.new

puts "Writing the script..."
system_prompt = "You write podcast scripts to be read aloud: short sentences, a conversational tone, " \
                "no titles, lists, emojis or markdown, and numbers spelled out."
script = api.ask("Write an episode of about one minute (150 words) about: #{topic}",
                 model: Modelfile.load("assistant").from, system: system_prompt, options: { temperature: 0.8 },
                 keep_alive: 0)["response"]
File.write("podcast.txt", script)
puts script, "", "Speaking..."

Speech.to_wav(api, script, "podcast.wav")
puts "Saved podcast.wav and podcast.txt. Play it: ffplay -autoexit podcast.wav"
