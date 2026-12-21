# Text to speech (Portuguese and 17 other languages) with lfm3-audio.
#   bin/example audio/falar.rb "Olá! Este áudio foi gerado no meu notebook." [saida.wav]
#   cat texto.txt | bin/example audio/falar.rb - leitura.wav
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/speech"

text = ARGV.first == "-" || ARGV.empty? ? $stdin.read : ARGV.first
abort 'Usage: bin/example audio/falar.rb "text" [out.wav]' if text.strip.empty?
out = ARGV[1] || "fala.wav"

Speech.to_wav(OllamaAPI.new, text, out)
puts "Saved #{out} (#{(File.size(out) - 44) / (Speech::RATE * 2.0)} s). Play it: ffplay -autoexit #{out}"
