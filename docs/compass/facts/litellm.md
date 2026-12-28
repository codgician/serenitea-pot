# LiteLLM

## litellm-hosted-vllm-window

For a `hosted_vllm` model without `max_input_tokens`, LiteLLM asks the server for its context length and advertises that. It reports images, tools and reasoning as unsupported unless the model's configuration declares them. Clients that discover models through LiteLLM, such as omp, take both from there.

- Context: 2026-12-26; LiteLLM container on lumine, Seppia 0.8.5 as the server
- Evidence: `/v1/model/info` showed 1048576 tokens and omp listed the model without images; after declaring the limits and capabilities it showed 524288 tokens with images
- Probe: `omp models` lists the window and capabilities of every model
