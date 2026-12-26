require 'minitest/autorun'
require 'open3'
require 'tmpdir'
require 'fileutils'

# Runs bin/setup in a copy of the project, with a fake nvidia-smi (or AMD sysfs and
# kfd topology: kfd_nodes is [[gfx_target_version, simd_count], ...], node 0 the CPU).
class SetupTest < Minitest::Test
  ROOT = File.expand_path('../..', __dir__)

  def setup_run(*args, nvidia: nil, amd_vram_bytes: nil, kfd_nodes: nil, env_lines: nil)
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, 'bin'))
      FileUtils.cp(File.join(ROOT, 'bin/setup'), File.join(dir, 'bin/setup'))
      FileUtils.cp(File.join(ROOT, '.env.example'), dir)
      FileUtils.cp_r(File.join(ROOT, 'models'), dir)
      File.write(File.join(dir, '.env'), File.read(File.join(dir, '.env.example')) + env_lines) if env_lines
      fake_bin = File.join(dir, 'fake-bin')
      FileUtils.mkdir_p(fake_bin)
      if nvidia
        File.write(File.join(fake_bin, 'nvidia-smi'), "#!/bin/sh\necho '#{nvidia}'\n")
        File.chmod(0o755, File.join(fake_bin, 'nvidia-smi'))
      end
      sysfs = File.join(dir, 'drm')
      if amd_vram_bytes
        FileUtils.mkdir_p(File.join(sysfs, 'card1/device'))
        File.write(File.join(sysfs, 'card1/device/mem_info_vram_total'), amd_vram_bytes.to_s)
      end
      kfd = File.join(dir, 'kfd')
      [[0, 0], *kfd_nodes].each_with_index do |(version, simds), i|
        FileUtils.mkdir_p(File.join(kfd, i.to_s))
        File.write(File.join(kfd, i.to_s, 'properties'), "cpu_cores_count 0\nsimd_count #{simds}\ngfx_target_version #{version}\n")
      end
      out, err, status = Open3.capture3({ 'PATH' => "#{fake_bin}:#{ENV.fetch('PATH')}", 'SYSFS_DRM' => sysfs, 'KFD_NODES' => kfd },
                                        File.join(dir, 'bin/setup'), *args)
      assert status.success?, err
      env = File.read(File.join(dir, '.env')).lines.grep(/^[A-Z_]+=/).to_h { |l| l.chomp.split('=', 2) }
      return [out, err, env]
    end
  end

  def test_gtx_1060_gets_cuda_12_6_and_lowvram
    out, err, env = setup_run(nvidia: 'NVIDIA GeForce GTX 1060 6GB, 6144, 6.1, 580.95.05')

    assert_includes out, 'Detected: nvidia'
    assert_equal 'yanwk/comfyui-boot:cu126-slim', env['COMFYUI_IMAGE']
    assert_equal '--lowvram', env['COMFYUI_ARGS']
    assert_equal 'docker-compose.yaml:docker-compose-nvidia.yaml', env['COMPOSE_FILE']
    assert_match(/\A[0-9a-f]{64}\z/, env['WEBUI_SECRET_KEY'])
    assert_equal '6gb', env['MODEL_TIER']
    assert_includes out, 'Models for MODEL_TIER=6gb'
    assert_includes out, 'storyteller: gemma4:e2b'
    assert_small_gpu_defaults env
    assert_match(/no fast FP16/, err)
    refute_match(/driver 570/, err)
  end

  def test_gtx_1080_with_old_driver_warns
    out, err, env = setup_run(nvidia: 'NVIDIA GeForce GTX 1080, 8192, 6.1, 550.120')

    assert_equal 'yanwk/comfyui-boot:cu126-slim', env['COMFYUI_IMAGE']
    assert_nil env['COMFYUI_ARGS']
    assert_equal '8gb', env['MODEL_TIER']
    assert_includes out, 'storyteller: gemma4:e4b'
    assert_small_gpu_defaults env
    assert_match(/driver 570 or newer.*580 is the last/, err)
  end

  def test_rtx_4050_gets_cuda_13_2
    _out, err, env = setup_run(nvidia: 'NVIDIA GeForce RTX 4050 Laptop GPU, 6141, 8.9, 595.10')

    assert_equal 'yanwk/comfyui-boot:cu132-slim', env['COMFYUI_IMAGE']
    assert_equal '--lowvram', env['COMFYUI_ARGS']
    assert_equal '6gb', env['MODEL_TIER']
    refute_match(/FP16/, err)
  end

  def test_keeps_values_already_set
    out, _err, env = setup_run(nvidia: 'NVIDIA GeForce GTX 1060 6GB, 6144, 6.1, 580.95.05',
                               env_lines: "COMFYUI_ARGS=--novram\nMODEL_TIER=4gb\nOLLAMA_KV_CACHE_TYPE=q4_0\n")

    assert_equal '--novram', env['COMFYUI_ARGS']
    assert_includes out, 'COMFYUI_ARGS: kept (--novram)'
    assert_equal '4gb', env['MODEL_TIER']
    assert_includes out, 'storyteller: gemma4:e2b'
    assert_includes out, 'science-writer: qwen3:4b'
    assert_equal 'q4_0', env['OLLAMA_KV_CACHE_TYPE']
    assert_equal '1', env['OLLAMA_NUM_PARALLEL']
  end

  def test_big_gpu_keeps_ollama_defaults
    out, _err, env = setup_run(nvidia: 'NVIDIA GeForce RTX 4090, 24564, 8.9, 595.10')

    assert_equal '8gb', env['MODEL_TIER']
    assert_equal '', env['OLLAMA_NUM_PARALLEL']
    assert_equal '', env['OLLAMA_KV_CACHE_TYPE']
    refute_includes out, 'OLLAMA_NUM_PARALLEL='
  end

  def test_amd_reads_vram_from_sysfs
    out, err, env = setup_run('amd', amd_vram_bytes: 8_573_157_376)

    assert_includes out, 'GPU: AMD, 8176 MiB'
    assert_equal 'docker-compose.yaml:docker-compose-amd.yaml', env['COMPOSE_FILE']
    assert_nil env['COMFYUI_ARGS']
    assert_equal '8gb', env['MODEL_TIER']
    # no kfd topology: the compose default (10.3.0) stays
    assert_nil env['HSA_OVERRIDE_GFX_VERSION']
    assert_match(/Could not read the GFX version/, err)
  end

  def test_rx_6600m_laptop_runs_as_gfx1030_and_ignores_the_igpu
    out, err, env = setup_run('amd', amd_vram_bytes: 8_573_157_376, kfd_nodes: [[90_012, 8], [100_302, 56]])

    assert_includes out, 'GPU: AMD gfx1032, 8176 MiB (also gfx90c, left out)'
    assert_equal '10.3.0', env['HSA_OVERRIDE_GFX_VERSION']
    assert_includes out, 'HSA_OVERRIDE_GFX_VERSION=10.3.0 (gfx1032 runs as gfx1030 (RDNA2))'
    refute_match(/GFX/, err)
  end

  def test_amd_card_rocm_lists_gets_no_override
    out, _err, env = setup_run('amd', amd_vram_bytes: 17_163_091_968, kfd_nodes: [[110_000, 192]])

    assert_includes out, 'GPU: AMD gfx1100, 16368 MiB'
    assert_equal '', env['HSA_OVERRIDE_GFX_VERSION']
    assert_includes out, "gfx1100 is in ROCm's list: no override"
  end

  def test_amd_rdna3_igpu_and_vega_apu
    _out, _err, env = setup_run('amd', amd_vram_bytes: 4_294_967_296, kfd_nodes: [[110_003, 24]])
    assert_equal '11.0.0', env['HSA_OVERRIDE_GFX_VERSION']

    _out, _err, env = setup_run('amd', amd_vram_bytes: 2_147_483_648, kfd_nodes: [[90_012, 14]])
    assert_equal '9.0.0', env['HSA_OVERRIDE_GFX_VERSION']
  end

  def test_amd_unknown_gfx_warns_and_keeps_a_value_set_by_hand
    _out, err, env = setup_run('amd', amd_vram_bytes: 8_573_157_376, kfd_nodes: [[80_003, 64]])
    assert_nil env['HSA_OVERRIDE_GFX_VERSION']
    assert_match(/ROCm does not know gfx803/, err)

    out, _err, env = setup_run('amd', amd_vram_bytes: 8_573_157_376, kfd_nodes: [[100_302, 56]],
                                      env_lines: "HSA_OVERRIDE_GFX_VERSION=10.3.1\n")
    assert_equal '10.3.1', env['HSA_OVERRIDE_GFX_VERSION']
    assert_includes out, 'HSA_OVERRIDE_GFX_VERSION: kept (10.3.1)'
  end

  def test_cpu
    out, _err, env = setup_run('cpu')

    assert_equal 'docker-compose.yaml', env['COMPOSE_FILE']
    assert_nil env['COMFYUI_IMAGE']
    assert_equal '4gb', env['MODEL_TIER']
    assert_includes out, 'code-reviewer: qwen2.5-coder:3b'
    assert_includes out, 'assistant: qwen3:4b'
    refute_includes out, 'muse-glimmer-lite'
    assert_small_gpu_defaults env
  end

  private

  def assert_small_gpu_defaults(env)
    assert_equal({ 'OLLAMA_NUM_PARALLEL' => '1', 'OLLAMA_FLASH_ATTENTION' => '1', 'OLLAMA_KV_CACHE_TYPE' => 'q8_0' },
                 env.slice('OLLAMA_NUM_PARALLEL', 'OLLAMA_FLASH_ATTENTION', 'OLLAMA_KV_CACHE_TYPE'))
  end
end
