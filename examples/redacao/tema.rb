# Cria uma proposta de redação no estilo do ENEM: tema, textos motivadores e a
# frase-comando. Salva em proposta.md.   bin/example redacao/tema.rb ["área"]
require "json"
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/modelfile"

area = ARGV.first || "um problema social brasileiro atual"
SCHEMA = {
  type: "object",
  properties: {
    tema: { type: "string" },
    textos_motivadores: { type: "array", items: { type: "string" }, minItems: 3, maxItems: 4 }
  },
  required: %w[tema textos_motivadores]
}.freeze

# Mesmo modelo do corretor, com temperatura mais alta para variar os temas.
modelo = Modelfile.load("corretor-enem")
pedido = "Crie uma proposta de redação no estilo do ENEM sobre #{area}. Os textos motivadores " \
         "devem ser curtos (até 5 linhas) e sem estatísticas, datas ou nomes de pesquisas: " \
         "use afirmações gerais, para não inventar dados."
resposta = OllamaAPI.new.chat([{ role: "user", content: pedido }], model: modelo.from, format: SCHEMA,
                                                                   options: modelo.options.merge(temperature: 0.9))
abort "Ollama: #{resposta.code} #{resposta.body}" unless resposta.success?

proposta = JSON.parse(resposta["message"]["content"])
markdown = +"# #{proposta['tema']}\n\n"
proposta["textos_motivadores"].each_with_index { |t, i| markdown << "**Texto #{i + 1}**\n\n#{t}\n\n" }
markdown << "A partir da leitura dos textos motivadores e com base nos conhecimentos construídos ao longo " \
            "de sua formação, redija texto dissertativo-argumentativo em modalidade escrita formal da língua " \
            "portuguesa sobre o tema \"#{proposta['tema']}\", apresentando proposta de intervenção que " \
            "respeite os direitos humanos.\n"
File.write("proposta.md", markdown)
puts markdown, "", "Salvo em proposta.md. Depois: bin/example redacao/corrigir.rb minha-redacao.txt \"#{proposta['tema']}\""
