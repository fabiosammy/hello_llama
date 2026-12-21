require 'minitest/autorun'
require 'open3'
require 'tmpdir'
require 'fileutils'

# Runs bin/setup in a copy of the project, with a fake nvidia-smi (or AMD sysfs).
class SetupTest < Minitest::Test
  ROOT = File.expand_path('../..', __dir__)

  def setup_run(*args, nvidia: nil, amd_vram_bytes: nil, env_lines: nil)
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, 'bin'))
      FileUtils.cp(File.join(ROOT, 'bin/setup'), File.join(dir, 'bin/setup'))
      FileUtils.cp(File.join(ROOT, '.env.example'), dir)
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
      out, err, status = Open3.capture3({ 'PATH' => "#{fake_bin}:#{ENV.fetch('PATH')}", 'SYSFS_DRM' => sysfs },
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
    assert_includes out, 'Models for 6 GB'
    assert_match(/no fast FP16/, err)
    refute_match(/driver 570/, err)
  end

  def test_gtx_1080_with_old_driver_warns
    out, err, env = setup_run(nvidia: 'NVIDIA GeForce GTX 1080, 8192, 6.1, 550.120')

    assert_equal 'yanwk/comfyui-boot:cu126-slim', env['COMFYUI_IMAGE']
    assert_nil env['COMFYUI_ARGS']
    assert_includes out, 'Models for 8 GB'
    assert_match(/driver 570 or newer.*580 is the last/, err)
  end

  def test_rtx_4050_gets_cuda_13_2
    _out, err, env = setup_run(nvidia: 'NVIDIA GeForce RTX 4050 Laptop GPU, 6141, 8.9, 595.10')

    assert_equal 'yanwk/comfyui-boot:cu132-slim', env['COMFYUI_IMAGE']
    assert_equal '--lowvram', env['COMFYUI_ARGS']
    refute_match(/FP16/, err)
  end

  def test_keeps_comfyui_args_already_set
    out, _err, env = setup_run(nvidia: 'NVIDIA GeForce GTX 1060 6GB, 6144, 6.1, 580.95.05',
                               env_lines: "COMFYUI_ARGS=--novram\n")

    assert_equal '--novram', env['COMFYUI_ARGS']
    assert_includes out, 'COMFYUI_ARGS: kept (--novram)'
  end

  def test_amd_reads_vram_from_sysfs
    out, _err, env = setup_run('amd', amd_vram_bytes: 8_573_157_376)

    assert_includes out, 'GPU: AMD, 8176 MiB'
    assert_equal 'docker-compose.yaml:docker-compose-amd.yaml', env['COMPOSE_FILE']
    assert_nil env['COMFYUI_ARGS']
    assert_includes out, 'Models for 8 GB'
  end

  def test_cpu
    out, _err, env = setup_run('cpu')

    assert_equal 'docker-compose.yaml', env['COMPOSE_FILE']
    assert_nil env['COMFYUI_IMAGE']
    assert_includes out, 'Models for 4 GB or CPU'
  end
end
