require 'minitest/autorun'
require 'open3'
require 'tmpdir'
require_relative 'support/fake_server'

# bin/compare (promptfoo, compare/) against a FakeServer standing in for Ollama.
# It downloads promptfoo with npx, so it runs only with COMPARE_TEST=1 (CI sets it).
class CompareTest < Minitest::Test
  BIN = File.expand_path('../../bin/compare', __dir__)
  SCORES = [0, 40, 80, 120, 160, 200].freeze

  # A good answer for each task, so every check passes.
  def answer(body)
    text = body['messages'].map { |m| m['content'] }.join("\n")
    return { pass: true, score: 1, reason: 'fine' }.to_json if body['format'] == 'json' # the llm-rubric judge
    return { competencies: [{ score: 120, reason: 'r', how_to_improve: 'h' }] * 5, strengths: 's' }.to_json if body['format']

    case text
    when /train leaves/ then '17:25'
    when /stats\.rb/ then 'Integer division, and ZeroDivisionError on an empty array.'
    when /users_controller/ then 'SQL injection: use `User.where(name: params[:name])`.'
    when /Sources:/ then 'q8_0 halves the cache [1].'
    else "A scene.\n\n1. Go\n2. Stay\n3. Run"
    end
  end

  def run_compare(*args, reply: method(:answer))
    fake = FakeServer.new('/api/chat' => lambda { |r|
      [200, { model: r.body['model'], message: { role: 'assistant', content: reply.call(r.body) }, done: true,
              prompt_eval_count: 5, eval_count: 10, eval_duration: 500_000_000 }.to_json]
    })
    Dir.mktmpdir do |dir|
      out, status = Open3.capture2e({ 'OLLAMA_HOST' => fake.url, 'PROMPTFOO_CONFIG_DIR' => dir },
                                    BIN, *args, '--no-cache', '-o', "#{dir}/results.json")
      results = File.exist?("#{dir}/results.json") ? JSON.parse(File.read("#{dir}/results.json")) : {}
      [out, status, results, fake.requests]
    end
  ensure
    fake&.stop
  end

  def setup
    skip 'set COMPARE_TEST=1 (downloads promptfoo with npx)' unless ENV['COMPARE_TEST']
  end

  def test_runs_every_task_with_the_modelfile_settings
    out, status, results, requests = run_compare('qwen3:4b', 'gemma4:e2b')

    assert status.success?, out
    rows = results.dig('results', 'results')
    assert_equal [], rows.reject { |r| r['success'] }.map { |r| [r.dig('provider', 'label'), r.dig('testCase', 'description'), r['error']] }
    tasks = requests.reject { |r| r.body['format'] == 'json' }.map(&:body)
    assert_equal %w[qwen3:4b gemma4:e2b], tasks.map { |b| b['model'] }.uniq
    assert tasks.all? { |b| b['think'] == false && b['stream'] == false }

    review = tasks.find { |b| b['messages'].last['content'].include?('stats.rb') }
    assert_match(/senior, straightforward code reviewer/, review['messages'].first['content'])
    assert_equal({ 'temperature' => 0.2, 'num_ctx' => 16_384 }, review['options'])
    essay = tasks.find { |b| b['format'].is_a?(Hash) }
    assert_equal SCORES, essay.dig('format', 'properties', 'competencies', 'items', 'properties', 'score', 'enum')
    assert_equal 8192, essay.dig('options', 'num_ctx')
    science = tasks.find { |b| b['messages'].last['content'].start_with?('Sources:') }
    assert_match(/\A\[1\] \(kv-cache\.md\)/, science['messages'].last['content'].sub("Sources:\n\n", ''))
    story = tasks.find { |b| b['messages'].first['content'].include?('fantasy narrator') }
    assert_equal({ 'temperature' => 1, 'top_k' => 64, 'top_p' => 0.95, 'num_ctx' => 16_384 }, story['options'])

    judge = requests.map(&:body).select { |b| b['format'] == 'json' }
    refute_empty judge
    assert_equal ['qwen3:4b'], judge.map { |b| b['model'] }.uniq
  end

  def test_a_wrong_answer_fails_its_check
    out, status, results, = run_compare('qwen3:4b', '--filter-pattern', 'arithmetic', reply: ->(_) { '17:52' })

    refute status.success?
    rows = results.dig('results', 'results')
    assert_equal 1, rows.size, out
    refute rows.first['success']
  end
end
