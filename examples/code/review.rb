# Reviews a source file with the code-reviewer model settings (models/code-reviewer.Modelfile).
#   bin/example code/review.rb path/to/file.rb
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/modelfile"

path = ARGV.first or abort "Usage: bin/example code/review.rb <file>"
code = File.read(path)
reviewer = Modelfile.load("code-reviewer")

prompt = "Revise o arquivo `#{File.basename(path)}`:\n\n```\n#{code}\n```"
OllamaAPI.new.chat(reviewer.messages({ role: "user", content: prompt }),
                   model: reviewer.from, options: reviewer.options) do |chunk|
  print chunk["message"]["content"]
end
puts
