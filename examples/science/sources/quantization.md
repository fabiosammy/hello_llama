# Quantization of language models

Quantizing a model means storing its weights with fewer bits. A weight in bf16
takes 16 bits; in Q4 it takes about 4.5 bits, counting the scales of each block.
That is why an 8 billion parameter model drops from about 16 GB in bf16 to about
5 GB in Q4.

The loss of quality grows as the bits go down. Down to 4 bits it is usually
small; below 3 bits it starts to show in demanding tasks such as code and math.
"Dynamic" quantizations keep the most sensitive layers with more bits and shrink
the others, which reduces that loss for the same size.

When generating text, each token reads all the weights from memory. Smaller
weights mean fewer bytes read per token and so faster generation when memory is
the bottleneck.
