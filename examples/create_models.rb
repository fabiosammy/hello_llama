# Creates the models of models/*.Modelfile in Ollama (storyteller, essay-grader...)
# with the base model of your MODEL_TIER, so Open WebUI and `ollama run` use the
# same model as the scripts. Run it again after changing MODEL_TIER or a Modelfile.
#   bin/example create_models.rb
# Models FROM a GGUF file (muse-glimmer-lite) are left out: see the main README.
require_relative "../ruby-ollama/ollama_api"
require_relative "lib/modelfile"

api = OllamaAPI.new
pulled = api.list_models["models"].map { |m| m["name"] }
missing = []
Modelfile.all.reject(&:file?).each do |mf|
  base = mf.from.include?(":") ? mf.from : "#{mf.from}:latest"
  unless pulled.include?(base)
    missing << mf.from
    puts "skip #{mf.name}: #{mf.from} is not pulled"
    next
  end
  api.create(mf.name, from: mf.from, system: mf.system, parameters: mf.options.empty? ? nil : mf.options)
  puts "ok   #{mf.name} <- #{mf.from}"
end
missing.uniq.each { |m| puts "Pull it: docker compose exec ollama ollama pull #{m}" }
