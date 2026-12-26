require_relative '../examples_helper'

class HelloExampleTest < Minitest::Test
  include ExamplesHelper

  def test_prints_version_models_and_the_streamed_answer
    out, err, status, requests = run_example(
      'hello.rb', 'Hi?',
      responses: {
        '/api/version' => [200, { version: '0.40.25' }.to_json],
        '/api/tags' => [200, { models: [{ name: 'qwen3:8b' }] }.to_json],
        '/api/generate' => [200, generate_stream('Hello', '!'), 3]
      }
    )

    assert status.success?, err
    assert_includes out, 'Ollama 0.40.25'
    assert_includes out, 'Models: qwen3:8b'
    assert_includes out, 'Hello!'
    assert_equal 'Hi?', requests.last.body['prompt']
    assert_equal 'qwen3:8b', requests.last.body['model']
  end

  def test_model_tier_4gb_uses_the_smaller_model
    _out, err, status, requests = run_example(
      'hello.rb', 'Hi?', env: { 'MODEL_TIER' => '4gb' },
      responses: {
        '/api/version' => [200, { version: '0.40.25' }.to_json],
        '/api/tags' => [200, { models: [] }.to_json],
        '/api/generate' => [200, generate_stream('Hello')]
      }
    )

    assert status.success?, err
    assert_equal 'qwen3:4b', requests.last.body['model']
  end

  def test_create_models_uses_the_tier_and_skips_what_is_not_pulled
    out, err, status, requests = run_example(
      'create_models.rb', env: { 'MODEL_TIER' => '6gb' },
      responses: {
        '/api/tags' => [200, { models: [{ name: 'gemma4:e2b' }, { name: 'qwen3:8b' }] }.to_json],
        '/api/create' => [200, { status: 'success' }.to_json]
      }
    )

    assert status.success?, err
    creates = requests.select { |r| r.path == '/api/create' }.to_h { |r| [r.body['model'], r.body] }
    assert_equal %w[assistant essay-grader science-writer storyteller], creates.keys.sort
    assert_equal 'gemma4:e2b', creates['storyteller']['from']
    assert_equal({ 'temperature' => 1, 'top_k' => 64, 'top_p' => 0.95, 'num_ctx' => 16_384 }, creates['storyteller']['parameters'])
    assert_match(/fantasy narrator/, creates['storyteller']['system'])
    assert_equal false, creates['storyteller']['stream']
    refute creates['assistant'].key?('parameters')
    assert_includes out, 'skip code-reviewer: qwen2.5-coder:7b is not pulled'
    assert_includes out, 'Pull them: bin/pull qwen2.5-coder:7b'
    refute_includes out, 'muse-glimmer-lite'
  end
end
