# Speech to text from a WAV file with lfm3-audio, or translated with --para=en.
#   bin/example audio/transcrever.rb reuniao.wav [pt]
#   bin/example audio/transcrever.rb reuniao.wav --para=en
# Other formats: ffmpeg -i audio.mp3 -ar 16000 -ac 1 audio.wav
require_relative "../../ruby-ollama/ollama_api"

path = ARGV.first or abort "Usage: bin/example audio/transcrever.rb <file.wav> [language | --para=en]"
abort "#{path}: not found" unless File.exist?(path)
api = OllamaAPI.new

if (target = ARGV[1].to_s[/\A--para=(\w+)\z/, 1])
  puts api.translate(path, to: target)
else
  puts api.transcribe(path, language: ARGV[1])
end
