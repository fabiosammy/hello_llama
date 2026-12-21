require_relative '../examples_helper'

class HelloExampleTest < Minitest::Test
  include ExamplesHelper

  def test_prints_version_models_and_the_streamed_answer
    out, err, status, requests = run_example(
      'hello.rb', 'Oi?',
      responses: {
        '/api/version' => [200, { version: '0.40.25' }.to_json],
        '/api/tags' => [200, { models: [{ name: 'qwen3:8b' }] }.to_json],
        '/api/generate' => [200, generate_stream('Olá', '!'), 3]
      }
    )

    assert status.success?, err
    assert_includes out, 'Ollama 0.40.25'
    assert_includes out, 'Models: qwen3:8b'
    assert_includes out, 'Olá!'
    assert_equal 'Oi?', requests.last.body['prompt']
  end
end
