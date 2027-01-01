# Only what the server measures itself, in forms that cannot mislead.
# @compass inference-dashboard-native-metrics
#
# Some metrics do not mean what their names suggest (Seppia 0.8.5):
# - The token counters grow only when a request finishes, by its whole size. The prompt counter
#   includes cached tokens.
# - The counts of ttft and itl grow with every token sent. Tokens accepted in one round arrive
#   together, so percentiles of itl say little.
# - seppia_kv_cache_usage_ratio is the length of one session relative to the limit, and the bytes
#   are the memory set aside. Neither says how full the cache is.
# - seppia_live_prefill_tok_s reads far too high when prompts are short.
with import ../grafana/panels.nix;
let
  # Seppia's own buckets, without estimating a percentile between them
  buckets =
    { histogram, ... }@args:
    panel (
      {
        type = "heatmap";
        queries = [
          (
            query "sum by (le) (${gained "${histogram}_bucket"})" "{{le}}"
            // {
              format = "heatmap";
            }
          )
        ];
        options = {
          calculate = false;
          cellGap = 1;
          color = {
            mode = "scheme";
            scheme = "Blues";
            steps = 64;
          };
          filterValues.le = 0.5;
          rowsFrame.layout = "auto";
          tooltip.mode = "single";
          yAxis.unit = "s";
        };
        defaults.custom = { };
        extra.interval = "1m";
      }
      // removeAttrs args [ "histogram" ]
    );
