require_relative '../examples_helper'
require 'tmpdir'

class EssayExamplesTest < Minitest::Test
  include ExamplesHelper

  def grading(scores)
    { competencies: scores.map { |n| { score: n, reason: "R#{n}", how_to_improve: "I#{n}" } },
      strengths: 'Good proposal.' }
  end

  def test_grade_adds_up_the_scores_in_the_script
    sample = File.expand_path('../../../examples/essay/sample.txt', __dir__)
    out, err, status, requests = run_example(
      'essay/grade.rb', sample, 'Digital inclusion',
      responses: { '/api/chat' => [200, { message: { content: grading([160, 120, 120, 160, 200]).to_json } }.to_json] }
    )

    assert status.success?, err
    assert_includes out, "Competency 5: 200\n  R200\n  To improve: I200"
    assert_includes out, 'TOTAL: 760 / 1000'
    body = requests.last.body
    assert_equal 'gemma4:e4b', body['model']
    assert_equal [0, 40, 80, 120, 160, 200], body['format']['properties']['competencies']['items']['properties']['score']['enum']
    assert_includes body['messages'][1]['content'], 'Assigned topic: Digital inclusion.'
    assert_includes body['messages'][1]['content'], 'Barren Lives'
  end

  def test_grade_warns_about_a_short_text
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, 'short.txt'), 'Far too short.')
      _out, err, status, = run_example('essay/grade.rb', File.join(dir, 'short.txt'),
                                       responses: { '/api/chat' => [200, { message: { content: grading([0] * 5).to_json } }.to_json] })
      assert status.success?, err
      assert_match(/3 words/, err)
    end
  end

  def test_topic_saves_the_prompt
    Dir.mktmpdir do |dir|
      prompt = { topic: 'Food waste', supporting_texts: %w[A B C] }
      out, err, status, requests = run_example(
        'essay/topic.rb', 'food', chdir: dir,
        responses: { '/api/chat' => [200, { message: { content: prompt.to_json } }.to_json] }
      )

      assert status.success?, err
      assert_includes out, '# Food waste'
      assert_includes File.read(File.join(dir, 'topic.md')), "**Text 3**\n\nC"
      assert_equal 0.9, requests.last.body['options']['temperature']
    end
  end
end
