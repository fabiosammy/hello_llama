# Modelos de mistura de especialistas (MoE)

Um modelo de mistura de especialistas divide parte de suas camadas em vários
"especialistas" e, para cada token, um roteador escolhe só alguns deles. Assim um
modelo com 35 bilhões de parâmetros no total pode usar apenas 3 bilhões por token.

Todos os pesos continuam precisando estar na memória, mas cada token lê só uma
fração deles. Quando o modelo não cabe na GPU e parte roda na CPU, um MoE costuma
gerar texto bem mais rápido que um modelo denso do mesmo tamanho total, porque a
leitura da memória é o gargalo.

Em comparação com um modelo denso que usa o mesmo número de parâmetros por token,
o MoE em geral sabe mais, ao custo de ocupar mais memória.
