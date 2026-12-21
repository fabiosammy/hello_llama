require_relative '../examples_helper'
require 'tmpdir'

class VideoExamplesTest < Minitest::Test
  include ExamplesHelper

  WEBM = "\x1aE\xdf\xa3fake".b
  DONE = {
    status: { status_str: 'success', completed: true },
    outputs: { '50' => { images: [{ filename: 'wan_00001_.webm', subfolder: '', type: 'output' }], animated: [true] } }
  }.freeze

  def responses
    { 'POST /prompt' => [200, { prompt_id: 'v1' }.to_json],
      '/history/v1' => [200, { v1: DONE }.to_json],
      '/view' => [200, WEBM, 1, 'video/webm'],
      'POST /free' => [200, ''] }
  end

  def test_generates_with_frames_steps_and_seed
    Dir.mktmpdir do |dir|
      out, err, status, requests = run_example('video/generate_video.rb', '--frames', '17', '--steps', '20', '--seed', '7',
                                               'waves on a beach', chdir: dir, responses: responses)

      assert status.success?, err
      assert_includes out, 'Saved video-7.webm'
      assert_equal WEBM, File.binread(File.join(dir, 'video-7.webm'))
      workflow = requests.first.body['prompt']
      assert_equal 'waves on a beach', workflow['6']['inputs']['text']
      assert_equal 17, workflow['40']['inputs']['length']
      assert_equal [7, 20], workflow['3']['inputs'].values_at('seed', 'steps')
      assert_equal 'SaveWEBM', workflow['50']['class_type']
      assert_equal '/free', requests.last.path
    end
  end

  def test_rejects_frames_that_are_not_4n_plus_1
    _out, err, status, = run_example('video/generate_video.rb', '--frames', '30', 'x', responses: {})

    refute status.success?
    assert_match(/4n\+1/, err)
  end

  def test_workflow_links_point_to_existing_nodes
    workflow = JSON.parse(File.read(File.join(ExamplesHelper::EXAMPLES, 'video/workflows/wan2.1_t2v_1.3B.json')))
    links = workflow.values.flat_map { |node| node['inputs'].values.select { |v| v.is_a?(Array) } }

    assert(links.all? { |id, _| workflow.key?(id) })
  end
end
