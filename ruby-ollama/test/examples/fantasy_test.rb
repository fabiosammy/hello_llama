require_relative '../examples_helper'
require 'tmpdir'

class FantasyExamplesTest < Minitest::Test
  include ExamplesHelper

  WORLD = {
    name: 'Tidereach', magic: 'It comes from the tides.', conflict: 'The tide stopped.',
    regions: [{ name: 'High Isle', description: 'Cold.' }],
    factions: [{ name: 'Wave Guild', description: 'Merchants.' }],
    protagonist: { name: 'Iara', description: 'A mapmaker.' }
  }.freeze

  def test_world_saves_the_structured_world
    Dir.mktmpdir do |dir|
      out, err, status, requests = run_example(
        'fantasy/world.rb', 'theme', chdir: dir,
        responses: { '/api/chat' => [200, { message: { content: WORLD.to_json }, done: true }.to_json] }
      )

      assert status.success?, err
      assert_includes out, '# Tidereach'
      assert_includes out, '- High Isle: Cold.'
      assert_equal 'Tidereach', JSON.parse(File.read(File.join(dir, 'world.json')))['name']
      body = requests.last.body
      assert_equal 'gemma4:e4b', body['model']
      assert_includes body['format']['required'], 'protagonist'
    end
  end

  def test_adventure_uses_the_world_and_keeps_the_choices
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, 'world.json'), WORLD.to_json)
      out, err, status, requests = run_example(
        'fantasy/adventure.rb', chdir: dir, stdin: "2\nquit\n",
        responses: { '/api/chat' => [200, chat_stream('The tide ', 'stopped. 1. 2. 3.'), 3] }
      )

      assert status.success?, err
      assert_equal 2, out.scan('The tide stopped.').size
      assert_includes out, 'The end.'
      first, second = requests.map(&:body)
      assert_includes first['messages'][1]['content'], 'Tidereach'
      assert_equal ['system', 'user', 'assistant', 'user'], second['messages'].map { |m| m['role'] }
      assert_equal 'I choose option 2.', second['messages'].last['content']
    end
  end
end
