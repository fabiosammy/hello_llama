# Text to video with Wan 2.1 1.3B on ComfyUI: 832x480, 33 frames (2 s at 16 fps)
# by default. Slow on a laptop: expect many minutes per clip.
#   bin/example video/generate_video.rb "a fox running through a snowy forest, tracking camera"
#   bin/example video/generate_video.rb --expand "a paper boat drifting down a river"
#   options: --frames 17 (shorter, faster; 4n+1)  --steps 20 (faster, rougher)  --seed 42
#            --keep (keep the models loaded for the next run)
require "optparse"
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/comfyui"
require_relative "../lib/modelfile"

options = { frames: 33, steps: 30, seed: rand(2**31) }
OptionParser.new do |o|
  o.banner = 'Usage: bin/example video/generate_video.rb [--expand] [--frames N] [--steps N] [--seed N] "prompt"'
  o.on("--expand", "turn a short idea into a detailed English prompt with the assistant model")
  o.on("--frames N", Integer, "frames, 4n+1 (17, 33, 49, 81); 16 per second")
  o.on("--steps N", Integer, "sampling steps")
  o.on("--seed N", Integer)
  o.on("--keep", "keep ComfyUI's models in memory (faster next run, but Ollama gets less GPU)")
end.parse!(into: options)
prompt = ARGV.join(" ")
abort "Give a prompt" if prompt.strip.empty?
abort "--frames must be 4n+1 (17, 33, 49...)" unless (options[:frames] - 1) % 4 == 0

if options[:expand]
  system_prompt = "You write prompts for a text-to-video model. Turn the idea into one English paragraph of at " \
                  "most 60 words: subject, what moves and how, camera movement, setting, lighting. " \
                  "Output only the prompt."
  prompt = OllamaAPI.new.ask(prompt, model: Modelfile.load("assistant").from, system: system_prompt,
                                     options: { temperature: 0.7 }, keep_alive: 0)["response"].strip
  puts "Prompt: #{prompt}"
end

workflow = ComfyUI.workflow(File.join(__dir__, "workflows", "wan2.1_t2v_1.3B.json"))
workflow["6"]["inputs"]["text"] = prompt
workflow["40"]["inputs"]["length"] = options[:frames]
workflow["3"]["inputs"].merge!("seed" => options[:seed], "steps" => options[:steps])

$stderr.print "Generating #{options[:frames]} frames (seed #{options[:seed]}), this takes a while"
ComfyUI.new.run(workflow, free: !options[:keep]).each do |filename, bytes|
  out = "video-#{options[:seed]}#{File.extname(filename)}"
  File.binwrite(out, bytes)
  puts "Saved #{out}"
end