in
dashboard {
  description = "What the Seppia inference server on this host measures about itself.";
  panels = [
    (row 1 "Now" 0)
    (now {
      id = 2;
      title = "Seppia";
      description = "Whether the model is loaded and ready for requests.";
      x = 0;
      unit = "none";
      expr = "max(last_over_time(seppia_model_loaded{state=\"ready\"}[30s])) or vector(0)";
      defaults = {
        color.mode = "thresholds";
        thresholds = {
          mode = "absolute";
          steps = [
            {
              color = "red";
              value = null;
            }
            {
              color = "green";
              value = 1;
            }
          ];
        };
        mappings = [
          {
            type = "value";
            options = {
              "0".text = "Not ready";
              "1".text = "Ready";
            };
          }
        ];
      };
    })
    (now {
      id = 3;
      title = "Output throughput, all sessions";
      description = "Tokens sent per second by all sessions together, over the last 30 seconds. Zero while requests are running means that Seppia is still processing their prompts.";
      x = 4;
      w = 8;
      unit = "suffix: tok/s";
      decimals = 0;
      expr = "sum(rate(seppia_itl_seconds_count[30s])) + sum(rate(seppia_ttft_seconds_count[30s]))";
    })
    (now {
      id = 4;
      title = "Running requests";
      description = "Requests being computed.";
      x = 12;
      unit = "none";
      expr = "last_over_time(seppia_requests_running[30s])";
    })
    (now {
      id = 5;
      title = "Waiting requests";
      description = "Requests that have not started.";
      x = 16;
      unit = "none";
      expr = "last_over_time(seppia_requests_waiting[30s])";
    })
    (now {
      id = 6;
      title = "GPU memory used";
      description = "By every program on the GPU.";
      x = 20;
      unit = "percentunit";
      decimals = 0;
      expr = "last_over_time(seppia_gpu_vram_used_bytes[30s]) / last_over_time(seppia_gpu_vram_total_bytes[30s])";
    })

    (row 10 "Over time" 5)
    (graph {
      id = 11;
      title = "Output throughput";
      description = "Counted as each token is sent, reasoning and tool calls included. \"Per session\" is the mean over the sessions that were generating and includes pauses while others use the GPU.";
      x = 0;
      y = 6;
      unit = "suffix: tok/s";
      decimals = 0;
      queries = [
        (query "rate(seppia_itl_seconds_count[$__rate_interval]) + rate(seppia_ttft_seconds_count[$__rate_interval])" "All sessions")
        (query "rate(seppia_itl_seconds_count[$__rate_interval]) / rate(seppia_itl_seconds_sum[$__rate_interval])" "Per session")
      ];
    })
    (graph {
      id = 12;
      title = "Requests in progress";
      description = "Highest number seen in each step. Running requests are being computed, waiting ones have not started, and paused ones were moved out of GPU memory for now.";
      x = 12;
      y = 6;
      unit = "none";
      decimals = 0;
      queries = [
        (query (highest "seppia_requests_running") "Running")
        (query (highest "seppia_requests_waiting") "Waiting")
        (query (highest "seppia_requests_parked") "Paused")
      ];
    })
    (buckets {
      id = 13;
      title = "Time to first token";
      description = "Number of requests per time range, counted when their first token is sent. The darker, the more. The top range has no upper limit.";
      x = 0;
      y = 14;
      histogram = "seppia_ttft_seconds";
    })
    (buckets {
      id = 14;
      title = "Total time of a request";
      description = "Number of requests per time range, counted when they finish. The darker, the more. The top range has no upper limit.";
      x = 12;
      y = 14;
      histogram = "seppia_e2e_request_latency_seconds";
    })

    (row 20 "Counted when a request finishes" 22)
    (bars {
      id = 21;
      title = "Prompt tokens: computed or from the cache";
      description = "Tokens per bar, not a speed. The whole prompt is counted at the moment its request finishes, so a request that ran for minutes shows up as one bar at its end.";
      x = 0;
      y = 23;
      unit = "short";
      decimals = null;
      queries = [
        (query "sum(${gained "seppia_tokens_prompt_total"}) - sum(${gained "seppia_prefix_cache_hits_tokens_total"})" "Computed")
        (query (gained "seppia_prefix_cache_hits_tokens_total{tier=\"l1_vram\"}") "From GPU memory")
        (query (gained "seppia_prefix_cache_hits_tokens_total{tier=\"l2_ram\"}") "From RAM")
      ];
    })
    (bars {
      id = 22;
      title = "Requests";
      description = "Requests per bar. Rejected ones never started, for example because of a wrong key or a prompt that is too long.";
      x = 12;
      y = 23;
      unit = "none";
      queries = [
        (query "sum(${gained "seppia_e2e_request_latency_seconds_count"}) - sum(${gained "seppia_requests_cancelled_total"})" "Completed")
        (query "sum(${gained "seppia_requests_cancelled_total"})" "Cancelled")
        (query "sum(${gained "seppia_requests_rejected_total"})" "Rejected")
      ];
    })

    (row 30 "Memory" 31)
    (graph {
      id = 31;
      title = "GPU memory";
      description = "\"Used\" covers every program on the GPU. The KV cache part is what Seppia has set aside for it, not how full it is; Seppia does not report that.";
      x = 0;
      y = 32;
      unit = "bytes";
      queries = [
        (query "seppia_gpu_vram_used_bytes" "Used")
        (query "seppia_kv_cache_bytes{tier=\"l1_vram\"}" "Set aside for the KV cache")
        (query "seppia_gpu_vram_total_bytes" "Total")
      ];
      overrides = [ (dashed "Total") ];
    })
    (graph {
      id = 32;
      title = "Idle sessions kept in RAM";
      description = "KV cache of sessions that are not running, so that they can continue without computing their prompt again. At the limit, the oldest are dropped.";
      x = 12;
      y = 32;
      unit = "bytes";
      queries = [
        (query "seppia_kv_cache_bytes{tier=\"l2_ram\"}" "Used")
        (query "seppia_kv_cache_capacity_bytes{tier=\"l2_ram\"}" "Limit")
      ];
      overrides = [ (dashed "Limit") ];
    })

    (row 40 "GPU and speculative decoding" 40)
    (graph {
      id = 41;
      title = "Power";
      description = "Power drawn by the GPU and the limit it is held to.";
      x = 0;
      y = 41;
      w = 8;
      unit = "watt";
      queries = [
        (query "seppia_gpu_power_watts" "Drawn")
        (query "seppia_gpu_power_limit_watts" "Limit")
      ];
      overrides = [ (dashed "Limit") ];
    })
    (graph {
      id = 42;
      title = "Temperature";
      description = "Highest temperature of the GPU in each step.";
      x = 8;
      y = 41;
      w = 8;
      unit = "celsius";
      queries = [ (query (highest "seppia_gpu_temp_celsius") "GPU") ];
    })
    (graph {
      id = 43;
      title = "Draft tokens accepted per round";
      description = "Mean of the request that finished last. Each round also yields one token of the model itself, so 2 means three tokens per round.";
      x = 16;
      y = 41;
      w = 8;
      unit = "none";
      decimals = 1;
      queries = [ (query "seppia_spec_accept_rate" "Last finished request") ];
      custom.lineInterpolation = "stepAfter";
    })
    (panel {
      id = 44;
      type = "state-timeline";
      title = "What slows the GPU down";
      description = "Whether a limit lowered the GPU's clock at some point in each step. Reaching the power limit is normal under load; heat is not.";
      x = 0;
      y = 49;
      w = 24;
      h = 6;
      queries = [
        (query (highest "seppia_gpu_throttle_active{reason=\"power\"}") "Power limit")
        (query (highest "seppia_gpu_throttle_active{reason=\"sw_thermal\"}") "Heat (driver)")
        (query (highest "seppia_gpu_throttle_active{reason=\"thermal\"}") "Heat (hardware)")
        (query (highest "seppia_gpu_throttle_active{reason=\"hw_slowdown\"}") "Hardware slowdown")
      ];
      defaults = {
        color.mode = "thresholds";
        thresholds = {
          mode = "absolute";
          steps = [
            {
              color = "transparent";
              value = null;
            }
            {
              color = "orange";
              value = 1;
            }
          ];
        };
        mappings = [
          {
            type = "value";
            options = {
              "0".text = "No";
              "1".text = "Yes";
            };
          }
        ];
      };
      options = {
        legend.showLegend = false;
        showValue = "never";
        mergeValues = true;
      };
    })

    (row 50 "Totals and averages since Seppia last started" 55)
    (stat {
      id = 51;
      title = "Finished requests";
      description = "Requests that have ended, cancelled ones included.";
      x = 0;
      y = 56;
      unit = "none";
      expr = "seppia_e2e_request_latency_seconds_count";
    })
    (stat {
      id = 52;
      title = "Output tokens";
      description = "Tokens generated by finished requests, reasoning and tool calls included.";
      x = 4;
      y = 56;
      unit = "short";
      expr = "seppia_tokens_generated_total";
    })
    (stat {
      id = 53;
      title = "Avg session speed";
      description = "Output tokens divided by the time sessions spent between their first and last token. Pauses while other sessions use the GPU count.";
      x = 8;
      y = 56;
      unit = "suffix: tok/s";
      decimals = 1;
      expr = "seppia_itl_seconds_count / seppia_itl_seconds_sum";
    })
    (stat {
      id = 54;
      title = "Avg first token";
      description = "Mean time from receiving a request to its first output token, which may be a reasoning token.";
      x = 12;
      y = 56;
      unit = "s";
      decimals = 1;
      expr = "seppia_ttft_seconds_sum / seppia_ttft_seconds_count";
    })
    (stat {
      id = 55;
      title = "Prompt from cache";
      description = "Share of the prompt tokens of finished requests that were reused instead of computed.";
      x = 16;
      y = 56;
      unit = "percentunit";
      decimals = 1;
      expr = "sum(seppia_prefix_cache_hits_tokens_total) / sum(seppia_tokens_prompt_total)";
    })
    (stat {
      id = 56;
      title = "Preemptions";
      description = "Times a running request was moved out of GPU memory to make room for another.";
      x = 20;
      y = 56;
      unit = "none";
      expr = "seppia_preemptions_total";
    })
  ];
  tags = [ "seppia" ];
  title = "Seppia";
  # Same as the upstream dashboard, which this one replaces
  uid = "seppia-inference-r9";
}
