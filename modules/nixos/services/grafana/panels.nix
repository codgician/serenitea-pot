# Building blocks for the dashboards of inference servers
rec {
  datasource = {
    type = "prometheus";
    uid = "\${datasource}";
  };

  # What a counter gained in one step of the graph. Exact, unlike `increase()`,
  # except for the step in which the server restarts. `last_over_time` bridges
  # scrapes that failed.
  gained =
    counter:
    "clamp_min(last_over_time(${counter}[1m]) - last_over_time(${counter}[1m] offset $__interval), 0)";
  highest = gauge: "max_over_time(${gauge}[$__rate_interval])";

  query = expr: legendFormat: { inherit expr legendFormat; };

  panel =
    {
      id,
      type,
      title,
      description,
      x,
      y,
      w ? 12,
      h ? 8,
      queries,
      defaults ? { },
      overrides ? [ ],
      options ? { },
      extra ? { },
    }:
    {
      inherit
        datasource
        description
        id
        options
        title
        type
        ;
      gridPos = {
        inherit
          h
          w
          x
          y
          ;
      };
      fieldConfig = { inherit defaults overrides; };
      targets = builtins.genList (
        i:
        {
          inherit datasource;
          refId = builtins.substring i 1 "ABCDEFGH";
          editorMode = "code";
          range = true;
        }
        // builtins.elemAt queries i
      ) (builtins.length queries);
    }
    // extra;

  row = id: title: y: {
    inherit id title;
    type = "row";
    collapsed = false;
    gridPos = {
      h = 1;
      w = 24;
      x = 0;
      inherit y;
    };
    panels = [ ];
  };

  stat =
    {
      expr,
      unit,
      decimals ? null,
      ...
    }@args:
    panel (
      {
        type = "stat";
        y = 1;
        w = 4;
        h = 4;
        queries = [ (query expr "") ];
        defaults = {
          inherit decimals unit;
          color = {
            mode = "fixed";
            fixedColor = "text";
          };
        };
        options = {
          graphMode = "none";
          reduceOptions.calcs = [ "lastNotNull" ];
        };
      }
      // removeAttrs args [
        "expr"
        "unit"
        "decimals"
      ]
    );

  # The state at the end of the selected time, bridging scrapes that failed
  now =
    { expr, ... }@args:
    stat (
      {
        queries = [
          (
            query expr ""
            // {
              instant = true;
              range = false;
            }
          )
        ];
      }
      // args
    );

  graph =
    {
      unit,
      custom ? { },
      max ? null,
      decimals ? null,
      ...
    }@args:
    panel (
      {
        type = "timeseries";
        defaults = {
          inherit decimals max unit;
          min = 0;
          custom = {
            fillOpacity = 10;
            showPoints = "never";
            # Milliseconds, to bridge scrapes that failed
            spanNulls = 60000;
          }
          // custom;
        };
        options = {
          legend = {
            displayMode = "list";
            placement = "bottom";
          };
          tooltip = {
            mode = "multi";
            sort = "desc";
          };
        };
      }
      // removeAttrs args [
        "unit"
        "custom"
        "max"
        "decimals"
      ]
    );

  # Each bar covers one step, so the bars add up to the counter
  bars =
    args:
    graph (
      {
        decimals = 0;
        custom = {
          drawStyle = "bars";
          barAlignment = -1;
          fillOpacity = 80;
          lineWidth = 0;
          stacking = {
            group = "A";
            mode = "normal";
          };
        };
        extra.interval = "1m";
      }
      // args
    );

  dashed = name: {
    matcher = {
      id = "byRegexp";
      options = name;
    };
    properties = [
      {
        id = "custom.lineStyle";
        value = {
          fill = "dash";
          dash = [
            8
            8
          ];
        };
      }
      {
        id = "custom.fillOpacity";
        value = 0;
      }
    ];
  };

  dashboard =
    args:
    {
      editable = true;
      graphTooltip = 1;
      refresh = "10s";
      schemaVersion = 41;
      templating.list = [
        {
          name = "datasource";
          label = "Datasource";
          type = "datasource";
          query = "prometheus";
        }
      ];
      time = {
        from = "now-1h";
        to = "now";
      };
      timezone = "browser";
    }
    // args;
}
