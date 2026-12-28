# vLLM

## vllm-muse-no-constraints

vLLM does not constrain the output of Muse models. It treats a `tool_choice` of `required` or of a named tool like `auto`, and ignores a JSON schema in `response_format`, without an error in either case. Seppia and QEngine enforce both.

- Context: 2026-12-27; vLLM nightly 20a55dfe with the `muse` parsers, Muse Glimmer 1.5 30B
- Evidence: plain text came back for all three request types; <https://github.com/vllm-project/vllm/issues/75779> and <https://github.com/vllm-project/vllm/pull/77307> are open
