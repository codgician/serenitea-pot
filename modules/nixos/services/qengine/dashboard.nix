# Which metrics and expressions may be used: @compass inference-dashboard-native-metrics
with import ../grafana/panels.nix;
dashboard {
  description = "What the QEngine inference server on this host measures about itself.";
  panels = [
    (row 1 "Now" 0)
    (now {
      id = 2;
      title = "QEngine";
      description = "Whether the model is loaded and ready for requests.";
      x = 0;
      unit = "none";
      expr = "(max(last_over_time(qengine_kv_pool_tokens[30s])) > bool 0) or vector(0)";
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
      description = "Tokens generated per second by all sessions together, over the last 30 seconds. Zero while requests are running means that QEngine is still processing their prompts.";
      x = 4;
      w = 8;
      unit = "suffix: tok/s";
      decimals = 0;
      expr = "rate(qengine_generated_tokens_total[30s])";
    })
    (now {
      id = 4;
      title = "Running requests";
      description = "Requests whose prompt is being processed or whose answer is being written.";
      x = 12;
      unit = "none";
      expr = "last_over_time(qengine_active_sequences[30s])";
    })
    (now {
      id = 5;
      title = "Waiting requests";
      description = "Requests that have not started.";
      x = 16;
      unit = "none";
      expr = "last_over_time(qengine_queued_requests[30s])";
    })
    (now {
      id = 6;
      title = "Session memory";
      description = "Share of the GPU memory for sessions that holds one, idle sessions included. When it is full, or there are more than 32 sessions, those idle for longest move to RAM.";
      x = 20;
      unit = "percentunit";
      decimals = 0;
      expr = "last_over_time(qengine_kv_used_tokens[30s]) / last_over_time(qengine_kv_pool_tokens[30s])";
    })

    (row 10 "Over time" 5)
    (graph {
      id = 11;
      title = "Output throughput, all sessions";
      description = "Counted as tokens are generated, reasoning and tool calls included.";
      x = 0;
      y = 6;
      unit = "suffix: tok/s";
      decimals = 0;
      queries = [ (query "rate(qengine_generated_tokens_total[$__rate_interval])" "All sessions") ];
    })
    (graph {
      id = 12;
      title = "Requests in progress";
      description = "Highest number seen in each step. Running requests are being computed, waiting ones have not started.";
      x = 12;
      y = 6;
      unit = "none";
      decimals = 0;
      queries = [
        (query (highest "qengine_active_sequences") "Running")
        (query (highest "qengine_queued_requests") "Waiting")
      ];
    })
    (bars {
      id = 13;
      title = "Prompt tokens: computed or from the cache";
      description = "Tokens per bar, not a speed. A prompt is counted when it has been processed, just before its answer starts.";
      x = 0;
      y = 14;
      unit = "short";
      decimals = null;
      queries = [
        (query (gained "qengine_prefill_tokens_total") "Computed")
        (query (gained "qengine_cached_tokens_total") "From the cache")
      ];
    })
    (bars {
      id = 14;
      title = "Requests received";
      description = "Requests per bar, counted when they arrive.";
      x = 12;
      y = 14;
      unit = "none";
      queries = [ (query (gained "qengine_requests_total") "Requests") ];
    })

    (row 20 "Memory and GPU" 22)
    (graph {
      id = 21;
      title = "Sessions kept in GPU memory";
      description = "Tokens of all sessions on the GPU, idle ones included, and how many fit. Sessions moved to RAM are not counted; QEngine does not report them.";
      x = 0;
      y = 23;
      unit = "short";
      queries = [
        (query "qengine_kv_used_tokens" "In use")
        (query "qengine_kv_pool_tokens" "Capacity")
      ];
      overrides = [ (dashed "Capacity") ];
    })
    (graph {
      id = 22;
      title = "GPU load";
      description = "Share of the time in which the GPU was computing anything, by any program.";
      x = 12;
      y = 23;
      unit = "percent";
      max = 100;
      queries = [ (query "qengine_gpu_utilization_percent" "GPU {{gpu}}") ];
    })
    (graph {
      id = 23;
      title = "Power";
      description = "Power drawn by the GPU.";
      x = 0;
      y = 31;
      unit = "watt";
      queries = [ (query "qengine_gpu_power_watts" "GPU {{gpu}}") ];
    })
    (graph {
      id = 24;
      title = "Temperature";
      description = "Highest temperature of the GPU in each step.";
      x = 12;
      y = 31;
      unit = "celsius";
      queries = [ (query (highest "qengine_gpu_temperature_celsius") "GPU {{gpu}}") ];
    })

    (row 30 "Totals and averages since QEngine last started" 39)
    (stat {
      id = 31;
      title = "Requests received";
      description = "Running and waiting ones included.";
      x = 0;
      y = 40;
      w = 6;
      unit = "none";
      expr = "qengine_requests_total";
    })
    (stat {
      id = 32;
      title = "Output tokens";
      description = "Tokens generated, reasoning and tool calls included.";
      x = 6;
      y = 40;
      w = 6;
      unit = "short";
      expr = "qengine_generated_tokens_total";
    })
    (stat {
      id = 33;
      title = "Prompt from cache";
      description = "Share of all prompt tokens that were reused instead of computed.";
      x = 12;
      y = 40;
      w = 6;
      unit = "percentunit";
      decimals = 1;
      expr = "qengine_cached_tokens_total / qengine_prompt_tokens_total";
    })
    (stat {
      id = 34;
      title = "GPU energy";
      description = "Energy the GPU has used, idle time included.";
      x = 18;
      y = 40;
      w = 6;
      unit = "kwatth";
      decimals = 2;
      expr = "qengine_energy_joules_total / 3600000";
    })
  ];
  tags = [ "qengine" ];
  title = "QEngine";
  uid = "qengine";
}
