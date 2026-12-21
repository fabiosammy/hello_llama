require_relative '../examples_helper'
require 'tmpdir'

class ImageExamplesTest < Minitest::Test
  include ExamplesHelper

  PNG = "\x89PNG\r\n\x1a\nfake".b

  # /history answers "not yet" once, then the finished entry.
  def comfy(history_entry)
    polls = 0
    {
      'POST /prompt' => [200, { prompt_id: 'p1', number: 1 }.to_json],
      '/history/p1' => lambda do |_request|
        polls += 1
        [200, (polls == 1 ? {} : { p1: history_entry }).to_json]
      end,
      '/view' => [200, PNG, 1, 'image/png'],
      'POST /free' => [200, '']
    }
  end

  DONE = {
    status: { status_str: 'success', completed: true, messages: [] },
    outputs: { '9' => { images: [{ filename: 'z-image-turbo_00001_.png', subfolder: '', type: 'output' }] } }
  }.freeze

  def test_generates_with_prompt_size_and_seed
    Dir.mktmpdir do |dir|
      out, err, status, requests = run_example('image/gerar_imagem.rb', '--tamanho', '768', '--seed', '42',
                                               'a red bicycle', chdir: dir, responses: comfy(DONE))

      assert status.success?, err
      assert_includes out, 'Saved imagem-42.png'
      assert_equal PNG, File.binread(File.join(dir, 'imagem-42.png'))
      workflow = requests.first.body['prompt']
      assert_equal 'a red bicycle', workflow['27']['inputs']['text']
      assert_equal [768, 768], workflow['13']['inputs'].values_at('width', 'height')
      assert_equal 42, workflow['3']['inputs']['seed']
      assert_equal 'z_image_turbo_int8_convrot.safetensors', workflow['28']['inputs']['unet_name']
      view = requests.find { |r| r.path.start_with?('/view') }
      assert_equal 'filename=z-image-turbo_00001_.png&subfolder=&type=output', view.path.split('?').last
      assert_equal({ 'unload_models' => true, 'free_memory' => true }, requests.last.body)
    end
  end

  def test_expand_asks_ollama_for_the_prompt_first
    Dir.mktmpdir do |dir|
      responses = comfy(DONE).merge('/api/generate' => [200, { response: ' An orange cat in a spacesuit. ', done: true }.to_json])
      out, err, status, requests = run_example('image/gerar_imagem.rb', '--expandir', '--seed', '1', 'um gato astronauta',
                                               chdir: dir, responses: responses)

      assert status.success?, err
      assert_includes out, 'Prompt: An orange cat in a spacesuit.'
      assert_equal 'um gato astronauta', requests.first.body['prompt']
      assert_equal 0, requests.first.body['keep_alive']
      assert_equal 'An orange cat in a spacesuit.', requests[1].body['prompt']['27']['inputs']['text']
    end
  end

  def test_manter_keeps_the_models_loaded
    Dir.mktmpdir do |dir|
      _out, err, status, requests = run_example('image/gerar_imagem.rb', '--manter', 'x', chdir: dir, responses: comfy(DONE))

      assert status.success?, err
      refute(requests.any? { |r| r.path == '/free' })
    end
  end

  def test_a_failed_free_does_not_lose_the_image
    responses = comfy(DONE).merge('POST /free' => [500, 'oops'])
    Dir.mktmpdir do |dir|
      out, err, status, = run_example('image/gerar_imagem.rb', '--seed', '3', 'x', chdir: dir, responses: responses)

      assert status.success?, err
      assert_includes out, 'Saved imagem-3.png'
    end
  end

  def test_reports_a_comfyui_error_and_still_frees
    failed = { status: { status_str: 'error', completed: false,
                         messages: [['execution_error', { node_type: 'UNETLoader', exception_message: 'file not found' }]] },
               outputs: {} }
    Dir.mktmpdir do |dir|
      _out, err, status, requests = run_example('image/gerar_imagem.rb', 'x', chdir: dir, responses: comfy(failed))

      refute status.success?
      assert_match(/ComfyUI failed: UNETLoader: file not found/, err)
      assert_equal '/free', requests.last.path
    end
  end

  def test_workflow_links_point_to_existing_nodes
    workflow = JSON.parse(File.read(File.join(ExamplesHelper::EXAMPLES, 'image/workflows/z_image_turbo_int8.json')))
    links = workflow.values.flat_map { |node| node['inputs'].values.select { |v| v.is_a?(Array) } }

    assert(links.all? { |id, _| workflow.key?(id) })
  end
end
