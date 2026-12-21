# Splits the .md/.txt files of a folder into passages, turns each one into a
# vector (embedding) and saves science-index.json for ask.rb.
#   bin/example science/index.rb [folder]     (default: examples/science/sources)
require "json"
require_relative "../../ruby-ollama/ollama_api"

folder = ARGV.first || File.join(__dir__, "sources")
files = Dir[File.join(folder, "**", "*.{md,txt}")].sort
abort "No .md or .txt files in #{folder}" if files.empty?

MAX_CHARS = 1200 # passages small enough to quote, big enough to make sense alone

# Paragraphs joined up to MAX_CHARS.
def passages(text)
  text.split(/\n{2,}/).map(&:strip).reject(&:empty?).each_with_object([]) do |paragraph, list|
    if list.any? && list.last.size + paragraph.size < MAX_CHARS
      list.last << "\n\n" << paragraph
    else
      list << paragraph.dup
    end
  end
end

chunks = files.flat_map do |file|
  passages(File.read(file)).map { |text| { source: File.basename(file), text: text } }
end

# nomic-embed-text was trained with these prefixes: documents and queries differ.
api = OllamaAPI.new
vectors = chunks.each_slice(32).flat_map do |batch|
  api.embed(batch.map { |c| "search_document: #{c[:text]}" })
end
chunks.zip(vectors) { |chunk, vector| chunk[:vector] = vector }

File.write("science-index.json", JSON.generate(model: OllamaAPI::EMBED_MODEL, chunks: chunks))
puts "#{chunks.size} passages from #{files.size} files saved to science-index.json"
