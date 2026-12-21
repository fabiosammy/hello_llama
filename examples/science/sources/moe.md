# Mixture of experts (MoE) models

A mixture of experts model splits part of its layers into several "experts" and,
for each token, a router picks only a few of them. That way a model with 35
billion parameters in total may use only 3 billion per token.

All the weights still have to be in memory, but each token reads only a fraction
of them. When the model does not fit the GPU and part of it runs on the CPU, a MoE
usually generates text much faster than a dense model of the same total size,
because reading memory is the bottleneck.

Compared with a dense model that uses the same number of parameters per token, a
MoE usually knows more, at the cost of taking more memory.
