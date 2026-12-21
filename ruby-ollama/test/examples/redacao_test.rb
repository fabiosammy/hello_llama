require_relative '../examples_helper'
require 'tmpdir'

class RedacaoExamplesTest < Minitest::Test
  include ExamplesHelper

  def correcao(notas)
    { competencias: notas.map { |n| { nota: n, justificativa: "J#{n}", como_melhorar: "M#{n}" } },
      pontos_fortes: 'Boa proposta.' }
  end

  def test_corrigir_soma_as_notas_no_script
    exemplo = File.expand_path('../../../examples/redacao/exemplo.txt', __dir__)
    out, err, status, requests = run_example(
      'redacao/corrigir.rb', exemplo, 'Inclusão digital',
      responses: { '/api/chat' => [200, { message: { content: correcao([160, 120, 120, 160, 200]).to_json } }.to_json] }
    )

    assert status.success?, err
    assert_includes out, "Competência 5: 200\n  J200\n  Para melhorar: M200"
    assert_includes out, 'NOTA FINAL: 760 / 1000'
    body = requests.last.body
    assert_equal 'gemma4:e4b', body['model']
    assert_equal [0, 40, 80, 120, 160, 200], body['format']['properties']['competencias']['items']['properties']['nota']['enum']
    assert_includes body['messages'][1]['content'], 'Tema proposto: Inclusão digital.'
    assert_includes body['messages'][1]['content'], 'Vidas Secas'
  end

  def test_corrigir_avisa_texto_curto
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, 'curta.txt'), 'Texto curto demais.')
      _out, err, status, = run_example('redacao/corrigir.rb', File.join(dir, 'curta.txt'),
                                       responses: { '/api/chat' => [200, { message: { content: correcao([0] * 5).to_json } }.to_json] })
      assert status.success?, err
      assert_match(/3 palavras/, err)
    end
  end

  def test_tema_salva_a_proposta
    Dir.mktmpdir do |dir|
      proposta = { tema: 'O desperdício de alimentos no Brasil', textos_motivadores: %w[A B C] }
      out, err, status, requests = run_example(
        'redacao/tema.rb', 'alimentação', chdir: dir,
        responses: { '/api/chat' => [200, { message: { content: proposta.to_json } }.to_json] }
      )

      assert status.success?, err
      assert_includes out, '# O desperdício de alimentos no Brasil'
      assert_includes File.read(File.join(dir, 'proposta.md')), "**Texto 3**\n\nC"
      assert_equal 0.9, requests.last.body['options']['temperature']
    end
  end
end
