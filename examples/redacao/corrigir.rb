# Corrige uma redação nas 5 competências do ENEM, com saída estruturada.
#   bin/example redacao/corrigir.rb examples/redacao/exemplo.txt ["tema"]
require "json"
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/modelfile"

path = ARGV.first or abort 'Uso: bin/example redacao/corrigir.rb <redacao.txt> ["tema"]'
texto = File.read(path).strip
tema = ARGV[1]

NOTAS = [0, 40, 80, 120, 160, 200].freeze
competencia = {
  type: "object",
  properties: {
    nota: { type: "integer", enum: NOTAS },
    justificativa: { type: "string" },
    como_melhorar: { type: "string" }
  },
  required: %w[nota justificativa como_melhorar]
}
SCHEMA = {
  type: "object",
  properties: {
    competencias: { type: "array", items: competencia, minItems: 5, maxItems: 5 },
    pontos_fortes: { type: "string" }
  },
  required: %w[competencias pontos_fortes]
}.freeze

palavras = texto.split.size
warn "Atenção: #{palavras} palavras. Textos muito curtos (menos de 7 linhas) recebem nota zero no ENEM." if palavras < 80

corretor = Modelfile.load("corretor-enem")
pedido = +"Corrija a redação abaixo."
pedido << " Tema proposto: #{tema}." if tema
pedido << "\n\n#{texto}"
resposta = OllamaAPI.new.chat(corretor.messages({ role: "user", content: pedido }),
                              model: corretor.from, format: SCHEMA, options: corretor.options)
abort "Ollama: #{resposta.code} #{resposta.body}" unless resposta.success?

correcao = JSON.parse(resposta["message"]["content"])
notas = correcao["competencias"].map { |c| c["nota"].to_i.clamp(0, 200) }
correcao["competencias"].each_with_index do |c, i|
  puts "Competência #{i + 1}: #{notas[i]}", "  #{c['justificativa']}", "  Para melhorar: #{c['como_melhorar']}", ""
end
puts "Pontos fortes: #{correcao['pontos_fortes']}", ""
puts "NOTA FINAL: #{notas.sum} / 1000"
puts "(nota de um modelo pequeno: use como treino, não como previsão da nota oficial)"
