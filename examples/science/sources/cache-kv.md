# O cache K/V

Ao gerar texto, o modelo guarda para cada token já lido os vetores de chave (K) e
valor (V) de cada camada de atenção, para não recalculá-los. Esse é o cache K/V, e
ele cresce linearmente com o tamanho do contexto.

O custo por token é 2 (K e V) × camadas de atenção completa × cabeças K/V ×
dimensão da cabeça × bytes por número. Camadas de atenção em janela deslizante só
guardam os últimos tokens da janela, então custam um valor fixo.

Guardar o cache em 8 bits (q8_0) em vez de 16 bits reduz o custo pela metade, com
perda de qualidade pequena. No Ollama isso exige a atenção otimizada (flash
attention) ligada.
