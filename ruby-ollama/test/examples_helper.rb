require 'minitest/autorun'
require 'open3'
require 'rbconfig'
require_relative 'support/fake_server'

# Runs a script of examples/ against a FakeServer standing in for Ollama
# (OLLAMA_HOST and COMFYUI_URL point to it; no MODEL_TIER unless env sets it) and returns [stdout, stderr, status, requests].
module ExamplesHelper
  EXAMPLES = File.expand_path('../../examples', __dir__)

  def run_example(script, *args, responses:, stdin: '', env: {}, chdir: Dir.pwd)
    fake = FakeServer.new(responses)
    out, err, status = Open3.capture3({ 'OLLAMA_HOST' => fake.url, 'COMFYUI_URL' => fake.url, 'COMFYUI_POLL' => '0.01', 'MODEL_TIER' => '' }.merge(env),
                                      RbConfig.ruby, File.join(EXAMPLES, script), *args,
                                      stdin_data: stdin, chdir: chdir)
    [out, err, status, fake.requests]
  ensure
    fake&.stop
  end

  # A streamed (NDJSON) answer, as Ollama sends it.
  def ndjson(*objects)
    objects.map(&:to_json).join("\n") + "\n"
  end

  def generate_stream(*texts)
    ndjson(*texts.map { |t| { response: t, done: false } }, { response: '', done: true })
  end

  def chat_stream(*texts)
    ndjson(*texts.map { |t| { message: { role: 'assistant', content: t }, done: false } },
           { message: { role: 'assistant', content: '' }, done: true })
  end
end
