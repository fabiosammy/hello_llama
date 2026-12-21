# The K/V cache

While generating text, the model keeps, for every token already read, the key (K)
and value (V) vectors of each attention layer, so it does not compute them again.
That is the K/V cache, and it grows linearly with the context length.

The cost per token is 2 (K and V) × full attention layers × K/V heads × head
dimension × bytes per number. Sliding window attention layers only keep the last
tokens of the window, so their cost is fixed.

Storing the cache in 8 bits (q8_0) instead of 16 bits halves the cost, with a
small loss of quality. In Ollama this needs flash attention turned on.
