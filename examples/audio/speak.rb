# Text to speech (English and 17 other languages) with lfm3-audio.
#   bin/example audio/speak.rb "Hello! This audio was made on my laptop." [out.wav]
#   cat text.txt | bin/example audio/speak.rb - reading.wav
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/speech"

text = ARGV.first == "-" || ARGV.empty? ? $stdin.read : ARGV.first
abort 'Usage: bin/example audio/speak.rb "text" [out.wav]' if text.strip.empty?
out = ARGV[1] || "speech.wav"

Speech.to_wav(OllamaAPI.new, text, out)
puts "Saved #{out} (#{(File.size(out) - 44) / (Speech::RATE * 2.0)} s). Play it: ffplay -autoexit #{out}"
