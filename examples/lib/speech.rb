# Long text to one WAV file: Ollama speaks up to 4,096 characters per request,
# so the text is split at paragraphs and sentences, each piece comes back as raw
# PCM (16-bit mono 24 kHz) and the pieces are joined under a single WAV header.
module Speech
  LIMIT = 3_500 # below the 4,096 of the API, with room to spare
  RATE = 24_000

  def self.pieces(text)
    sentences = text.split(/(?<=[.!?…])\s+|\n{2,}/).map(&:strip).reject(&:empty?)
    sentences.each_with_object([]) do |sentence, list|
      sentence.scan(/.{1,#{LIMIT}}(?:\s|\z)/m) do |part| # a sentence longer than the limit
        if list.any? && list.last.size + part.size < LIMIT
          list.last << " " << part.strip
        else
          list << part.strip.dup
        end
      end
    end
  end

  def self.to_wav(api, text, path, **speech_options)
    pcm = pieces(text).map.with_index(1) do |piece, i|
      warn "  speaking #{i}..." if $stderr.tty?
      api.speech(piece, format: "pcm", **speech_options)
    end.join
    File.binwrite(path, wav_header(pcm.bytesize) + pcm)
  end

  # 44-byte RIFF header for 16-bit mono PCM.
  def self.wav_header(data_size, rate: RATE)
    ["RIFF", 36 + data_size, "WAVE", "fmt ", 16, 1, 1, rate, rate * 2, 2, 16, "data", data_size]
      .pack("a4Va4a4VvvVVvva4V")
  end
end
