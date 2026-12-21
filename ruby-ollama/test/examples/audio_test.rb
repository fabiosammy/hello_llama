require_relative '../examples_helper'
require_relative '../../../examples/lib/speech'
require 'tmpdir'

class AudioExamplesTest < Minitest::Test
  include ExamplesHelper

  PCM = ("\x01\x00" * 2400).b # 0.1 s of 16-bit mono 24 kHz

  def test_pieces_stay_under_the_limit_and_keep_the_text
    text = Array.new(400) { |i| "Sentence number #{i}." }.join(' ')
    pieces = Speech.pieces(text)

    assert_operator pieces.size, :>, 1
    assert(pieces.all? { |p| p.size <= Speech::LIMIT })
    assert_equal text.split, pieces.join(' ').split
  end

  def test_wav_header
    header = Speech.wav_header(4800)
    riff, size, wave, _fmt, _len, pcm, channels, rate, _byte_rate, _align, bits, data, data_size =
      header.unpack('a4Va4a4VvvVVvva4V')

    assert_equal 44, header.bytesize
    assert_equal ['RIFF', 4836, 'WAVE', 1, 1, 24_000, 16, 'data', 4800],
                 [riff, size, wave, pcm, channels, rate, bits, data, data_size]
  end

  def test_speak_joins_the_pieces_in_one_wav
    Dir.mktmpdir do |dir|
      text = Array.new(300) { 'A test sentence to turn into audio.' }.join(' ')
      out, err, status, requests = run_example('audio/speak.rb', '-', 'out.wav', chdir: dir, stdin: text,
                                               responses: { '/v1/audio/speech' => [200, PCM, 2, 'audio/pcm'] })

      assert status.success?, err
      assert_operator requests.size, :>, 1
      assert(requests.all? { |r| r.body['model'] == 'lfm3-audio' && r.body['response_format'] == 'pcm' })
      wav = File.binread(File.join(dir, 'out.wav'))
      assert_equal 44 + PCM.bytesize * requests.size, wav.bytesize
      assert_equal PCM.bytesize * requests.size, wav[40, 4].unpack1('V')
      assert_includes out, 'Saved out.wav'
    end
  end

  def test_transcribe_uploads_the_wav
    Dir.mktmpdir do |dir|
      File.binwrite(File.join(dir, 'a.wav'), Speech.wav_header(PCM.bytesize) + PCM)
      out, err, status, requests = run_example('audio/transcribe.rb', 'a.wav', 'en', chdir: dir,
                                               responses: { '/v1/audio/transcriptions' => [200, { text: 'Hi, how are you?' }.to_json] })

      assert status.success?, err
      assert_equal "Hi, how are you?\n", out
      raw = requests.last.raw_body
      assert_includes requests.last.headers['content-type'], 'multipart/form-data'
      assert_match(/name="model"\r\n\r\nlfm3-audio/, raw)
      assert_match(/name="language"\r\n\r\nen/, raw)
      assert_match(/filename="a\.wav"/, raw)
    end
  end

  def test_transcribe_translates
    Dir.mktmpdir do |dir|
      File.binwrite(File.join(dir, 'a.wav'), PCM)
      out, err, status, requests = run_example('audio/transcribe.rb', 'a.wav', '--to=en', chdir: dir,
                                               responses: { '/v1/audio/translations' => [200, { text: 'Hi!' }.to_json] })

      assert status.success?, err
      assert_equal "Hi!\n", out
      assert_match(/name="to_language"\r\n\r\nen/, requests.last.raw_body)
    end
  end

  def test_podcast_writes_then_speaks
    Dir.mktmpdir do |dir|
      out, err, status, requests = run_example(
        'audio/podcast.rb', 'coffee', chdir: dir,
        responses: { '/api/generate' => [200, { response: 'Coffee came from Ethiopia.', done: true }.to_json],
                     '/v1/audio/speech' => [200, PCM, 1, 'audio/pcm'] }
      )

      assert status.success?, err
      assert_equal ['/api/generate', '/v1/audio/speech'], requests.map(&:path)
      assert_match(/no titles/, requests.first.body['system'])
      assert_equal 0, requests.first.body['keep_alive']
      assert_equal 'Coffee came from Ethiopia.', requests.last.body['input']
      assert File.exist?(File.join(dir, 'podcast.wav'))
      assert_includes out, 'Saved podcast.wav'
    end
  end
end
