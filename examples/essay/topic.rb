# Creates an ENEM-style essay prompt: a topic, supporting texts and the
# instructions. Saves it to topic.md.   bin/example essay/topic.rb ["area"]
require "json"
require_relative "../../ruby-ollama/ollama_api"
require_relative "../lib/modelfile"

area = ARGV.first || "a current social problem"
SCHEMA = {
  type: "object",
  properties: {
    topic: { type: "string" },
    supporting_texts: { type: "array", items: { type: "string" }, minItems: 3, maxItems: 4 }
  },
  required: %w[topic supporting_texts]
}.freeze

# The grader's model, with a higher temperature so the topics vary.
model = Modelfile.load("essay-grader")
request = "Create an ENEM-style essay prompt about #{area}. The supporting texts must be short " \
          "(up to 5 lines) and have no statistics, dates or survey names: use general statements, " \
          "so nothing is made up."
response = OllamaAPI.new.chat([{ role: "user", content: request }], model: model.from, format: SCHEMA,
                                                                    options: model.options.merge(temperature: 0.9))
abort "Ollama: #{response.code} #{response.body}" unless response.success?

prompt = JSON.parse(response["message"]["content"])
markdown = +"# #{prompt['topic']}\n\n"
prompt["supporting_texts"].each_with_index { |t, i| markdown << "**Text #{i + 1}**\n\n#{t}\n\n" }
markdown << "Based on the supporting texts and on what you have learned, write an argumentative essay " \
            "in formal written language on the topic \"#{prompt['topic']}\", ending with a proposal " \
            "to address the problem that respects human rights.\n"
File.write("topic.md", markdown)
puts markdown, "", "Saved to topic.md. Then: bin/example essay/grade.rb my-essay.txt \"#{prompt['topic']}\""
