# Reads FROM, SYSTEM and PARAMETER from a Modelfile in models/, so a script uses
# the same settings as the model `ollama create` makes from that file:
#
#   mf = Modelfile.load("code-reviewer")
#   api.chat(messages, model: mf.from, options: mf.options) # with mf.system as the system message
class Modelfile
  DIR = File.expand_path("../../models", __dir__)

  attr_reader :name, :from, :system, :options

  def self.load(name)
    new(name, File.read(File.join(DIR, "#{name}.Modelfile")))
  end

  def initialize(name, text)
    @name = name
    @options = {}
    @system = text[/^SYSTEM\s+"""(.*?)"""/m, 1]&.strip
    text.each_line do |line|
      case line
      when /^FROM\s+(\S+)/ then @from = Regexp.last_match(1)
      when /^PARAMETER\s+(\S+)\s+(.+)$/ then @options[Regexp.last_match(1).to_sym] = cast(Regexp.last_match(2).strip)
      end
    end
  end

  # The system prompt as the first chat message.
  def messages(*rest)
    [{ role: "system", content: system }, *rest]
  end

  # How to create the named model, for Open WebUI, Continue or `ollama run`.
  def create_command
    "docker compose exec ollama ollama create #{name} -f /models/#{name}.Modelfile"
  end

  private

  def cast(value)
    return value.to_i if value.match?(/\A-?\d+\z/)
    return value.to_f if value.match?(/\A-?\d*\.\d+\z/)

    value.delete('"')
  end
end
