# Quantização de modelos de linguagem

Quantizar um modelo é guardar seus pesos com menos bits. Um peso em bf16 ocupa
16 bits; em Q4 ocupa cerca de 4,5 bits, contando as escalas de cada bloco. Por isso
um modelo de 8 bilhões de parâmetros cai de uns 16 GB em bf16 para uns 5 GB em Q4.

A perda de qualidade cresce à medida que os bits diminuem. Até 4 bits ela costuma
ser pequena; abaixo de 3 bits passa a aparecer em tarefas exigentes, como código e
matemática. Quantizações "dinâmicas" mantêm com mais bits as camadas mais
sensíveis e reduzem as demais, o que diminui essa perda para o mesmo tamanho.

Na geração de texto, cada token lê todos os pesos da memória. Pesos menores
significam menos bytes lidos por token e, portanto, geração mais rápida quando a
memória é o gargalo.
