# Text to image with Z-Image-Turbo on ComfyUI (8 steps, 1024x1024 by default).
#   bin/example image/generate_image.rb "a lighthouse on a cliff at sunset, watercolor"
#   bin/example image/generate_image.rb --expand "an astronaut cat"   # the assistant model writes the prompt
#   options: --size 768 (smaller and faster)  --seed 42 (same seed + prompt = same image)
#            --keep (keep the models loaded for the next run)
# The text model is unloaded after --expand and ComfyUI's models after the image,
# so both fit one modest GPU in turn.
require "optparse"
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/comfyui"
require_relative "../lib/modelfile"

options = { size: 1024, seed: rand(2**31) }
OptionParser.new do |o|
  o.banner = 'Usage: bin/example image/generate_image.rb [--expand] [--size N] [--seed N] "prompt"'
  o.on("--expand", "turn a short idea into a detailed English prompt with the assistant model")
  o.on("--size N", Integer, "width and height, a multiple of 16")
  o.on("--seed N", Integer)
  o.on("--keep", "keep ComfyUI's models in memory (faster next run, but Ollama gets less GPU)")
end.parse!(into: options)
prompt = ARGV.join(" ")
abort "Give a prompt" if prompt.strip.empty?

if options[:expand]
  system_prompt = "You write prompts for an image model. Turn the idea into one English paragraph of at most " \
                  "60 words: subject, setting, style, lighting, composition. Output only the prompt."
  prompt = OllamaAPI.new.ask(prompt, model: Modelfile.load("assistant").from, system: system_prompt,
                                     options: { temperature: 0.7 }, keep_alive: 0)["response"].strip
  puts "Prompt: #{prompt}"
end

workflow = ComfyUI.workflow(File.join(__dir__, "workflows", "z_image_turbo_int8.json"))
workflow["27"]["inputs"]["text"] = prompt
workflow["13"]["inputs"].merge!("width" => options[:size], "height" => options[:size])
workflow["3"]["inputs"]["seed"] = options[:seed]

$stderr.print "Generating (seed #{options[:seed]})"
ComfyUI.new.run(workflow, free: !options[:keep]).each do |filename, bytes|
  out = "image-#{options[:seed]}#{File.extname(filename)}"
  File.binwrite(out, bytes)
  puts "Saved #{out}"
end
