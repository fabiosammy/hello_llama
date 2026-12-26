// Builds each request of tests.yaml the way the examples do: the messages, with
// the system prompt of models/<vars.role>.Modelfile, and its parameters as the
// config ollama.js sends. Every model under test gets the same instructions and
// settings as the model of that role.
const fs = require("fs");
const path = require("path");

const ROOT = path.join(__dirname, "..");

// SYSTEM and PARAMETER lines, like examples/lib/modelfile.rb.
function modelfile(role) {
  const text = fs.readFileSync(path.join(ROOT, "models", `${role}.Modelfile`), "utf8");
  const system = (text.match(/^SYSTEM\s+"""([\s\S]*?)"""/m) || [])[1];
  const options = {};
  for (const [, name, value] of text.matchAll(/^PARAMETER\s+(\S+)\s+(.+)$/gm)) {
    options[name] = /^-?\d*\.?\d+$/.test(value.trim()) ? Number(value) : value.trim().replace(/"/g, "");
  }
  return { system: system && system.trim(), options };
}

// Numbered like examples/science/ask.rb: "[1] (kv-cache.md)\n<text>".
function sources(names) {
  return names.split(",").map((name, i) => {
    const file = `${name.trim()}.md`;
    const text = fs.readFileSync(path.join(ROOT, "examples", "science", "sources", file), "utf8");
    return `[${i + 1}] (${file})\n${text.trim()}`;
  }).join("\n\n");
}

module.exports = function ({ vars }) {
  const { system, options } = modelfile(vars.role);
  const task = vars.sources ? `Sources:\n\n${sources(vars.sources)}\n\nQuestion: ${vars.task}` : vars.task;
  const messages = [{ role: "user", content: task }];
  if (system) messages.unshift({ role: "system", content: system });

  // promptfoo merges its own test options into this config: ours go under "ollama"
  return { prompt: JSON.stringify(messages), config: { ollama: { options, think: false, format: vars.format } } };
};
