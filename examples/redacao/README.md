# Redação (ENEM)

Treino de redação dissertativo-argumentativa: o modelo cria propostas de tema e
corrige nas cinco competências do ENEM, com nota de 0 a 200 em cada uma.

| GPU | Modelo | Tamanho |
|-----|--------|---------|
| 8 GB | `gemma4:e4b` | 6,6 GB |
| 6 GB | `gemma4:e2b` (troque o `FROM` do Modelfile) | 4,6 GB |

O Gemma 4 é dos modelos pequenos que melhor escrevem e entendem português. As
configurações ficam em [`models/corretor-enem.Modelfile`](../../models/corretor-enem.Modelfile):
temperatura 0,2 (correções parecidas a cada vez) e o prompt de sistema com as
cinco competências.

```bash
docker compose exec ollama ollama pull gemma4:e4b
```

## Scripts

```bash
bin/example redacao/tema.rb "meio ambiente"                 # proposta com textos motivadores -> proposta.md
bin/example redacao/corrigir.rb examples/redacao/exemplo.txt "Os desafios da inclusão digital de idosos no Brasil"
```

- `corrigir.rb` pede **saída estruturada**: um JSON com as cinco competências,
  cada uma com nota (só 0, 40, 80, 120, 160 ou 200), justificativa e o que
  fazer para melhorar. A nota final é somada pelo script, não pelo modelo
  (modelos pequenos erram contas).
- `tema.rb` cria a proposta e pede textos motivadores **sem estatísticas nem
  nomes de pesquisas**: um modelo pequeno inventaria os números.
- `exemplo.txt` é uma redação escrita para este exemplo, para testar a correção.

## Limites

- É treino, não previsão da nota oficial: um modelo de 4B parâmetros é menos
  consistente que a banca. Corrija duas vezes e compare; se as notas variarem
  muito, olhe as justificativas, que são a parte útil.
- Ele não vê a folha: regras de linhas (mínimo de 7, máximo de 30) e de
  identificação não são verificadas. O script só avisa se o texto for muito curto.

## No Open WebUI

```bash
docker compose exec ollama ollama create corretor-enem -f /models/corretor-enem.Modelfile
```

Escolha `corretor-enem` e cole a redação. Lá a resposta vem em texto livre (sem
o JSON do script), mas segue as mesmas competências.
