# Text to image with Z-Image-Turbo on ComfyUI (8 steps, 1024x1024 by default).
#   bin/example image/gerar_imagem.rb "a lighthouse on a cliff at sunset, watercolor"
#   bin/example image/gerar_imagem.rb --expandir "um gato astronauta"   # qwen3 writes the detailed prompt
#   options: --tamanho 768 (smaller and faster)  --seed 42 (same seed + prompt = same image)
#            --manter (keep the models loaded for the next run)
# The text model is unloaded after --expandir and ComfyUI's models after the image,
# so both fit one modest GPU in turn.
require "optparse"
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/comfyui"

options = { tamanho: 1024, seed: rand(2**31) }
OptionParser.new do |o|
  o.banner = 'Usage: bin/example image/gerar_imagem.rb [--expandir] [--tamanho N] [--seed N] "prompt"'
  o.on("--expandir", "turn a short idea into a detailed English prompt with qwen3:8b")
  o.on("--tamanho N", Integer, "width and height, a multiple of 16")
  o.on("--seed N", Integer)
  o.on("--manter", "keep ComfyUI's models in memory (faster next run, but Ollama gets less GPU)")
end.parse!(into: options)
prompt = ARGV.join(" ")
abort "Give a prompt" if prompt.strip.empty?

if options[:expandir]
  system_prompt = "You write prompts for an image model. Turn the idea into one English paragraph of at most " \
                  "60 words: subject, setting, style, lighting, composition. Output only the prompt."
  prompt = OllamaAPI.new.ask(prompt, system: system_prompt, options: { temperature: 0.7 },
                                 keep_alive: 0)["response"].strip
  puts "Prompt: #{prompt}"
end

workflow = ComfyUI.workflow(File.join(__dir__, "workflows", "z_image_turbo_int8.json"))
workflow["27"]["inputs"]["text"] = prompt
workflow["13"]["inputs"].merge!("width" => options[:tamanho], "height" => options[:tamanho])
workflow["3"]["inputs"]["seed"] = options[:seed]

$stderr.print "Generating (seed #{options[:seed]})"
ComfyUI.new.run(workflow, free: !options[:manter]).each do |filename, bytes|
  out = "imagem-#{options[:seed]}#{File.extname(filename)}"
  File.binwrite(out, bytes)
  puts "Saved #{out}"
end
