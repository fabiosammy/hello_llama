# Text to video with Wan 2.1 1.3B on ComfyUI: 832x480, 33 frames (2 s at 16 fps)
# by default. Slow on a laptop: expect many minutes per clip.
#   bin/example video/gerar_video.rb "a fox running through a snowy forest, tracking camera"
#   bin/example video/gerar_video.rb --expandir "um barco de papel num rio"
#   options: --quadros 17 (shorter, faster; 4n+1)  --passos 20 (faster, rougher)  --seed 42
#            --manter (keep the models loaded for the next run)
require "optparse"
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/comfyui"

options = { quadros: 33, passos: 30, seed: rand(2**31) }
OptionParser.new do |o|
  o.banner = 'Usage: bin/example video/gerar_video.rb [--expandir] [--quadros N] [--passos N] [--seed N] "prompt"'
  o.on("--expandir", "turn a short idea into a detailed English prompt with qwen3:8b")
  o.on("--quadros N", Integer, "frames, 4n+1 (17, 33, 49, 81); 16 per second")
  o.on("--passos N", Integer, "sampling steps")
  o.on("--seed N", Integer)
  o.on("--manter", "keep ComfyUI's models in memory (faster next run, but Ollama gets less GPU)")
end.parse!(into: options)
prompt = ARGV.join(" ")
abort "Give a prompt" if prompt.strip.empty?
abort "--quadros must be 4n+1 (17, 33, 49...)" unless (options[:quadros] - 1) % 4 == 0

if options[:expandir]
  system_prompt = "You write prompts for a text-to-video model. Turn the idea into one English paragraph of at " \
                  "most 60 words: subject, what moves and how, camera movement, setting, lighting. " \
                  "Output only the prompt."
  prompt = OllamaAPI.new.ask(prompt, system: system_prompt, options: { temperature: 0.7 },
                                 keep_alive: 0)["response"].strip
  puts "Prompt: #{prompt}"
end

workflow = ComfyUI.workflow(File.join(__dir__, "workflows", "wan2.1_t2v_1.3B.json"))
workflow["6"]["inputs"]["text"] = prompt
workflow["40"]["inputs"]["length"] = options[:quadros]
workflow["3"]["inputs"].merge!("seed" => options[:seed], "steps" => options[:passos])

$stderr.print "Generating #{options[:quadros]} frames (seed #{options[:seed]}), this takes a while"
ComfyUI.new.run(workflow, free: !options[:manter]).each do |filename, bytes|
  out = "video-#{options[:seed]}#{File.extname(filename)}"
  File.binwrite(out, bytes)
  puts "Saved #{out}"
end
