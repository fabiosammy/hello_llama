require_relative '../examples_helper'
require 'tmpdir'

class FantasyExamplesTest < Minitest::Test
  include ExamplesHelper

  WORLD = {
    name: 'Maréaria', magic: 'Vem das marés.', conflict: 'A maré parou.',
    regions: [{ name: 'Ilha Alta', description: 'Fria.' }],
    factions: [{ name: 'Guilda das Ondas', description: 'Mercadores.' }],
    protagonist: { name: 'Iara', description: 'Cartógrafa.' }
  }.freeze

  def test_world_saves_the_structured_world
    Dir.mktmpdir do |dir|
      out, err, status, requests = run_example(
        'fantasy/world.rb', 'tema', chdir: dir,
        responses: { '/api/chat' => [200, { message: { content: WORLD.to_json }, done: true }.to_json] }
      )

      assert status.success?, err
      assert_includes out, '# Maréaria'
      assert_includes out, '- Ilha Alta: Fria.'
      assert_equal 'Maréaria', JSON.parse(File.read(File.join(dir, 'world.json')))['name']
      body = requests.last.body
      assert_equal 'gemma4:e4b', body['model']
      assert_includes body['format']['required'], 'protagonist'
    end
  end

  def test_adventure_uses_the_world_and_keeps_the_choices
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, 'world.json'), WORLD.to_json)
      out, err, status, requests = run_example(
        'fantasy/adventure.rb', chdir: dir, stdin: "2\nsair\n",
        responses: { '/api/chat' => [200, chat_stream('A maré ', 'parou. 1. 2. 3.'), 3] }
      )

      assert status.success?, err
      assert_equal 2, out.scan('A maré parou.').size
      assert_includes out, 'Fim da aventura.'
      first, second = requests.map(&:body)
      assert_includes first['messages'][1]['content'], 'Maréaria'
      assert_equal ['system', 'user', 'assistant', 'user'], second['messages'].map { |m| m['role'] }
      assert_equal 'Escolho a opção 2.', second['messages'].last['content']
    end
  end
end
