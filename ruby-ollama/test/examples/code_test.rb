require_relative '../examples_helper'
require_relative '../../../examples/lib/modelfile'
require 'tmpdir'

class CodeExamplesTest < Minitest::Test
  include ExamplesHelper

  def test_modelfile_reads_from_system_and_parameters
    reviewer = Modelfile.load('code-reviewer')

    assert_equal 'qwen2.5-coder:7b', reviewer.from
    assert_equal({ temperature: 0.2, num_ctx: 16_384 }, reviewer.options)
    assert_match(/senior, straightforward code reviewer/, reviewer.system)
    assert_equal 'system', reviewer.messages.first[:role]
  end

  def test_model_tier_picks_the_smaller_model
    assert_equal 'qwen2.5-coder:7b', Modelfile.load('code-reviewer', tier: '8gb').from
    assert_equal 'qwen2.5-coder:7b', Modelfile.load('code-reviewer', tier: '6gb').from
    assert_equal 'qwen2.5-coder:3b', Modelfile.load('code-reviewer', tier: '4gb').from
    assert_equal 'gemma4:e2b', Modelfile.load('storyteller', tier: '6gb').from
    assert_raises(ArgumentError) { Modelfile.load('storyteller', tier: '12gb') }
  end

  def test_every_library_modelfile_has_a_model_per_tier
    Modelfile.all.reject(&:file?).each do |mf|
      text = File.read(File.join(Modelfile::DIR, "#{mf.name}.Modelfile"))
      %w[6gb 4gb].each { |tier| assert_match(/^# tier #{tier}: \S+:\S+$/, text, "#{mf.name} has no #{tier} line") }
    end
  end

  def test_review_streams_with_the_modelfile_settings
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, 'a.rb'), "puts 1\n")
      out, err, status, requests = run_example('code/review.rb', File.join(dir, 'a.rb'),
                                               responses: { '/api/chat' => [200, chat_stream('All ', 'good.'), 4] })

      assert status.success?, err
      assert_includes out, 'All good.'
      body = requests.last.body
      assert_equal 'qwen2.5-coder:7b', body['model']
      assert_equal 0.2, body['options']['temperature']
      assert_equal 'system', body['messages'][0]['role']
      assert_includes body['messages'][1]['content'], 'puts 1'
    end
  end

  def test_commit_message_formats_the_structured_answer
    answer = { type: 'fix', scope: 'client', subject: 'handle empty host', body: 'Because.' }.to_json
    out, err, status, requests = run_example(
      'code/commit_message.rb', '-',
      stdin: "diff --git a/x b/x\n+fixed\n",
      responses: { '/api/chat' => [200, { message: { content: answer }, done: true }.to_json] }
    )

    assert status.success?, err
    assert_equal "fix(client): handle empty host\n\nBecause.\n", out
    assert_equal 'object', requests.last.body['format']['type']
    assert_equal false, requests.last.body['stream']
  end

  def test_commit_message_without_diff_explains
    _out, err, status, = run_example('code/commit_message.rb', '-', stdin: '', responses: {})

    refute status.success?
    assert_match(/Nothing staged/, err)
  end
end
