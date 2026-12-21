require_relative '../examples_helper'
require 'tmpdir'

class ScienceExamplesTest < Minitest::Test
  include ExamplesHelper

  # One vector per input: [1, 0] for texts about MoE, [0, 1] for the rest.
  EMBED = lambda do |request|
    inputs = Array(request.body['input'])
    vectors = inputs.map { |text| text.include?('MoE') || text.include?('especialistas') ? [1.0, 0.0] : [0.0, 1.0] }
    [200, { embeddings: vectors }.to_json]
  end

  def test_index_embeds_the_sample_sources_as_documents
    Dir.mktmpdir do |dir|
      out, err, status, requests = run_example('science/index.rb', chdir: dir, responses: { '/api/embed' => EMBED })

      assert status.success?, err
      assert_match(/\d+ passages from 3 files/, out)
      index = JSON.parse(File.read(File.join(dir, 'science-index.json')))
      assert_equal %w[cache-kv.md moe.md quantizacao.md], index['chunks'].map { |c| c['source'] }.uniq.sort
      assert(requests.flat_map { |r| r.body['input'] }.all? { |t| t.start_with?('search_document: ') })
    end
  end

  def test_ask_cites_the_closest_passages_first
    Dir.mktmpdir do |dir|
      index = { model: 'nomic-embed-text:v1.5', chunks: [
        { source: 'a.md', text: 'Sobre quantização.', vector: [0.0, 1.0] },
        { source: 'moe.md', text: 'Sobre MoE.', vector: [1.0, 0.0] }
      ] }
      File.write(File.join(dir, 'science-index.json'), index.to_json)

      out, err, status, requests = run_example(
        'science/ask.rb', 'O que é MoE?', chdir: dir,
        responses: { '/api/embed' => EMBED, '/api/chat' => [200, chat_stream('MoE usa especialistas [1].'), 2] }
      )

      assert status.success?, err
      assert_includes out, 'MoE usa especialistas [1].'
      assert_includes out, "Fontes:\n[1] moe.md\n[2] a.md"
      embed, chat = requests.map(&:body)
      assert_equal 'search_query: O que é MoE?', embed['input']
      assert_equal 'qwen3:8b', chat['model']
      assert_match(/\[1\] \(moe\.md\)\nSobre MoE\./, chat['messages'][1]['content'])
    end
  end

  def test_ask_without_index_explains
    Dir.mktmpdir do |dir|
      _out, err, status, = run_example('science/ask.rb', 'x', chdir: dir, responses: {})
      refute status.success?
      assert_match(/index\.rb first/, err)
    end
  end
end
