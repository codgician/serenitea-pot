{
  account = {
    name = "akasha";
    location = "swedencentral";
  };

  deployments = {
    "claude-opus-5-5" = {
      registry.provider = "azure_ai";
      model = {
        format = "Anthropic";
        name = "claude-opus-5-5";
        version = "2";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 40;
      };
    };

    "claude-haiku-5-5" = {
      registry.provider = "azure_ai";
      model = {
        format = "Anthropic";
        name = "claude-haiku-5-5";
        version = "2";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 80;
      };
    };

    "claude-sonnet-5-5" = {
      registry.provider = "azure_ai";
      model = {
        format = "Anthropic";
        name = "claude-sonnet-5-5";
        version = "2";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 80;
      };
    };

    "claude-sonnet-5-6" = {
      model = {
        format = "Anthropic";
        name = "claude-sonnet-5-6";
        version = "2";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 80;
      };
    };

    "gpt-image-2" = {
      registry = {
        mode = "image_generation";
        apiVersion = "2025-04-01-preview";
      };
      model = {
        format = "OpenAI";
        name = "gpt-image-2";
        version = "2026-04-21";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 9;
      };
    };

    "gpt-realtime-2.1" = {
      registry = {
        mode = "realtime";
        realtimeProtocol = "GA";
      };
      model = {
        format = "OpenAI";
        name = "gpt-realtime-2.1";
        version = "2026-07-07";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 10;
      };
    };

    "gpt-realtime-2.1-mini" = {
      registry = {
        mode = "realtime";
        realtimeProtocol = "GA";
      };
      model = {
        format = "OpenAI";
        name = "gpt-realtime-2.1-mini";
        version = "2026-07-07";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 10;
      };
    };

    "gpt-live-1" = {
      model = {
        format = "OpenAI";
        name = "gpt-live-1";
        version = "2026-09-10";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 10;
      };
    };

    "gpt-live-1.2" = {
      model = {
        format = "OpenAI";
        name = "gpt-live-1.2";
        version = "2026-12-18";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 10;
      };
    };

    "gpt-image-2.5-flare" = {
      registry = {
        mode = "image_generation";
        apiVersion = "2025-04-01-preview";
      };
      model = {
        format = "OpenAI";
        name = "gpt-image-2.5-flare";
        version = "2026-09-08";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 2;
      };
    };

    "gpt-image-2.5-sunburst" = {
      registry = {
        mode = "image_generation";
        apiVersion = "2025-04-01-preview";
      };
      model = {
        format = "OpenAI";
        name = "gpt-image-2.5-sunburst";
        version = "2026-09-08";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 2;
      };
    };

    "gpt-image-2.6-flare" = {
      registry = {
        mode = "image_generation";
        apiVersion = "2025-04-01-preview";
      };
      model = {
        format = "OpenAI";
        name = "gpt-image-2.6-flare";
        version = "2026-11-04";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 2;
      };
    };

    "gpt-image-2.6-sunburst" = {
      registry = {
        mode = "image_generation";
        apiVersion = "2025-04-01-preview";
      };
      model = {
        format = "OpenAI";
        name = "gpt-image-2.6-sunburst";
        version = "2026-11-04";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 2;
      };
    };

    "decision-1.1" = {
      model = {
        format = "Microsoft";
        name = "Microsoft-Decision-1.1";
        version = "1";
      };
      sku = {
        name = "DataZoneStandard";
        capacity = 2160;
      };
    };

    "mai-image-2.7" = {
      registry = {
        provider = "azure_ai";
        mode = "image_generation";
        baseModel = "azure_ai/MAI-Image-2.7";
      };
      model = {
        format = "Microsoft";
        name = "MAI-Image-2.7";
        version = "2026-11-02";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 6;
      };
    };

    "mai-image-2.7-flash" = {
      registry = {
        provider = "azure_ai";
        mode = "image_generation";
        baseModel = "azure_ai/MAI-Image-2.7-Flash";
      };
      model = {
        format = "Microsoft";
        name = "MAI-Image-2.7-Flash";
        version = "2026-11-02";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 6;
      };
    };

    "muse-spark-1.3" = {
      model = {
        format = "Meta";
        name = "muse-spark-1.3";
        version = "1";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 200;
      };
    };

    "muse-ember-1.1" = {
      model = {
        format = "Meta";
        name = "muse-ember-1.1";
        version = "1";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 200;
      };
    };

    "muse-wonder-1.0" = {
      model = {
        format = "Meta";
        name = "muse-wonder-1.0";
        version = "1";
      };
      sku = {
        name = "GlobalStandard";
        capacity = 200;
      };
    };
  };
}
