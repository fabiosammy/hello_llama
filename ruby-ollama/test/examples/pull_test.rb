require_relative '../examples_helper'

class PullExampleTest < Minitest::Test
  include ExamplesHelper

  def progress
    ndjson({ status: 'pulling manifest' },
           { status: 'pulling 3b8a1c2d4e5f6789', digest: 'sha256:3b8a', total: 2_500_000_000, completed: 1_000_000_000 },
           { status: 'pulling 3b8a1c2d4e5f6789', digest: 'sha256:3b8a', total: 2_500_000_000, completed: 2_500_000_000 },
           { status: 'verifying sha256 digest' }, { status: 'writing manifest' }, { status: 'success' })
  end

  def test_pulls_the_tier_models_that_are_missing
    out, err, status, requests = run_example(
      'pull.rb', env: { 'MODEL_TIER' => '4gb' },
      responses: {
        '/api/tags' => [200, { models: [{ name: 'gemma4:e2b' }, { name: 'lfm3-audio:latest' }] }.to_json],
        '/api/pull' => [200, progress, 3]
      }
    )

    assert status.success?, out + err
    assert_includes out, 'Models for MODEL_TIER=4gb'
    assert_includes out, 'ok   gemma4:e2b (already pulled)'
    assert_includes out, 'ok   lfm3-audio (already pulled)'
    assert_includes out, 'qwen3:4b: pulling 1.0 GB / 2.5 GB'
    refute_includes out, '3b8a1c2d'
    assert_includes out, 'ok   qwen3:4b'
    assert_includes out, 'Next: bin/check'
    pulls = requests.select { |r| r.path == '/api/pull' }.map(&:body)
    assert_equal %w[qwen3:4b qwen2.5-coder:3b nomic-embed-text:v1.5], pulls.map { |b| b['model'] }
    assert pulls.all? { |b| b['stream'] == true }
  end

  def test_named_models_and_a_failure
    out, _err, status, requests = run_example(
      'pull.rb', 'qwen2.5-coder:1.5b-base', 'nosuch:1b',
      responses: {
        '/api/tags' => [200, { models: [] }.to_json],
        '/api/pull' => lambda { |r|
          if r.body['model'] == 'nosuch:1b'
            [200, ndjson({ status: 'pulling manifest' }, { error: 'pull model manifest: file does not exist' })]
          else
            [200, progress]
          end
        }
      }
    )

    refute status.success?
    assert_includes out, 'ok   qwen2.5-coder:1.5b-base'
    assert_includes out, 'FAIL nosuch:1b: pull model manifest: file does not exist'
    assert_equal %w[qwen2.5-coder:1.5b-base nosuch:1b], requests.select { |r| r.path == '/api/pull' }.map { |r| r.body['model'] }
  end

  def test_ollama_not_answering
    out, err, status, = run_example('pull.rb', env: { 'OLLAMA_HOST' => '127.0.0.1:1' }, responses: {})

    refute status.success?
    assert_includes out + err, 'FAIL Ollama is not answering at http://127.0.0.1:1'
  end
end
