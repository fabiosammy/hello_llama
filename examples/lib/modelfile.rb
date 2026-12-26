# Reads FROM, SYSTEM and PARAMETER from a Modelfile in models/, so a script uses
# the same settings as the model `ollama create` makes from that file:
#
#   mf = Modelfile.load("code-reviewer")
#   api.chat(messages, model: mf.from, options: mf.options) # with mf.system as the system message
#
# FROM is the model for an 8 GB GPU. A smaller GPU gets the model of its tier,
# from a "# tier 6gb: model" line, when MODEL_TIER is set (bin/setup writes it to
# .env, bin/example passes it on).
class Modelfile
  DIR = File.expand_path("../../models", __dir__)
  TIERS = %w[8gb 6gb 4gb].freeze

  attr_reader :name, :from, :system, :options

  def self.load(name, tier: ENV.fetch("MODEL_TIER", ""))
    new(name, File.read(File.join(DIR, "#{name}.Modelfile")), tier: tier)
  end

  def initialize(name, text, tier: "")
    unless tier.empty? || TIERS.include?(tier)
      raise ArgumentError, "MODEL_TIER must be one of #{TIERS.join(', ')}, not #{tier.inspect}"
    end

    @name = name
    @options = {}
    @system = text[/^SYSTEM\s+"""(.*?)"""/m, 1]&.strip
    tiers = {}
    text.each_line do |line|
      case line
      when /^#\s*tier\s+(\w+):\s*(\S+)/ then tiers[Regexp.last_match(1)] = Regexp.last_match(2)
      when /^FROM\s+(\S+)/ then @from = Regexp.last_match(1)
      when /^PARAMETER\s+(\S+)\s+(.+)$/ then @options[Regexp.last_match(1).to_sym] = cast(Regexp.last_match(2).strip)
      end
    end
    @from = tiers.fetch(tier, @from)
  end

  # The system prompt as the first chat message (none without a SYSTEM).
  def messages(*rest)
    system ? [{ role: "system", content: system }, *rest] : rest
  end

  # FROM a GGUF file (muse-glimmer-lite) instead of a model of the Ollama library.
  def file?
    from.start_with?("/")
  end

  def self.all(**options)
    Dir[File.join(DIR, "*.Modelfile")].sort.map { |path| load(File.basename(path, ".Modelfile"), **options) }
  end

  private

  def cast(value)
    return value.to_i if value.match?(/\A-?\d+\z/)
    return value.to_f if value.match?(/\A-?\d*\.\d+\z/)

    value.delete('"')
  end
end
