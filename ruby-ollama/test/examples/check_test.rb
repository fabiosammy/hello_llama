require_relative '../examples_helper'
require 'tmpdir'

class CheckExampleTest < Minitest::Test
  include ExamplesHelper

  GiB = 1024**3

  # Ollama's log: started without the q8_0 cache, and a warning about flash attention.
  LOG = <<~LOG.freeze
    time=2026-12-26T10:00:00Z level=INFO source=routes.go:1 msg="server config" env="map[OLLAMA_FLASH_ATTENTION:true OLLAMA_KV_CACHE_TYPE: OLLAMA_NUM_PARALLEL:1 OLLAMA_ORIGINS:[http://localhost app://*]]"
    time=2026-12-26T10:00:05Z level=WARN source=server.go:1 msg="flash attention enabled but not supported by gpu"
  LOG

  def stats
    { response: '', done: true, load_duration: 2_000_000_000, prompt_eval_count: 20, prompt_eval_duration: 50_000_000,
      eval_count: 128, eval_duration: 4_000_000_000 }
  end

  def ps_models
    [{ name: 'qwen3:8b', model: 'qwen3:8b', size: 6 * GiB, size_vram: 6 * GiB, context_length: 16_384 },
     { name: 'gemma4:e2b', model: 'gemma4:e2b', size: 5 * GiB, size_vram: 4 * GiB, context_length: 16_384 }]
  end

  def responses
    ps_calls = 0
    {
      '/api/version' => [200, { version: '0.40.25' }.to_json],
      '/api/tags' => [200, { models: %w[qwen3:8b gemma4:e2b nomic-embed-text:v1.5 lfm3-audio:latest].map { |n| { name: n } } }.to_json],
      # the first call: a model left loaded by somebody else
      '/api/ps' => lambda { |_|
        ps_calls += 1
        [200, { models: ps_calls == 1 ? [{ name: 'llama3:latest' }] : ps_models }.to_json]
      },
      '/api/generate' => ->(r) { r.body['prompt'] ? [200, ndjson({ response: 'Cold.', done: false }, stats), 2] : [200, '{}'] },
      '/api/embed' => [200, { embeddings: [[0.1] * 768] }.to_json],
      '/v1/audio/speech' => [200, "RIFF#{"\0" * 40}#{"\0" * 96_000}", 1, 'audio/wav'],
      '/system_stats' => [200, { system: { comfyui_version: '0.4.0' },
                                 devices: [{ name: 'cuda:0 NVIDIA GeForce GTX 1060 6GB', type: 'cuda',
                                             vram_total: 6 * GiB, vram_free: 5 * GiB }] }.to_json]
    }
  end

  def with_files
    Dir.mktmpdir do |dir|
      docker = File.join(dir, 'docker')
      File.write(File.join(dir, 'log'), LOG)
      File.write(docker, "#!/bin/sh\ncat '#{dir}/log'\n")
      File.chmod(0o755, docker)
      env_file = File.join(dir, '.env')
      File.write(env_file, "MODEL_TIER=6gb\nOLLAMA_NUM_PARALLEL=1\nOLLAMA_FLASH_ATTENTION=1\nOLLAMA_KV_CACHE_TYPE=q8_0\n")
      yield({ 'DOCKER' => docker, 'ENV_FILE' => env_file, 'MODEL_TIER' => '6gb' })
    end
  end

  def test_checks_settings_models_and_speed_of_the_tier
    with_files do |env|
      out, err, status, requests = run_example('check.rb', env: env, responses: responses)

      assert status.success?, out + err
      assert_includes out, 'ok   Ollama 0.40.25 at http://127.0.0.1:'
      assert_includes out, 'ok   MODEL_TIER=6gb'
      # the savers: two reached Ollama, the cache did not
      assert_includes out, 'ok   OLLAMA_NUM_PARALLEL=1 (Ollama runs with 1)'
      assert_includes out, 'ok   OLLAMA_FLASH_ATTENTION=1 (Ollama runs with true)'
      assert_includes out, 'warn OLLAMA_KV_CACHE_TYPE=q8_0 in .env, but Ollama runs with its default'
      assert_includes out, 'warn Ollama log: flash attention enabled but not supported by gpu'
      # the models of the tier
      assert_includes out, 'ok   qwen3:8b (assistant, science-writer)'
      assert_includes out, 'ok   gemma4:e2b (essay-grader, storyteller)'
      assert_includes out, 'warn qwen2.5-coder:7b is not pulled (code-reviewer)'
      assert_includes out, 'ok   lfm3-audio (audio)'
      assert_includes out, 'Pull them: bin/pull'
      # speed: the loaded model is unloaded first, each one is unloaded after
      assert_includes out, 'Unloading llama3:latest'
      assert_match(/qwen3:8b\s+2\.0 s\s+400\.0 tok\/s\s+32\.0 tok\/s\s+100%\s+16384/, out)
      assert_match(/gemma4:e2b .* 80%/, out)
      assert_includes out, 'warn gemma4:e2b: 20% of it runs on the CPU'
      runs = requests.select { |r| r.path == '/api/generate' && r.body['prompt'] }
      assert_equal %w[qwen3:8b gemma4:e2b], runs.map { |r| r.body['model'] }
      assert_equal({ 'num_predict' => 128, 'temperature' => 0, 'seed' => 1, 'num_ctx' => 16_384 }, runs.last.body['options'])
      unloads = requests.select { |r| r.path == '/api/generate' && r.body['keep_alive'] == 0 }.map { |r| r.body['model'] }
      assert_equal %w[llama3:latest qwen3:8b gemma4:e2b nomic-embed-text:v1.5 lfm3-audio], unloads
      # the rest
      assert_includes out, 'ok   embeddings: 768 dimensions'
      assert_includes out, 'ok   voice: 2.0 s of speech'
      assert_includes out, 'ok   ComfyUI 0.4.0: cuda:0 NVIDIA GeForce GTX 1060 6GB, 6144 MiB, 5120 MiB free'
      assert_includes out, '0 failed, 4 warnings.'
    end
  end

  def test_ollama_not_answering_fails
    out, _err, status, = run_example('check.rb', env: { 'OLLAMA_HOST' => '127.0.0.1:1' }, responses: {})

    refute status.success?
    assert_includes out, 'FAIL Ollama is not answering at http://127.0.0.1:1'
    assert_includes out, 'docker compose up -d'
  end

  def test_named_models_only_and_failures
    out, _err, status, = run_example(
      'check.rb', 'qwen3:4b', 'phi9:1b',
      env: { 'DOCKER' => '/nonexistent/docker', 'ENV_FILE' => '/nonexistent/.env' },
      responses: responses.merge(
        '/api/tags' => [200, { models: [{ name: 'qwen3:4b' }] }.to_json],
        '/api/ps' => [200, { models: [] }.to_json],
        '/api/generate' => [500, { error: 'model requires more system memory' }.to_json]
      )
    )

    refute status.success?
    assert_includes out, 'warn MODEL_TIER is not set'
    assert_includes out, 'skip Ollama log: could not read it'
    assert_includes out, 'FAIL qwen3:4b: HTTP 500'
    assert_includes out, 'FAIL phi9:1b is not pulled'
    refute_includes out, 'Unloading'
    refute_includes out, 'embeddings:'
    refute_includes out, 'ComfyUI'
    assert_match(/2 failed, \d+ warnings\./, out)
  end
end
