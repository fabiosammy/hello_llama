# Speech to text from a WAV file with lfm3-audio, or translated with --to=en.
#   bin/example audio/transcribe.rb meeting.wav [en]
#   bin/example audio/transcribe.rb meeting.wav --to=en
# Other formats: ffmpeg -i audio.mp3 -ar 16000 -ac 1 audio.wav
require_relative "../../ruby-ollama/ollama_api"

path = ARGV.first or abort "Usage: bin/example audio/transcribe.rb <file.wav> [language | --to=en]"
abort "#{path}: not found" unless File.exist?(path)
api = OllamaAPI.new

if (target = ARGV[1].to_s[/\A--to=(\w+)\z/, 1])
  puts api.translate(path, to: target)
else
  puts api.transcribe(path, language: ARGV[1])
end
