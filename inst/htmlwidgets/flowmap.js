window.MapGLFlowmapPlugin = (function () {
  const overlayClusterLevelsCache = new WeakMap();
  const FLOWMAP_ATTRIBUTION_SELECTOR =
    ".mapboxgl-ctrl-attrib-inner, .maplibregl-ctrl-attrib-inner";
  const FLOWMAP_ATTRIBUTION_LINK_SELECTOR =
    'a[data-mapgl-flowmap-attribution="true"]';
  const FLOWMAP_ATTRIBUTION_SEPARATOR_SELECTOR =
    '[data-mapgl-flowmap-attribution-separator="true"]';
  const DEFAULT_LOCATION_TOOLTIP =
    "<strong>{name}</strong><br>Incoming trips: {totals.incomingCount}<br>Outgoing trips: {totals.outgoingCount}<br>Internal or round trips: {totals.internalCount}";
  const DEFAULT_FLOW_TOOLTIP = "<strong>{count}</strong> trips";

  function dataframeToRows(data, HTMLWidgets) {
    if (!data || Array.isArray(data) || typeof data !== "object") {
      return data;
    }

    if (HTMLWidgets && typeof HTMLWidgets.dataframeToD3 === "function") {
      return HTMLWidgets.dataframeToD3(data);
    }

    return data;
  }

  function attributionNodeHasContent(node) {
    if (!node) {
      return false;
    }

    if (
      node.nodeType === 1 &&
      (node.matches(FLOWMAP_ATTRIBUTION_LINK_SELECTOR) ||
        node.matches(FLOWMAP_ATTRIBUTION_SEPARATOR_SELECTOR))
    ) {
      return false;
    }

    return node.textContent && node.textContent.trim() !== "";
  }

  function hasNativeAttributionContent(attributionInner) {
    for (var i = 0; i < attributionInner.childNodes.length; i++) {
      if (attributionNodeHasContent(attributionInner.childNodes[i])) {
        return true;
      }
    }

    return false;
  }

  function makeFlowmapAttributionLink() {
    const link = document.createElement("a");
    link.href = "https://flowmap.gl/";
    link.target = "_blank";
    link.rel = "noopener noreferrer";
    link.setAttribute("data-mapgl-flowmap-attribution", "true");
    link.textContent = "Flowmap.gl";
    return link;
  }

  function normalizeFlowmapAttributionLink(link) {
    link.href = "https://flowmap.gl/";
    link.target = "_blank";
    link.rel = "noopener noreferrer";
    link.setAttribute("data-mapgl-flowmap-attribution", "true");
    link.textContent = "Flowmap.gl";
  }

  function ensureFlowmapAttribution(map) {
    if (!map || typeof map.getContainer !== "function") {
      return;
    }

    const container = map.getContainer();
    if (!container || typeof container.querySelector !== "function") {
      return;
    }

    const attributionInner = container.querySelector(
      FLOWMAP_ATTRIBUTION_SELECTOR
    );
    if (!attributionInner) {
      return;
    }

    const existingLinks = attributionInner.querySelectorAll(
      FLOWMAP_ATTRIBUTION_LINK_SELECTOR
    );
    var link = existingLinks[0] || makeFlowmapAttributionLink();

    normalizeFlowmapAttributionLink(link);

    for (var i = 1; i < existingLinks.length; i++) {
      existingLinks[i].remove();
    }

    const separators = attributionInner.querySelectorAll(
      FLOWMAP_ATTRIBUTION_SEPARATOR_SELECTOR
    );
    for (var j = 0; j < separators.length; j++) {
      separators[j].remove();
    }

    if (attributionInner.firstChild !== link) {
      attributionInner.insertBefore(link, attributionInner.firstChild);
    }

    if (hasNativeAttributionContent(attributionInner)) {
      const separator = document.createElement("span");
      separator.setAttribute(
        "data-mapgl-flowmap-attribution-separator",
        "true"
      );
      separator.textContent = " | ";
      attributionInner.insertBefore(separator, link.nextSibling);
    }
  }

  function installFlowmapAttributionRefresh(map) {
    if (!map || map._mapglFlowmapAttributionRefreshInstalled) {
      return;
    }

    var timer = null;
    const refresh = function () {
      if (timer) {
        clearTimeout(timer);
      }
      timer = setTimeout(function () {
        timer = null;
        ensureFlowmapAttribution(map);
      }, 50);
    };

    map._mapglFlowmapAttributionRefreshInstalled = true;
    map._mapglFlowmapAttributionRefresh = refresh;

    map.on("styledata", refresh);
    map.on("sourcedata", refresh);
    map.on("idle", refresh);
    map.once("remove", function () {
      if (timer) {
        clearTimeout(timer);
        timer = null;
      }
      map.off("styledata", refresh);
      map.off("sourcedata", refresh);
      map.off("idle", refresh);
      map._mapglFlowmapAttributionRefreshInstalled = false;
      map._mapglFlowmapAttributionRefresh = null;
    });

    ensureFlowmapAttribution(map);
  }

  // Location labels can be held back until the map is zoomed in far enough
  // (settings.locationLabelsMinZoom), so a wide view is not a pile of text.
  function flowmapLabelsVisible(map, settings) {
    if (!settings || !settings.locationLabelsEnabled) {
      return false;
    }
    const minZoom = settings.locationLabelsMinZoom;
    if (minZoom == null || !map || typeof map.getZoom !== "function") {
      return true;
    }
    return map.getZoom() >= minZoom;
  }

  // Redraw only when a zoom crosses a label threshold, not on every zoom tick.
  function installFlowmapLabelZoomWatch(map) {
    if (map._flowmapLabelZoomWatch) {
      return;
    }
    map._flowmapLabelZoomWatch = true;
    const labelState = function () {
      return (map._flowmapsConfig || [])
        .map(function (config) {
          return flowmapLabelsVisible(map, config.settings) ? "1" : "0";
        })
        .join("");
    };
    map.on("zoom", function () {
      const watching = (map._flowmapsConfig || []).some(function (config) {
        return config.settings && config.settings.locationLabelsMinZoom != null;
      });
      if (!watching) {
        return;
      }
      const state = labelState();
      if (state !== map._flowmapLabelZoomState) {
        map._flowmapLabelZoomState = state;
        redrawFlowmaps(map, map._flowmapHTMLWidgets);
      }
    });
  }

  function getTooltipStore(map) {
    if (!map._mapglFlowmapTooltips) {
      map._mapglFlowmapTooltips = {};
    }
    return map._mapglFlowmapTooltips;
  }

  function hideFlowmapTooltip(map, id) {
    const store = getTooltipStore(map);
    const tooltip = store[id];
    if (!tooltip) {
      return;
    }
    if (tooltip.popup) {
      tooltip.popup.remove();
    }
    if (tooltip.element) {
      tooltip.element.style.display = "none";
    }
  }

  function hideAllFlowmapTooltips(map) {
    const store = getTooltipStore(map);
    Object.keys(store).forEach(function (id) {
      hideFlowmapTooltip(map, id);
    });
  }

  function hideOtherFlowmapTooltips(map, activeId) {
    const store = getTooltipStore(map);
    Object.keys(store).forEach(function (id) {
      if (id !== activeId) {
        hideFlowmapTooltip(map, id);
      }
    });
  }

  function getPopupConstructor() {
    if (typeof mapboxgl !== "undefined" && mapboxgl.Popup) {
      return mapboxgl.Popup;
    }
    if (typeof maplibregl !== "undefined" && maplibregl.Popup) {
      return maplibregl.Popup;
    }
    return null;
  }

  function escapeHTML(value) {
    return String(value == null ? "" : value)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#39;");
  }

  // Mapbox-style expression evaluator (concat / number-format / get). flowmap
  // is a separate IIFE and cannot reach the bindings' copy, so it carries its
  // own — keep in sync with evaluateExpression in mapboxgl.js / maplibregl.js.
  function evaluateExpression(expression, properties) {
    // Delegate to the shared mapgl-expressions evaluator (loaded by the
    // host widget's dependencies); the switch below is only a fallback.
    if (window._mapglEvaluateExpression) {
      return window._mapglEvaluateExpression(expression, properties);
    }
    if (!window._mapglExprMissingWarned && window.console) {
      window._mapglExprMissingWarned = true;
      console.warn(
        "[mapgl] shared expression evaluator not loaded; conditional " +
          "popup/tooltip operators are unavailable.",
      );
    }

    if (!Array.isArray(expression)) {
      return expression;
    }
    const operator = expression[0];
    switch (operator) {
      case "get":
        return properties[expression[1]];
      case "concat":
        return expression
          .slice(1)
          .map(function (item) {
            return evaluateExpression(item, properties);
          })
          .join("");
      case "to-string":
        return String(evaluateExpression(expression[1], properties));
      case "to-number":
        return Number(evaluateExpression(expression[1], properties));
      case "number-format": {
        const value = evaluateExpression(expression[1], properties);
        const options = expression[2] || {};
        const locale = options.locale || "en-US";
        const formatOptions = {};
        if (options.style) formatOptions.style = options.style;
        if (options.currency) formatOptions.currency = options.currency;
        if (options.unit) formatOptions.unit = options.unit;
        if (options.hasOwnProperty("min-fraction-digits")) {
          formatOptions.minimumFractionDigits = options["min-fraction-digits"];
        }
        if (options.hasOwnProperty("max-fraction-digits")) {
          formatOptions.maximumFractionDigits = options["max-fraction-digits"];
        }
        if (options.hasOwnProperty("min-integer-digits")) {
          formatOptions.minimumIntegerDigits = options["min-integer-digits"];
        }
        if (options.notation) formatOptions.notation = options.notation;
        if (options.compactDisplay) {
          formatOptions.compactDisplay = options.compactDisplay;
        }
        if (options.hasOwnProperty("useGrouping")) {
          formatOptions.useGrouping = options.useGrouping;
        }
        return new Intl.NumberFormat(locale, formatOptions).format(value);
      }
      default:
        // Unknown operator in the fallback path: render nothing rather
        // than leaking the raw array into the tooltip
        return "";
    }
  }

  function getPathValue(object, path) {
    if (!object || !path) {
      return undefined;
    }

    return path.split(".").reduce(function (value, key) {
      if (value == null) {
        return undefined;
      }
      return value[key];
    }, object);
  }

  // Render a {brace} template against a properties object — shared package-wide
  // tooltip syntax (mirrors renderTemplate in the bindings). Dotted paths work
  // because the flat property bag below also keeps the nested object.
  function renderTemplate(template, properties) {
    if (typeof template !== "string") {
      return template;
    }
    return template.replace(/\{([^}]+)\}/g, function (match, path) {
      const value = getPathValue(properties, path.trim());
      return value == null ? "" : escapeHTML(value);
    });
  }

  // Resolve a tooltip/popup content spec: array -> expression, "{..}" -> brace
  // template, string -> column-name lookup on the property bag.
  function resolveTooltipContent(spec, properties) {
    if (Array.isArray(spec)) {
      return evaluateExpression(spec, properties);
    }
    if (typeof spec === "string" && spec.indexOf("{") !== -1) {
      return renderTemplate(spec, properties);
    }
    return properties[spec];
  }

  // Build a flat property bag for a picked location/flow so templates and
  // expressions can use simple keys (origin_id, dest_name, incoming, ...). The
  // original nested object is preserved so dotted paths ({origin.id},
  // {totals.incomingCount}) keep resolving too.
  // Index the original flow rows by origin/dest so a hovered flow can carry
  // its row's extra columns. FlowmapGL aggregates flows before drawing, so the
  // picked object holds only its two ends and its total. A pair with more than
  // one row (a time series, repeated pairs) maps to null: its extra columns
  // would be ambiguous. Cached per rows array.
  function flowmapRowKey(origin, dest) {
    return String(origin) + "\u0000" + String(dest);
  }

  function getFlowRowIndex(config) {
    const data = config && config.data;
    const rows = data && data._flowsRows;
    if (!Array.isArray(rows)) {
      return null;
    }
    if (data._flowsRowIndex && data._flowsRowIndexRows === rows) {
      return data._flowsRowIndex;
    }
    const index = new Map();
    rows.forEach(function (row) {
      const key = flowmapRowKey(row.origin, row.dest);
      index.set(key, index.has(key) ? null : row);
    });
    data._flowsRowIndex = index;
    data._flowsRowIndexRows = rows;
    return index;
  }

  function getLocationRowIndex(config) {
    const data = config && config.data;
    const rows = data && data._locationsRows;
    if (!Array.isArray(rows)) {
      return null;
    }
    if (data._locationsRowIndex && data._locationsRowIndexRows === rows) {
      return data._locationsRowIndex;
    }
    const index = new Map();
    rows.forEach(function (row) {
      index.set(String(row.id), row);
    });
    data._locationsRowIndex = index;
    data._locationsRowIndexRows = rows;
    return index;
  }

  // FlowmapGL uses one name for map labels and picked objects. With a label
  // column, tooltips and popups keep the location's own `name` (or `id`).
  function sourceLocationName(config, location) {
    const settings = (config && config.settings) || {};
    if (!settings.locationLabelColumn || !location) return undefined;
    const index = getLocationRowIndex(config);
    const row = index && index.get(String(location.id));
    if (!row) return undefined;
    return row.name === null || row.name === undefined || row.name === ""
      ? row.id
      : row.name;
  }

  function flowmapProps(object, objectType, config) {
    const props = Object.assign({}, object);
    if (objectType === "location") {
      const ownName = sourceLocationName(config, object.location || object);
      if (ownName !== undefined) {
        props.name = ownName;
      }
      const totals = object.totals || {};
      props.incoming = totals.incomingCount;
      props.outgoing = totals.outgoingCount;
      props.internal = totals.internalCount;
      // Extra `locations` columns sit on the nested row; lift them so a bare
      // column name, a plain {column} and get_column() all reach them.
      const locationRow = object.location || {};
      Object.keys(locationRow).forEach(function (key) {
        if (!(key in props)) {
          props[key] = locationRow[key];
        }
      });
    } else if (objectType === "flow") {
      const origin = object.origin || {};
      const dest = object.dest || {};
      const originName = sourceLocationName(config, origin);
      const destName = sourceLocationName(config, dest);
      props.origin_id = origin.id;
      props.origin_name = originName !== undefined ? originName : origin.name;
      props.dest_id = dest.id;
      props.dest_name = destName !== undefined ? destName : dest.name;
      // Extra `flows` columns, when the hovered flow is exactly one input row
      // (not a clustered or summed flow). Built-in keys are never overwritten.
      const index = getFlowRowIndex(config);
      const row = index && index.get(flowmapRowKey(origin.id, dest.id));
      if (row) {
        Object.keys(row).forEach(function (key) {
          if (!(key in props)) {
            props[key] = row[key];
          }
        });
      }
    }
    return props;
  }

  function getTooltipHTML(config, info, behavior) {
    const interaction = config[behavior] || {};
    const object = info && info.object;
    if (!object) {
      return null;
    }

    // Determine object type if missing
    let objectType = object.type;
    if (!objectType) {
      if (object.lat != null && object.lon != null) {
        objectType = "location";
      } else if (object.origin != null && object.dest != null) {
        objectType = "flow";
      }
    }

    if (!objectType) {
      return null;
    }

    // The per-type content spec is one of the package-wide tooltip forms:
    //   true   -> the default {brace} template for this object type
    //   false  -> disabled
    //   string -> a column name or {brace} template
    //   array  -> a concat()/number_format() expression
    const spec = interaction[objectType];
    if (spec == null || spec === false) {
      return null;
    }

    const props = flowmapProps(object, objectType, config);

    let html;
    if (spec === true) {
      const template =
        objectType === "location"
          ? DEFAULT_LOCATION_TOOLTIP
          : DEFAULT_FLOW_TOOLTIP;
      html = renderTemplate(template, props);
    } else {
      const resolved = resolveTooltipContent(spec, props);
      html = resolved == null ? "" : String(resolved);
    }

    return html || null;
  }

  function getTooltipLngLat(map, info) {
    if (info && info.lngLat) {
      return info.lngLat;
    }
    if (info && Array.isArray(info.coordinate)) {
      return info.coordinate;
    }

    const object = info && info.object;
    if (!object) {
      return null;
    }

    if (object.type === "location" && object.location) {
      const location = object.location;
      if (location.lon != null && location.lat != null) {
        return [location.lon, location.lat];
      }
    }

    if (object.type === "flow" && object.origin && object.dest) {
      const origin = object.origin;
      const dest = object.dest;
      if (
        origin.lon != null &&
        origin.lat != null &&
        dest.lon != null &&
        dest.lat != null
      ) {
        return [(origin.lon + dest.lon) / 2, (origin.lat + dest.lat) / 2];
      }
    }

    return null;
  }

  function getTooltipPoint(map, info) {
    if (info && Number.isFinite(info.x) && Number.isFinite(info.y)) {
      return { x: info.x, y: info.y };
    }

    const lngLat = getTooltipLngLat(map, info);
    if (lngLat && map && typeof map.project === "function") {
      return map.project(lngLat);
    }

    return null;
  }

  function mergeClassName(base, extra) {
    return extra ? base + " " + extra : base;
  }

  function generateHash(str) {
    let hash = 0;
    for (let i = 0; i < str.length; i++) {
      const char = str.charCodeAt(i);
      hash = (hash << 5) - hash + char;
      hash |= 0;
    }
    return Math.abs(hash).toString(36);
  }

  function ensureCustomStyle(css, className) {
    const selector = className || "mapgl-custom-" + generateHash(css);
    const styleId = "style-" + selector;
    if (!document.getElementById(styleId)) {
      const style = document.createElement("style");
      style.id = styleId;
      style.textContent = "." + selector + " { " + css + " }";
      document.head.appendChild(style);
    }
    return selector;
  }

  // ---- tooltip/popup theming (mapgl_tooltip_style spec) -------------------
  // Mirrors tooltipStyleToClass in the bindings; flowmap additionally needs an
  // inline form because its "floating" tooltip is a bare <div>, not a Popup.
  function tooltipHexToRgba(color, alpha) {
    if (typeof color !== "string" || color.charAt(0) !== "#") return color;
    let h = color.slice(1);
    if (h.length === 3) {
      h = h.split("").map(function (c) { return c + c; }).join("");
    }
    const r = parseInt(h.slice(0, 2), 16);
    const g = parseInt(h.slice(2, 4), 16);
    const b = parseInt(h.slice(4, 6), 16);
    return "rgba(" + r + ", " + g + ", " + b + ", " + alpha + ")";
  }

  // Returns { decls: "background:...;color:...;", background: <bg or null> }.
  function tooltipStyleDecls(spec) {
    let bg = spec.background_color;
    if (bg != null && spec.background_opacity != null) {
      bg = tooltipHexToRgba(bg, spec.background_opacity);
    }
    const d = [];
    if (bg != null) d.push("background:" + bg + ";");
    if (spec.text_color != null) d.push("color:" + spec.text_color + ";");
    if (spec.border_color != null || spec.border_width != null) {
      const bw = spec.border_width == null ? 1 : spec.border_width;
      const bc = spec.border_color == null ? "transparent" : spec.border_color;
      d.push("border:" + bw + "px solid " + bc + ";");
    }
    if (spec.border_radius != null) {
      d.push("border-radius:" + spec.border_radius + "px;");
    }
    if (spec.font_family != null) d.push("font-family:" + spec.font_family + ";");
    if (spec.font_size != null) d.push("font-size:" + spec.font_size + "px;");
    if (spec.font_weight != null) d.push("font-weight:" + spec.font_weight + ";");
    if (spec.padding != null) d.push("padding:" + spec.padding + "px;");
    if (spec.max_width != null) {
      const mw =
        typeof spec.max_width === "number" ? spec.max_width + "px" : spec.max_width;
      d.push("max-width:" + mw + ";");
    }
    if (spec.shadow) {
      const ss = spec.shadow_size == null ? 8 : spec.shadow_size;
      const sc = spec.shadow_color == null ? "rgba(0, 0, 0, 0.2)" : spec.shadow_color;
      d.push("box-shadow:0 2px " + ss + "px " + sc + ";");
    }
    return { decls: d.join(""), background: bg };
  }

  // Scoped class for an anchored Popup (targets .popup-content + tip).
  function tooltipStyleToClass(spec) {
    if (!spec || typeof spec !== "object") return null;
    if (!window._mapglTooltipStyleClasses) window._mapglTooltipStyleClasses = {};
    const cache = window._mapglTooltipStyleClasses;
    const key = JSON.stringify(spec);
    if (cache[key]) return cache[key];
    const cls = "mapgl-tooltip-style-" + (Object.keys(cache).length + 1);
    const built = tooltipStyleDecls(spec);
    let css =
      "." + cls + " .mapboxgl-popup-content, ." + cls +
      " .maplibregl-popup-content {" + built.decls + "}";
    if (built.background != null) {
      css +=
        "." + cls + " .mapboxgl-popup-tip, ." + cls +
        " .maplibregl-popup-tip {border-top-color:" + built.background +
        ";border-bottom-color:" + built.background + ";}";
    }
    const styleEl = document.createElement("style");
    styleEl.textContent = css;
    document.head.appendChild(styleEl);
    cache[key] = cls;
    return cls;
  }

  // Inline declarations for a floating tooltip <div>.
  function tooltipStyleInline(spec) {
    if (!spec || typeof spec !== "object") return "";
    return tooltipStyleDecls(spec).decls;
  }

  function tooltipStyleOffset(spec) {
    const offset = spec && spec.offset;
    if (Array.isArray(offset) && offset.length >= 2) {
      return [Number(offset[0]) || 0, Number(offset[1]) || 0];
    }
    if (typeof offset === "number") return [offset, offset];
    return [10, 10];
  }

  // tooltip_style(hide_after = ) / popup_style(hide_after = ): seconds after
  // which the tooltip or popup hides on its own. A tooltip's clock restarts
  // each time the pointer moves over a flow or location.
  function scheduleFlowmapAutoHide(map, id, storeKey, styleSpec, hide) {
    const store = getTooltipStore(map);
    if (!store[id]) store[id] = {};
    if (!store[id]._timers) store[id]._timers = {};
    const timers = store[id]._timers;
    if (timers[storeKey]) {
      clearTimeout(timers[storeKey]);
      timers[storeKey] = null;
    }
    const seconds = styleSpec && Number(styleSpec.hide_after);
    if (!(seconds > 0)) {
      return;
    }
    timers[storeKey] = setTimeout(function () {
      timers[storeKey] = null;
      hide();
    }, seconds * 1000);
  }

  function showInteractiveUI(map, config, info, behavior) {
    const interaction = config[behavior];
    if (!interaction || !interaction.enabled) return;

    const html = getTooltipHTML(config, info, behavior);
    if (!html) {
      if (behavior === "tooltip") hideFlowmapTooltip(map, config.id);
      return;
    }

    const lngLat = getTooltipLngLat(map, info);
    if (!lngLat) {
      if (behavior === "tooltip") hideFlowmapTooltip(map, config.id);
      return;
    }

    // Dismiss existing interactions of other types if needed
    if (behavior === "popup") {
      hideFlowmapTooltip(map, config.id);
    }

    // interaction.style is a mapgl_tooltip_style spec (appearance + position).
    const styleSpec = interaction.style || {};
    const position = styleSpec.position || "floating";

    if (position === "anchored") {
      const Popup = getPopupConstructor();
      if (!Popup) return;

      const className = mergeClassName(
        "mapgl-flowmap-tooltip",
        tooltipStyleToClass(styleSpec),
      );

      const options = {
        closeButton: behavior === "popup",
        closeOnClick: behavior === "popup" ? false : true,
        maxWidth: "400px",
        className: className,
      };

      const store = getTooltipStore(map);
      if (!store[config.id]) store[config.id] = {};

      const storeKey = behavior === "popup" ? "clickPopup" : "popup";

      if (store[config.id][storeKey]) {
        store[config.id][storeKey].remove();
      }

      const anchoredPopup = new Popup(options)
        .setLngLat(lngLat)
        .setHTML(html)
        .addTo(map);
      store[config.id][storeKey] = anchoredPopup;
      scheduleFlowmapAutoHide(map, config.id, storeKey, styleSpec, function () {
        anchoredPopup.remove();
      });
    } else {
      // Floating mode: a bare <div> styled inline from the spec.
      const point = getTooltipPoint(map, info);
      if (!point || !map || typeof map.getContainer !== "function") return;

      const store = getTooltipStore(map);
      if (!store[config.id]) store[config.id] = {};

      const storeKey = behavior === "popup" ? "clickElement" : "element";

      if (!store[config.id][storeKey]) {
        const element = document.createElement("div");
        element.style.position = "absolute";
        element.style.zIndex = "1000";
        map.getContainer().appendChild(element);
        store[config.id][storeKey] = element;
      }

      const element = store[config.id][storeKey];

      // Base class supplies layout/positioning; the spec supplies the theme
      // (background/border/etc.) as inline declarations.
      element.className = "mapgl-flowmap-example-tooltip flowmap-tooltip";
      element.style.cssText =
        "position:absolute;z-index:1000;" + tooltipStyleInline(styleSpec);
      element.innerHTML = html;

      const offset = tooltipStyleOffset(styleSpec);
      element.style.left = point.x + offset[0] + "px";
      element.style.top = point.y + offset[1] + "px";
      element.style.display = "block";
      element.style.pointerEvents = behavior === "popup" ? "auto" : "none";
      scheduleFlowmapAutoHide(map, config.id, storeKey, styleSpec, function () {
        element.style.display = "none";
      });

      if (behavior === "popup") {
        // Delayed listener to avoid immediate dismissal from bubbling
        setTimeout(() => {
          const closeHandler = (e) => {
            // Don't close if we clicked inside the popup element itself
            if (element.contains(e.target)) return;
            element.style.display = "none";
            map.off("click", closeHandler);
          };
          map.on("click", closeHandler);
        }, 100);
      }
    }
  }

  function getElementOffset(options) {
    const offset = options && options.offset;
    if (Array.isArray(offset) && offset.length >= 2) {
      return [Number(offset[0]) || 0, Number(offset[1]) || 0];
    }
    if (typeof offset === "number") {
      return [offset, offset];
    }
    return [10, 10];
  }

  // A standalone Deck canvas must use FlowmapGL's frame-level clear effect
  // and its matching CSS compositing for non-accumulating GPU blending.
  // The overlay canvas is shared: use the first visible flowmap's settings.
  function applyStandaloneFlowmapCanvasSettings(map, settings) {
    const canvas = map._deckCanvas;
    if (!canvas) return;
    const props = {
      blendingMode: settings.blendingMode || "normal",
      darkMode: Boolean(settings.darkMode)
    };

    if (props.blendingMode === "non-accumulating") {
      canvas.style.mixBlendMode = FlowmapGL.getFlowmapCanvasStyle(props).mixBlendMode;
    } else if (settings.flowBlend) {
      canvas.style.mixBlendMode = typeof settings.flowBlend === "string"
        ? settings.flowBlend
        : (props.darkMode ? "screen" : "multiply");
    } else {
      canvas.style.mixBlendMode = "";
    }

    const key = props.blendingMode + ":" + props.darkMode;
    if (map._deckgl && map._flowmapCanvasModeKey !== key) {
      map._deckgl.setProps({
        effects: FlowmapGL.getFlowmapCanvasEffects(props)
      });
      map._flowmapCanvasModeKey = key;
    }
  }

  // Connect the upstream FlowmapLegendWidget to each flowmap's live scale state.
  function flowmapLegendWidgets(map) {
    if (!FlowmapGL.FlowmapLegendWidget) return [];
    if (!map._flowmapLegendWidgetCache) map._flowmapLegendWidgetCache = {};
    return (map._flowmapLegendsConfig || []).map(function (spec) {
      const layer = (map._flowmapsConfig || []).find(function (c) { return c.id === spec.id; });
      if (!layer || layer.visibility === "none") return null;
      const opts = layer.settings || {};
      const id = spec.id;
      const props = {
        id: "mapgl-flowmap-legend-" + id,
        placement: spec.placement || "bottom-left",
        sections: spec.sections || ["flowThickness", "locationCircles"],
        showLockControl: spec.showLockControl !== false,
        darkMode: Boolean(opts.darkMode),
        scaleState: map._flowmapScaleStates && map._flowmapScaleStates[id],
        style: {pointerEvents: "auto", margin: "12px", marginBottom: "44px"},
        onToggleLock: function (locked) {
          // Only the lock state changes; configured domains stay in place.
          setSettings(map, id, {scaleLock: locked});
        }
      };
      // Keep widget identity stable when flow layers redraw (e.g. during
      // hover spotlight). Otherwise legend DOM and the focused lock button
      // would be repeatedly unmounted.
      // Re-render only when the legend's inputs change: rendering replaces
      // its DOM, which would also drop keyboard focus from the lock button.
      const key = JSON.stringify([props.placement, props.sections,
        props.showLockControl, props.darkMode, props.scaleState || null]);
      let widget = map._flowmapLegendWidgetCache[id];
      if (!widget) {
        widget = new FlowmapGL.FlowmapLegendWidget(props);
        widget._mapglKey = key;
        map._flowmapLegendWidgetCache[id] = widget;
      } else if (widget._mapglKey !== key) {
        const root = widget.rootElement;
        const active = typeof document !== "undefined" ? document.activeElement : null;
        const hadFocus = Boolean(root && active && root.contains(active));
        widget._mapglKey = key;
        widget.setProps(props);
        if (hadFocus) {
          requestAnimationFrame(function () {
            const button = widget.rootElement && widget.rootElement.querySelector("button");
            if (button) button.focus();
          });
        }
      }
      return widget;
    }).filter(Boolean);
  }

  function refreshFlowmapLegendWidgets(map) {
    const overlay = map._mapglFlowmapOverlay || map._deckgl;
    if (overlay && (map._flowmapLegendsConfig || []).length) {
      overlay.setProps({widgets: flowmapLegendWidgets(map)});
    }
  }

  function ensureOverlay(map, interleaved, elId, settings) {
    if (typeof FlowmapGL === "undefined") {
      console.error("FlowmapGL is not loaded. Cannot add flowmap layers.");
      return null;
    }
    // Globe flows use one GlobeView on the standalone Deck. FlowmapLayer
    // draws into it without a view ID. R rejects globe with before_id/slot.
    const globe = settings && settings.flowProjection === "globe";
    const deckViews = globe ? new FlowmapGL.GlobeView({id: "maplibre"}) : undefined;

    if (interleaved) {
      // Interleaved mode (MapboxOverlay) for layer ordering (beforeId/slot)
      if (
        map._mapglFlowmapOverlay &&
        map._mapglFlowmapOverlayInterleaved === true
      ) {
        return map._mapglFlowmapOverlay;
      }

      // Cleanup standalone Deck if any
      if (map._deckgl) {
        try {
          map._deckgl.finalize();
        } catch (e) {}
        map._deckgl = null;
      }
      if (map._deckContainer) {
        try {
          map._deckContainer.remove();
        } catch (e) {}
        map._deckContainer = null;
      }

      if (map._mapglFlowmapOverlay) {
        try {
          map.removeControl(map._mapglFlowmapOverlay);
        } catch (e) {}
      }

      const overlay = new FlowmapGL.MapboxOverlay({
        interleaved: true,
        layers: [],
      });

      map.addControl(overlay);
      map._mapglFlowmapOverlay = overlay;
      map._mapglFlowmapOverlayInterleaved = true;
      map._flowmapCanvasModeKey = null;

      map.once("remove", function () {
        map._mapglFlowmapOverlay = null;
        map._mapglFlowmapLayers = [];
      });

      return overlay;
    } else {
      // Standalone mode: Create standalone Deck container to bypass nested control stacking context.
      // This is crucial because CSS mix-blend-mode will not blend with sibling map canvas elements
      // if nested deep inside Mapbox/MapLibre's .mapboxgl-control-container hierarchy.
      if (
        map._deckgl &&
        map._mapglFlowmapOverlayInterleaved === false
      ) {
        // Reconfigure CSS compositing and frame effects when a widget updates.
        applyStandaloneFlowmapCanvasSettings(map, settings || {});
        return map._deckgl;
      }

      // Cleanup MapboxOverlay if any
      if (map._mapglFlowmapOverlay) {
        try {
          map.removeControl(map._mapglFlowmapOverlay);
        } catch (e) {}
        map._mapglFlowmapOverlay = null;
      }
      if (map._deckgl) {
        try {
          map._deckgl.finalize();
        } catch (e) {}
        map._deckgl = null;
      }
      if (map._deckContainer) {
        try {
          map._deckContainer.remove();
        } catch (e) {}
        map._deckContainer = null;
      }

      const container = map.getContainer();

      // Create overlay container div directly under map container (sibling of canvas container)
      const deckContainer = document.createElement("div");
      deckContainer.id = "deck-container-" + elId;
      deckContainer.style.cssText = "position:absolute;top:0;left:0;width:100%;height:100%;pointer-events:none;";
      container.appendChild(deckContainer);

      // Create standalone canvas
      const deckCanvas = document.createElement("canvas");
      deckCanvas.id = "deck-canvas-" + elId;
      deckCanvas.style.cssText = "width:100%;height:100%;";
      deckContainer.appendChild(deckCanvas);

      map._deckContainer = deckContainer;
      map._deckCanvas = deckCanvas;

      const center = map.getCenter();
      const initialViewState = {
        longitude: center.lng,
        latitude: center.lat,
        zoom: map.getZoom(),
        pitch: map.getPitch(),
        bearing: map.getBearing()
      };

      const deckInstance = new FlowmapGL.Deck({
        canvas: deckCanvas,
        ...(deckViews ? {views: deckViews} : {}),
        controller: false, // map controls the camera
        _useDevicePixels: true,
        initialViewState: initialViewState,
        layers: [],
        getTooltip: null,
        pickingRadius: 5
      });

      // Synchronize standalone Deck viewport state with map moves
      const syncViewState = () => {
        const center = map.getCenter();
        deckInstance.setProps({
          viewState: {
            longitude: center.lng,
            latitude: center.lat,
            zoom: map.getZoom(),
            pitch: map.getPitch(),
            bearing: map.getBearing()
          }
        });
      };

      map.on("move", syncViewState);
      map.on("moveend", syncViewState);
      syncViewState();

      // Forward mouse events from Mapbox to standalone Deck for picking / hover tooltips.
      // We manually delegate hover and click events to the deck.gl sublayers, which
      // automatically propagates them up to the composite FlowmapLayer. This ensures
      // that the composite layer's internal highlight state is updated synchronously,
      // and its async picking info enrichment is executed before calling our custom handlers.
      const onMapMouseMove = (e) => {
        if (!deckInstance || !map._mapglFlowmapLayers || map._mapglFlowmapLayers.length === 0) return;
        const { x, y } = e.point;
        try {
          // Prefer location circles so spotlighting cannot be triggered by a
          // flow arrow. If a flow tooltip is enabled, fall back to a regular
          // pick when no circle was hit so standalone mode can show it too.
          const locationInfo = pickFlowmapLocation(deckInstance, map, x, y, 6);
          const hasFlowTooltip = (map._flowmapsConfig || []).some(function (config) {
            return config.tooltip && config.tooltip.enabled &&
              config.tooltip.flow !== false;
          });
          const info = locationInfo || (hasFlowTooltip
            ? deckInstance.pickObject({ x, y, radius: 2 })
            : null);
          map.getCanvas().style.cursor = info ? "pointer" : "";

          if (info && info.layer) {
            const event = { srcEvent: e.originalEvent || e };
            info.x = x;
            info.y = y;
            info.lngLat = e.lngLat;
            if (e.lngLat) {
              info.coordinate = [e.lngLat.lng, e.lngLat.lat];
            }
            if (typeof info.layer.onHover === "function") {
              info.layer.onHover(info, event);
            } else if (info.layer.props && typeof info.layer.props.onHover === "function") {
              info.layer.props.onHover(info, event);
            }
          } else {
            hideAllFlowmapTooltips(map);
            // Clear FlowmapLayer's internal hover state directly. Its onHover
            // prop is an async picking wrapper and needs a real PickingInfo;
            // calling it with a synthetic {index: -1} can reject while it
            // tries to enrich the missing sourceLayer.
            map._mapglFlowmapLayers.forEach((layer) => {
              if (layer.state && typeof layer.setState === "function" &&
                  (layer.state.highlightedObject || layer.state.pickingInfo)) {
                layer.setState({ highlightedObject: undefined, pickingInfo: undefined });
              }
              if (typeof layer._mapglOnHover === "function") {
                layer._mapglOnHover({ index: -1 }, {});
              }
            });
          }
        } catch (err) {
          // Ignore deck.gl picking errors during init / rapid movement
        }
      };

      const dispatchFlowmapClick = (point, lngLat, sourceEvent) => {
        if (!deckInstance || !map._mapglFlowmapLayers || map._mapglFlowmapLayers.length === 0) return;
        const { x, y } = point;
        try {
          const info = pickFlowmapLocation(deckInstance, map, x, y, 8) ||
            deckInstance.pickObject({ x, y, radius: 5 });
          if (info && info.layer) {
            const event = {
              srcEvent: sourceEvent,
              shiftKey: hasShiftModifier(sourceEvent) ||
                map._flowmapShiftClickPending
            };
            info.x = x;
            info.y = y;
            info.lngLat = lngLat;
            if (lngLat) {
              info.coordinate = [lngLat.lng, lngLat.lat];
            }
            if (typeof info.layer.onClick === "function") {
              info.layer.onClick(info, event);
            } else if (info.layer.props && typeof info.layer.props.onClick === "function") {
              info.layer.props.onClick(info, event);
            }
          }
        } catch (err) {
          // Ignore deck.gl picking errors
        }
      };

      const onMapClick = (e) => {
        const sourceEvent = e.originalEvent || e;
        dispatchFlowmapClick(e.point, e.lngLat, sourceEvent);
      };

      if (!map._hasDeckMoveListener) {
        map.on("mousemove", onMapMouseMove);
        map.on("mousedown", function (event) {
          const sourceEvent = event.originalEvent || event;
          const shiftClick = hasShiftModifier(sourceEvent);
          map._flowmapShiftClickPending = shiftClick && sourceEvent.button === 0;
          if (!map._flowmapShiftClickPending || !event.point) return;

          // MapLibre's box-zoom handler consumes Shift-click at window capture
          // before it emits a map click. Suppress box zoom only when the
          // pointer is on a location in a click-to-filter flowmap, so the
          // normal click event can reach the selection handler. Shift-drag
          // elsewhere keeps MapLibre's box-zoom behavior.
          const info = pickFlowmapLocation(
            deckInstance,
            map,
            event.point.x,
            event.point.y,
            8
          );
          const pickedLayerId = info &&
            ((info.sourceLayer && info.sourceLayer.id) ||
              (info.layer && info.layer.id));
          const clickToFilterEnabled = pickedLayerId &&
            (map._flowmapsConfig || []).some(function (config) {
              const settings = config.settings || {};
              const id = String(config.id);
              return settings.clickToFilter !== false &&
                (pickedLayerId === id || pickedLayerId === id + "-circles");
            });
          if (clickToFilterEnabled && typeof event.preventDefault === "function") {
            event.preventDefault();
          }
        });
        map.on("click", onMapClick);
        map.on("mouseout", function () {
          hideAllFlowmapTooltips(map);
          // Clear hover highlights on mouseout — directly update state to avoid async delay
          let needsRedraw = false;
          if (map._flowmapHoverTimers) {
            Object.keys(map._flowmapHoverTimers).forEach(function(id) {
              if (map._flowmapHoverTimers[id]) {
                clearTimeout(map._flowmapHoverTimers[id]);
                map._flowmapHoverTimers[id] = null;
              }
            });
          }
          if (map._flowmapHoveredLocation) {
            Object.keys(map._flowmapHoveredLocation).forEach(function(id) {
              if (map._flowmapHoveredLocation[id] !== null) {
                map._flowmapHoveredLocation[id] = null;
                needsRedraw = true;
              }
            });
          }
          if (needsRedraw) {
            redrawFlowmaps(map, map._flowmapHTMLWidgets);
          }
          // Clear FlowmapLayer's internal hover state without passing fake
          // picking info through its async onHover wrapper.
          if (map._mapglFlowmapLayers) {
            map._mapglFlowmapLayers.forEach((layer) => {
              if (layer.state && typeof layer.setState === "function" &&
                  (layer.state.highlightedObject || layer.state.pickingInfo)) {
                layer.setState({ highlightedObject: undefined, pickingInfo: undefined });
              }
              if (typeof layer._mapglOnHover === "function") {
                layer._mapglOnHover({ index: -1 }, {});
              }
            });
          }
        });
        map._hasDeckMoveListener = true;
      }

      map._deckgl = deckInstance;
      map._mapglFlowmapOverlayInterleaved = false;

      // Keep the canvas outside a z-index stacking context so CSS blending
      // combines it with the underlying MapLibre/Mapbox basemap.
      applyStandaloneFlowmapCanvasSettings(map, settings || {});

      map.once("remove", function () {
        if (map._deckgl) {
          try {
            map._deckgl.finalize();
          } catch (e) {}
          map._deckgl = null;
        }
        if (map._deckContainer) {
          try {
            map._deckContainer.remove();
          } catch (e) {}
          map._deckContainer = null;
        }
        map._mapglFlowmapLayers = [];
        hideAllFlowmapTooltips(map);
      });

      return deckInstance;
    }
  }

  function flowmapDataComparator(nextData, previousData) {
    // makeLayer creates a fresh wrapper object on every redraw, including
    // filter-only updates. Keep FlowmapLayer's data provider and selector
    // memoization when the underlying row arrays have not changed.
    return Boolean(
      nextData &&
      previousData &&
      nextData.locations === previousData.locations &&
      nextData.flows === previousData.flows &&
      nextData.clusterLevels === previousData.clusterLevels &&
      // With clustering, FlowmapGL stores location names in its cluster
      // index when it builds the data provider. A new label column needs a
      // new provider, or the labels keep the old names.
      nextData.labelColumn === previousData.labelColumn
    );
  }

  function copyClusterLevelsForOverlay(clusterLevels) {
    if (!clusterLevels || typeof clusterLevels !== "object") {
      return clusterLevels;
    }
    let copied = overlayClusterLevelsCache.get(clusterLevels);
    if (!copied) {
      // Context and spotlight FlowmapLayers keep separate cluster state. Give
      // each overlay separate mutable node records, then reuse this copy for
      // later redraws of the same cluster-level result.
      copied = clusterLevels.map(function (level) {
        return Object.assign({}, level, {
          nodes: Array.isArray(level.nodes)
            ? level.nodes.map(function (node) {
              return Object.assign({}, node);
            })
            : level.nodes
        });
      });
      overlayClusterLevelsCache.set(clusterLevels, copied);
    }
    return copied;
  }

  function getActiveSelectedLocations(map, id, settings) {
    if (settings.clickToFilter) {
      const interactiveSelection = map._flowmapSelectedLocations &&
        map._flowmapSelectedLocations[id];
      if (interactiveSelection != null) {
        return normalizeLocationIds(interactiveSelection);
      }
    }
    return normalizeLocationIds(settings.selectedLocations);
  }

  function makeLayer(config, HTMLWidgets, map, customLocations, customFlows, customPickable, customClusterLevels) {
    const settings = config.settings || {};

    // Cache converted rows on the original config's data object (for the canonical id)
    const canonicalId = config._canonicalId || config.id;
    const canonical = map._flowmapsConfig && map._flowmapsConfig.find(function(c) { return c.id === canonicalId; });
    const dataTarget = canonical ? canonical.data : config.data;

    if (!dataTarget._locationsRows) {
      dataTarget._locationsRows = dataframeToRows(dataTarget.locations, HTMLWidgets);
    }
    if (!dataTarget._flowsRows) {
      dataTarget._flowsRows = dataframeToRows(dataTarget.flows, HTMLWidgets);
    }

    const locations = customLocations !== undefined ? customLocations : dataTarget._locationsRows;
    const flows = customFlows !== undefined ? customFlows : dataTarget._flowsRows;
    const isPickable = customPickable !== undefined ? customPickable : true;

    const layerProps = {
      id: config.id,
      data: {
        locations: locations,
        flows: flows,
        labelColumn: settings.locationLabelColumn || null,
        ...(customClusterLevels ? { clusterLevels: customClusterLevels } : {})
      },
      dataComparator: flowmapDataComparator,
      beforeId: config.beforeId || undefined,
      slot: config.slot || undefined,
      pickable: isPickable,
      visible: config.visibility !== "none",
      opacity: settings.opacity == null ? 1 : settings.opacity,
      blendingMode: settings.blendingMode || "normal",
      colorScheme: settings.colorScheme,
      darkMode: settings.darkMode,
      fadeAmount: settings.fadeAmount,
      highlightColor: settings.highlightColor,
      locationsEnabled: settings.locationsEnabled,
      locationTotalsEnabled: settings.locationTotalsEnabled,
      locationLabelsEnabled: flowmapLabelsVisible(map, settings),
      locationLabelProps: settings.locationLabelProps || undefined,
      flowLinesRenderingMode: settings.flowLinesRenderingMode,
      wrapLongitude: Boolean(settings.wrapLongitude),
      flowLineThicknessScale: settings.flowLineThicknessScale == null ? 1 : settings.flowLineThicknessScale,
      flowLineCurviness: settings.flowLineCurviness == null ? 1 : settings.flowLineCurviness,
      clusteringEnabled: settings.clusteringEnabled,
      clusteringAuto: settings.clusteringAuto,
      clusteringLevel: settings.clusteringLevel === null ? undefined : settings.clusteringLevel,
      fadeEnabled: settings.fadeEnabled,
      fadeOpacityEnabled: settings.fadeOpacityEnabled,
      adaptiveScalesEnabled: settings.adaptiveScalesEnabled,
      temporalScaleDomain: settings.temporalScaleDomain || "selected",
      maxTopFlowsDisplayNum: settings.maxTopFlowsDisplayNum,
      flowEndpointsInViewportMode: settings.flowEndpointsInViewportMode,
      scaleLock: settings._scaleLock || settings.scaleLock,
      _mapglScaleReset: settings._scaleResetToken || 0,
      _mapglLockedDomains: function () {
        return map._flowmapLockedDomains && map._flowmapLockedDomains[canonicalId];
      },
      onScaleChange: function (scaleState) {
        if (config.id === canonicalId) {
          // Remember automatically captured domains so a hidden and shown
          // layer keeps them. Fixed domains need no copy.
          const lock = settings.scaleLock;
          if (lock && lock.enabled && !lock.domains && scaleState &&
              scaleState.locked && hasScaleDomains(scaleState.domains)) {
            if (!map._flowmapLockedDomains) map._flowmapLockedDomains = {};
            if (!hasScaleDomains(map._flowmapLockedDomains[canonicalId])) {
              map._flowmapLockedDomains[canonicalId] = scaleState.domains;
            }
          }
          if (!map._flowmapScaleStates) map._flowmapScaleStates = {};
          if (!map._flowmapScaleStateKeys) map._flowmapScaleStateKeys = {};
          const key = JSON.stringify(scaleState || null);
          if (map._flowmapScaleStateKeys[canonicalId] !== key) {
            map._flowmapScaleStateKeys[canonicalId] = key;
            map._flowmapScaleStates[canonicalId] = scaleState;
            if (!map._flowmapLegendRefreshPending) {
              map._flowmapLegendRefreshPending = true;
              requestAnimationFrame(function () {
                map._flowmapLegendRefreshPending = false;
                refreshFlowmapLegendWidgets(map);
              });
            }
          }
        }
        if (config.id === canonicalId && scaleState && scaleState.domains) {
          if (!map._flowmapScaleDomains) {
            map._flowmapScaleDomains = {};
          }
          const domainsChanged = JSON.stringify(
            map._flowmapScaleDomains[canonicalId]
          ) !== JSON.stringify(scaleState.domains);
          map._flowmapScaleDomains[canonicalId] = scaleState.domains;
          if (domainsChanged && map._flowmapHoveredLocation &&
              map._flowmapHoveredLocation[canonicalId]) {
            if (!map._flowmapScaleRefreshPending) {
              map._flowmapScaleRefreshPending = {};
            }
            if (!map._flowmapScaleRefreshPending[canonicalId]) {
              map._flowmapScaleRefreshPending[canonicalId] = true;
              requestAnimationFrame(function () {
                map._flowmapScaleRefreshPending[canonicalId] = false;
                if (map._flowmapHoveredLocation[canonicalId]) {
                  redrawFlowmaps(map, map._flowmapHTMLWidgets);
                }
              });
            }
          }
        }
      },
      getLocationId: function (location) {
        return location.id;
      },
      getLocationLat: function (location) {
        return location.lat;
      },
      getLocationLon: function (location) {
        return location.lon;
      },
      getLocationName: function (location) {
        const value = settings.locationLabelColumn && location[settings.locationLabelColumn];
        return value === null || value === undefined || value === ""
          ? (location.name || location.id)
          : String(value);
      },
      getFlowOriginId: function (flow) {
        return flow.origin;
      },
      getFlowDestId: function (flow) {
        return flow.dest;
      },
      getFlowMagnitude: function (flow) {
        return flow.count;
      },
    };

    if (settings.timeColumn) {
      layerProps.getFlowTime = function (flow) {
        // 0 is a valid numeric time (for example hour 0).
        return flow.time != null && flow.time !== "" ? new Date(flow.time) : undefined;
      };
    }

    if (settings.selectedTimeRange) {
      const range = normalizeTimeRanges([settings.selectedTimeRange], config.id)[0];
      if (range) {
        layerProps.filter = {
          ...layerProps.filter,
          selectedTimeRange: range
        };
      }
    }

    if (settings.selectedTimeRanges) {
      layerProps.filter = {
        ...layerProps.filter,
        selectedTimeRange: null,
        selectedTimeRanges: normalizeTimeRanges(settings.selectedTimeRanges, config.id)
      };
    }

    const selectedLocs = getActiveSelectedLocations(map, canonicalId, settings);
    if (selectedLocs && selectedLocs.length > 0) {
      layerProps.filter = {
        ...layerProps.filter,
        selectedLocations: selectedLocs
      };
    }

    if (settings.locationFilterMode) {
      layerProps.filter = {
        ...layerProps.filter,
        locationFilterMode: settings.locationFilterMode
      };
    }

    // Only attach interactive handlers on the canonical (pickable) layer.
    // The originalConfig is the root config from _flowmapsConfig for closures.
    const originalConfig = (map._flowmapsConfig && map._flowmapsConfig.find(function(c) { return c.id === canonicalId; })) || config;

    const hoverToSpotlight = settings.hoverToSpotlight;
    const hasHoverHandler = (originalConfig.tooltip && originalConfig.tooltip.enabled) || hoverToSpotlight;
    const hasClickHandler = (originalConfig.popup && originalConfig.popup.enabled) || settings.clickToFilter;

    if (isPickable && hasHoverHandler) {
      layerProps.onHover = function (info) {
        if (originalConfig.tooltip && originalConfig.tooltip.enabled) {
          showInteractiveUI(map, originalConfig, info, "tooltip");
        }
        if (hoverToSpotlight) {
          handleHoverInteraction(map, originalConfig, info);
        }
      };
    }

    if (isPickable && hasClickHandler) {
      layerProps.onClick = function (info, event) {
        if (originalConfig.popup && originalConfig.popup.enabled) {
          showInteractiveUI(map, originalConfig, info, "popup");
        }
        if (settings.clickToFilter) {
          handleClickInteraction(map, originalConfig, info, event);
        }
      };
    }

    const layer = makeFlowmapLayer(layerProps);
    layer._mapglCanonicalId = canonicalId;
    return layer;
  }

  // FlowmapGL keeps automatically captured scale domains in layer state. Three
  // cases need help from mapgl: clearing fixed domains while locked (FlowmapGL
  // would keep the old ones), a capture from an empty selection (FlowmapGL
  // would keep `{}` and stay adaptive), and hide/show (a hidden layer is
  // removed, so its captured domains would be lost). `_mapglScaleReset`
  // changes when domains are cleared; `_mapglLockedDomains` returns the
  // domains captured for this flowmap, kept per map and flowmap ID.
  let mapglFlowmapLayerClass = null;
  function getFlowmapLayerClass() {
    if (mapglFlowmapLayerClass) return mapglFlowmapLayerClass;
    const Base = FlowmapGL.FlowmapLayer;
    class MapglFlowmapLayer extends Base {
      _getNextLockedScaleDomains(oldProps, props) {
        const lock = props.scaleLock;
        if (lock && lock.enabled && !lock.domains) {
          if (props._mapglScaleReset !== (oldProps && oldProps._mapglScaleReset)) {
            return undefined;
          }
          const cached = typeof props._mapglLockedDomains === "function"
            ? props._mapglLockedDomains()
            : undefined;
          if (hasScaleDomains(cached)) return cached;
          const next = super._getNextLockedScaleDomains(oldProps, props);
          return hasScaleDomains(next) ? next : undefined;
        }
        return super._getNextLockedScaleDomains(oldProps, props);
      }
    }
    MapglFlowmapLayer.layerName = "MapglFlowmapLayer";
    mapglFlowmapLayerClass = MapglFlowmapLayer;
    return mapglFlowmapLayerClass;
  }

  // An automatic capture is usable once it has a flow-magnitude domain; a
  // capture from an empty selection has none (or only location totals).
  function hasScaleDomains(domains) {
    return Boolean(domains && domains.flowMagnitude);
  }

  function makeFlowmapLayer(layerProps) {
    const FlowmapLayerClass = getFlowmapLayerClass();
    const layer = new FlowmapLayerClass(layerProps);
    layer._mapglOnHover = layerProps.onHover;
    layer._mapglOnClick = layerProps.onClick;
    return layer;
  }

  function pickFlowmapLocation(deckInstance, map, x, y, radius) {
    if (!deckInstance || typeof deckInstance.pickObject !== "function") {
      return null;
    }
    const layerIds = (map._mapglFlowmapLayers || [])
      .filter(function (layer) {
        // Spotlight overlays use suffixed IDs and are intentionally not
        // pickable. Restrict pointer picking to each canonical flowmap.
        return layer.id === layer._mapglCanonicalId;
      })
      .map(function (layer) {
        return layer.id + "-circles";
      });
    if (layerIds.length === 0) {
      return null;
    }
    return deckInstance.pickObject({ x: x, y: y, radius: radius, layerIds: layerIds });
  }

  function cloneFlowmapLayer(layer, props) {
    const cloneProps = Object.assign({}, props);

    if (Object.prototype.hasOwnProperty.call(layer, "_mapglOnHover")) {
      cloneProps.onHover = layer._mapglOnHover;
    }
    if (Object.prototype.hasOwnProperty.call(layer, "_mapglOnClick")) {
      cloneProps.onClick = layer._mapglOnClick;
    }

    const cloned = layer.clone(cloneProps);
    cloned._mapglOnHover = layer._mapglOnHover;
    cloned._mapglOnClick = layer._mapglOnClick;
    cloned._mapglCanonicalId = layer._mapglCanonicalId;
    return cloned;
  }

  function getLocationContext(map, flowmapId, locationId) {
    const sourceLayer = (map._mapglFlowmapLayers || []).find(function (layer) {
      return layer._mapglCanonicalId === flowmapId && layer.state;
    });
    // FlowmapGL 9.5.0 does not expose these provider/cluster accessors as a
    // public FlowmapLayer API. Keep this compatibility boundary in one place:
    // the spotlight overlay needs the canonical layer's cluster membership
    // and flow ID accessors.
    const provider = sourceLayer && sourceLayer.state.dataProvider;
    const accessors = sourceLayer && sourceLayer.state.accessors;
    if (!provider || !accessors) {
      return null;
    }
    const clusteringEnabled = sourceLayer.props && sourceLayer.props.clusteringEnabled !== false;
    const clusterIndex = clusteringEnabled && typeof provider.getClusterIndex === "function"
      ? provider.getClusterIndex()
      : null;
    const cluster = clusterIndex && clusterIndex.getClusterById(locationId);
    const providerState = provider.getFlowmapState && provider.getFlowmapState();
    const providerData = provider.getFlowmapData && provider.getFlowmapData();
    const selectors = provider.getSelectors && provider.getSelectors();
    const clusterLevels = clusteringEnabled && selectors && providerState && providerData
      ? selectors.getClusterLevels(providerState, providerData)
      : undefined;
    return {
      locationIds: cluster ? clusterIndex.expandCluster(cluster) : [locationId],
      clusterLevels: copyClusterLevelsForOverlay(clusterLevels),
      getFlowOriginId: accessors && accessors.getFlowOriginId,
      getFlowDestId: accessors && accessors.getFlowDestId
    };
  }

  function normalizeLocationIds(locationIds) {
    if (locationIds == null) {
      return [];
    }
    return Array.isArray(locationIds) ? locationIds : [locationIds];
  }

  function locationIdKey(locationId) {
    return locationId == null ? null : String(locationId);
  }

  function init(map, x, el, HTMLWidgets) {
    if (!x.flowmaps || x.flowmaps.length === 0) {
      return;
    }

    if (typeof FlowmapGL === "undefined" || !FlowmapGL.FlowmapLayer) {
      console.error("FlowmapGL is not loaded. Cannot add flowmap layers.");
      return;
    }

    installFlowmapAttributionRefresh(map);
    installFlowmapLabelZoomWatch(map);

    const interleaved = x.flowmaps.some(function (flowmap) {
      return Boolean(flowmap.beforeId || flowmap.slot);
    });

    var firstFlowmap = x.flowmaps[0];
    var settings = firstFlowmap.settings || {};

    const overlay = ensureOverlay(map, interleaved, el.id, settings);
    if (!overlay) {
      return;
    }

    // Initialize interaction state maps
    if (!map._flowmapSelectedLocations) {
      map._flowmapSelectedLocations = {};
    }
    if (!map._flowmapHoveredLocation) {
      map._flowmapHoveredLocation = {};
    }
    if (!map._flowmapHoverTimers) {
      map._flowmapHoverTimers = {};
    }
    map._flowmapsConfig = x.flowmaps;
    map._flowmapLegendsConfig = x.flowmapLegends || [];
    map._flowmapHTMLWidgets = HTMLWidgets;

    // A set_style() wipes the basemap (and, in interleaved mode, the deck
    // layers) so the flowmap must be rebuilt once the new style loads. The
    // persisted _flowmapsConfig carries the current settings — including any
    // slider-written selectedTimeRange — so redrawFlowmaps() restores the
    // flowmap and its temporal filter by construction. Installed once per map
    // and debounced because a single set_style() can emit style.load more than
    // once.
    if (!map._flowmapStyleReloadInstalled) {
      map._flowmapStyleReloadInstalled = true;
      var flowmapStyleReloadTimer = null;
      map.on("style.load", function () {
        if (!map._flowmapsConfig || map._flowmapsConfig.length === 0) {
          return;
        }
        if (flowmapStyleReloadTimer) {
          clearTimeout(flowmapStyleReloadTimer);
        }
        flowmapStyleReloadTimer = setTimeout(function () {
          flowmapStyleReloadTimer = null;
          if (!map._flowmapsConfig || map._flowmapsConfig.length === 0) {
            return;
          }
          redrawFlowmaps(map, map._flowmapHTMLWidgets);
          // Let listeners (e.g. a slider driving the temporal window) re-emit
          // their current state after the flowmap has been rebuilt.
          if (typeof map.fire === "function") {
            map.fire("mapgl:flowmap-reinit");
          }
        }, 50);
      });
    }

    x.flowmaps.forEach(function (config) {
      const id = config.id;
      const cSettings = config.settings || {};
      if (map._flowmapSelectedLocations[id] === undefined) {
        const initialLocs = cSettings.selectedLocations;
        map._flowmapSelectedLocations[id] = Array.isArray(initialLocs)
          ? [...initialLocs]
          : (initialLocs ? [initialLocs] : []);
      }
      if (map._flowmapHoveredLocation[id] === undefined) {
        map._flowmapHoveredLocation[id] = null;
      }
      if (map._flowmapHoverTimers[id] === undefined) {
        map._flowmapHoverTimers[id] = null;
      }
    });

    redrawFlowmaps(map, HTMLWidgets);
  }

  function redrawFlowmaps(map, HTMLWidgets) {
    if (!map._flowmapsConfig) return;
    if (map._deckgl && map._mapglFlowmapOverlayInterleaved === false) {
      const firstVisible = map._flowmapsConfig.find(function (config) {
        return config.visibility !== "none";
      });
      const canvasConfig = firstVisible || map._flowmapsConfig[0];
      applyStandaloneFlowmapCanvasSettings(map, (canvasConfig && canvasConfig.settings) || {});
    }
    const HTMLWidgetsInstance = HTMLWidgets || map._flowmapHTMLWidgets;
    const layers = [];

    map._flowmapsConfig.forEach(function (config) {
      const id = config.id;
      const settings = config.settings || {};
      const isVisible = config.visibility !== "none";

      if (!isVisible) {
        return;
      }

      const hoverToSpotlight = settings.hoverToSpotlight;
      const hovered = map._flowmapHoveredLocation[id];
      const locationContext = hoverToSpotlight && hovered
        ? getLocationContext(map, id, hovered.id)
        : null;
      if (hovered && !locationContext) {
        // Let the next pointer movement start the hover delay again after the
        // layer/provider has finished initializing.
        map._flowmapHoveredLocation[id] = null;
      }
      const hoverActive = Boolean(hoverToSpotlight && hovered && locationContext);

      if (!config.data._locationsRows) {
        config.data._locationsRows = dataframeToRows(config.data.locations, HTMLWidgetsInstance);
      }
      if (!config.data._flowsRows) {
        config.data._flowsRows = dataframeToRows(config.data.flows, HTMLWidgetsInstance);
      }

      let baseLocations = config.data._locationsRows;
      let baseFlows = config.data._flowsRows;

      if (hoverActive) {
        const hoveredLocationSet = new Set(
          locationContext.locationIds.map(locationIdKey)
        );
        const highlightFlows = baseFlows.filter(function (flow) {
          return hoveredLocationSet.has(
            locationIdKey(locationContext.getFlowOriginId(flow))
          ) || hoveredLocationSet.has(
            locationIdKey(locationContext.getFlowDestId(flow))
          );
        });
        const spotlightMode = settings.spotlightMode || "spotlight";
        const spotlightGray = spotlightMode === "grayscale";
        const contextColorScheme = spotlightMode === "brighten"
          ? settings.colorScheme
          : ["#404040", "#666666"];

        // Keep unrelated flows visible as dark gray context. FlowmapLayer's
        // composite opacity also affects its location circles, so preserve the
        // configured opacity and mute the context through its flow colors.
        const layer = makeLayer(config, HTMLWidgetsInstance, map, baseLocations, baseFlows);
        const baseLayer = cloneFlowmapLayer(layer, {
          // Keep the canonical Deck ID so it reuses the existing FlowmapLayer
          // state and data provider while only its style changes.
          id: id,
          opacity: settings.opacity == null ? 1.0 : settings.opacity,
          colorScheme: contextColorScheme,
          pickable: true  // Keep pickable so hover events pass through to handlers
        });
        layers.push(baseLayer);

        // Highlight overlay — use the same raw data and Flowmap.gl filtering,
        // with clustering preserved, so a selected cluster is spotlighted as
        // a whole and temporal filters continue to apply.
        const hlLayerSettings = Object.assign({}, settings, {
          opacity: settings.opacity == null ? 1.0 : settings.opacity,
          // Preserve any click selection on the spotlight subset so hovering
          // cannot reveal flows excluded by the active location filter.
          selectedLocations: getActiveSelectedLocations(map, id, settings),
          locationFilterMode: settings.locationFilterMode || "ALL",
          // Draw endpoint circles over the spotlight flows. Otherwise thick
          // highlighted lines can cover the hovered node and make it appear
          // to vanish while the orange hover ring remains visible.
          locationsEnabled: settings.locationsEnabled !== false,
          clickToFilter: false,
        });
        if (spotlightGray) {
          hlLayerSettings.colorScheme = ["#a0a0a0", "#e0e0e0"];
        }
        const scaleDomains = map._flowmapScaleDomains && map._flowmapScaleDomains[id];
        if (scaleDomains) {
          // The highlight layer contains only hovered flow(s). Reuse the full
          // layer's domains so its colors and widths remain consistent.
          hlLayerSettings._scaleLock = { enabled: true, domains: scaleDomains };
        }
        const highlightLayerConfig = {
          _canonicalId: id,
          id: id + "-highlight",
          data: config.data,
          settings: hlLayerSettings,
          visibility: config.visibility,
          beforeId: config.beforeId,
          slot: config.slot,
          tooltip: null,
          popup: null,
        };

        const highlightLayer = makeLayer(
          highlightLayerConfig,
          HTMLWidgetsInstance,
          map,
          baseLocations,
          highlightFlows,
          false,  // not pickable
          locationContext.clusterLevels
        );
        layers.push(highlightLayer);
      } else {
        const normalLayer = makeLayer(config, HTMLWidgetsInstance, map, baseLocations, baseFlows);
        layers.push(normalLayer);
      }
    });

    map._mapglFlowmapLayers = layers;
    const overlay = map._mapglFlowmapOverlay || map._deckgl;
    if (overlay) {
      overlay.setProps((map._flowmapLegendsConfig || []).length
        ? {layers: layers, widgets: flowmapLegendWidgets(map)}
        : {layers: layers});
    }

    // FlowmapBlue highlights the hovered location ID itself. Recreate
    // Flowmap.gl's location ring on the context layer after Deck has installed
    // the new layer instances; a cluster gets one ring around its aggregate
    // circle rather than rings on all member locations.
    map._flowmapsConfig.forEach(function (config) {
      const id = config.id;
      const hovered = map._flowmapHoveredLocation && map._flowmapHoveredLocation[id];
      if (!hovered || hovered.type !== "location") {
        return;
      }

      const location = hovered.location || hovered;
      const lon = Number(location.lon);
      const lat = Number(location.lat);
      const radius = Number(hovered.circleRadius);
      if (!Number.isFinite(lon) || !Number.isFinite(lat) || !Number.isFinite(radius)) {
        return;
      }

      requestAnimationFrame(function () {
        const activeHover = map._flowmapHoveredLocation && map._flowmapHoveredLocation[id];
        const contextLayer = (map._mapglFlowmapLayers || []).find(function (layer) {
          return layer.id === id;
        });
        if (!activeHover || String(activeHover.id) !== String(hovered.id) ||
            !contextLayer || !contextLayer.state || typeof contextLayer.setState !== "function") {
          return;
        }
        // FlowmapGL 9.5.0's location-ring state uses this internal shape.
        contextLayer.setState({
          highlightedObject: {
            type: "location",
            coords: [lon, lat],
            radius: radius
          }
        });
      });
    });
  }

  function handleHoverInteraction(map, config, info) {
    const id = config.id;
    const settings = config.settings || {};
    const hoveredObject = info && info.object;

    if (map._flowmapHoverTimers[id]) {
      clearTimeout(map._flowmapHoverTimers[id]);
      map._flowmapHoverTimers[id] = null;
    }

    if (hoveredObject && hoveredObject.type === "location") {
      const currentHovered = map._flowmapHoveredLocation[id];
      const isSame = currentHovered &&
        currentHovered.type === "location" &&
        String(currentHovered.id) === String(hoveredObject.id);

      if (!isSame) {
        const delay = settings.hoverHighlightDelay != null ? settings.hoverHighlightDelay : 500;
        if (delay > 0) {
          map._flowmapHoverTimers[id] = setTimeout(function () {
            map._flowmapHoveredLocation[id] = hoveredObject;
            map._flowmapHoverTimers[id] = null;
            redrawFlowmaps(map, map._flowmapHTMLWidgets);
          }, delay);
        } else {
          map._flowmapHoveredLocation[id] = hoveredObject;
          redrawFlowmaps(map, map._flowmapHTMLWidgets);
        }
      }
      return;
    }

    // FlowmapLayer highlights picked flows internally before calling onHover.
    // Clear that built-in highlight as well as our spotlight state so arrows
    // cannot appear spotlighted on their own.
    (map._mapglFlowmapLayers || []).forEach(function (layer) {
      if (layer.state && layer.state.highlightedObject &&
          typeof layer.setState === "function") {
        layer.setState({ highlightedObject: undefined });
      }
    });

    // Only location nodes trigger spotlight. Moving over a flow or empty map
    // cancels a pending node hover and clears any existing spotlight.
    if (map._flowmapHoveredLocation[id] !== null) {
      map._flowmapHoveredLocation[id] = null;
      redrawFlowmaps(map, map._flowmapHTMLWidgets);
    }
  }

  function handleClickInteraction(map, config, info, event) {
    const id = config.id;
    const clickedObject = info && info.object;
    if (!clickedObject) {
      return;
    }

    const objectType = clickedObject.type;  // 'location' or 'flow'

    if (objectType === "location") {
      const locId = clickedObject.id;
      const selected = map._flowmapSelectedLocations[id] || [];
      const locIdKey = locationIdKey(locId);
      const index = selected.findIndex(function (selectedId) {
        return locationIdKey(selectedId) === locIdKey;
      });
      let newSelected;
      if (index > -1) {
        // Deselect
        newSelected = selected.filter(function (selectedId) {
          return locationIdKey(selectedId) !== locIdKey;
        });
      } else if (
        hasShiftModifier(event) ||
        hasShiftModifier(info.event) ||
        map._flowmapShiftClickPending
      ) {
        // Shift-click adds another location to the selection.
        newSelected = selected.concat([locId]);
      } else {
        // A regular click selects only this location.
        newSelected = [locId];
      }
      map._flowmapSelectedLocations[id] = newSelected;
      map._flowmapShiftClickPending = false;
      // Clear hover highlight when selection changes
      if (map._flowmapHoverTimers[id]) {
        clearTimeout(map._flowmapHoverTimers[id]);
        map._flowmapHoverTimers[id] = null;
      }
      map._flowmapHoveredLocation[id] = null;
      redrawFlowmaps(map, map._flowmapHTMLWidgets);
    }
  }

  function hasShiftModifier(event) {
    if (!event || typeof event !== "object") {
      return false;
    }
    if (event.shiftKey ||
        (event.getModifierState && event.getModifierState("Shift"))) {
      return true;
    }
    return event.srcEvent && event.srcEvent !== event
      ? hasShiftModifier(event.srcEvent)
      : false;
  }

  function hasLayer(map, id) {
    // First check canonical config store; spotlight overlays use suffixed IDs.
    if (map && map._flowmapsConfig) {
      return map._flowmapsConfig.some(function (c) { return c.id === id; });
    }
    return Boolean(
      map &&
        map._mapglFlowmapLayers &&
        map._mapglFlowmapLayers.some(function (layer) {
          return layer.id === id;
        }),
    );
  }

  function getVisibility(map, id) {
    if (!map._flowmapsConfig) return undefined;
    const config = map._flowmapsConfig.find(function (c) {
      return c.id === id;
    });
    return config ? (config.visibility === "none" ? "none" : "visible") : undefined;
  }

  function setVisibility(map, id, visibility) {
    if (!map._flowmapsConfig) {
      return false;
    }
    let found = false;
    map._flowmapsConfig.forEach(function (config) {
      if (config.id === id) {
        config.visibility = visibility;
        if (visibility === "none") {
          hideFlowmapTooltip(map, id);
        }
        found = true;
      }
    });
    if (found) {
      redrawFlowmaps(map, map._flowmapHTMLWidgets);
      return true;
    }
    return false;
  }

  function setFilter(map, id, filter) {
    if (!map._flowmapsConfig) {
      return false;
    }
    let found = false;
    map._flowmapsConfig.forEach(function (config) {
      if (config.id === id) {
        if (!config.settings) {
          config.settings = {};
        }
        Object.assign(config.settings, filter);
        if (Object.prototype.hasOwnProperty.call(filter, "selectedTimeRanges")) {
          delete config.settings.selectedTimeRange;
        } else if (Object.prototype.hasOwnProperty.call(filter, "selectedTimeRange")) {
          delete config.settings.selectedTimeRanges;
        }

        if (Object.prototype.hasOwnProperty.call(filter, "selectedLocations")) {
          config.settings.selectedLocations = normalizeLocationIds(filter.selectedLocations);
          map._flowmapSelectedLocations[id] = normalizeLocationIds(filter.selectedLocations);
        }

        found = true;
      }
    });
    if (found) {
      redrawFlowmaps(map, map._flowmapHTMLWidgets);
      return true;
    }
    return false;
  }

  // R checks ranges, but the browser decides how strings without a zone map
  // to local time. Drop ranges that are invalid or reversed here and say so.
  function normalizeTimeRanges(ranges, id) {
    if (!Array.isArray(ranges)) {
      return null;
    }

    const out = [];
    ranges.forEach(function (range) {
      if (!Array.isArray(range) || range.length !== 2) return;
      const start = new Date(range[0]);
      const end = new Date(range[1]);
      if (isNaN(start.getTime()) || isNaN(end.getTime()) ||
          start.getTime() >= end.getTime()) {
        console.warn("mapgl flowmap '" + id + "': ignoring time range [" +
          range[0] + ", " + range[1] + "] because this browser reads it as " +
          "invalid or with its start not before its end.");
        return;
      }
      out.push([start, end]);
    });
    return out;
  }

  // Flowmaps on one map share one Deck canvas. Non-accumulating rendering sets
  // that canvas's clear effect and CSS blend, which depend on dark mode, so all
  // flowmaps must then agree on both (add_flowmap() checks this in R).
  function flowmapCanvasConflict(map, config, update) {
    const changesMode = Object.prototype.hasOwnProperty.call(update, "blendingMode");
    const changesDark = Object.prototype.hasOwnProperty.call(update, "darkMode");
    if (!changesMode && !changesDark) return null;
    const others = (map._flowmapsConfig || []).filter(function (c) {
      return c !== config;
    });
    if (!others.length) return null;
    const next = Object.assign({}, config.settings, update);
    const nextMode = next.blendingMode || "normal";
    const clash = others.some(function (c) {
      const s = c.settings || {};
      const mode = s.blendingMode || "normal";
      if (mode !== nextMode) return true;
      return nextMode === "non-accumulating" &&
        Boolean(s.darkMode) !== Boolean(next.darkMode);
    });
    return clash
      ? "flowmaps on one map must share the overlap mode, and the dark mode when " +
        "non-accumulating; blendingMode/darkMode were not changed."
      : null;
  }

  function locationsHaveColumn(locations, column) {
    if (!locations) return false;
    if (Array.isArray(locations)) {
      return locations.length > 0 &&
        Object.prototype.hasOwnProperty.call(locations[0], column);
    }
    return Object.prototype.hasOwnProperty.call(locations, column);
  }

  function setSettings(map, id, settings) {
    if (!map._flowmapsConfig) {
      return false;
    }
    let found = false;
    map._flowmapsConfig.forEach(function (config) {
      if (config.id === id) {
        if (!config.settings) {
          config.settings = {};
        }
        const update = Object.assign({}, settings);
        // R exposes the lock state and its domains as separate settings;
        // FlowmapGL takes one scaleLock object. Changing one keeps the other.
        if (typeof update.scaleLock === "boolean" ||
            Object.prototype.hasOwnProperty.call(update, "scaleDomains")) {
          const lock = Object.assign(
            {enabled: false, domains: null},
            config.settings.scaleLock
          );
          if (typeof update.scaleLock === "boolean") {
            lock.enabled = update.scaleLock;
          }
          if (Object.prototype.hasOwnProperty.call(update, "scaleDomains")) {
            lock.domains = update.scaleDomains || null;
            if (!lock.domains) {
              // FlowmapGL keeps its last locked domains while the lock stays
              // on. The token makes the next installed layer recapture, even
              // when other redraws happen before Deck installs it.
              update._scaleResetToken = (config.settings._scaleResetToken || 0) + 1;
            }
          }
          // A new lock, an unlock or new domains start a new capture.
          if (map._flowmapLockedDomains) {
            delete map._flowmapLockedDomains[id];
          }
          update.scaleLock = lock;
          delete update.scaleDomains;
        }
        const conflict = flowmapCanvasConflict(map, config, update);
        if (conflict) {
          console.warn("mapgl flowmap '" + id + "': " + conflict);
          delete update.blendingMode;
          delete update.darkMode;
        }
        if (update.locationLabelColumn &&
            !locationsHaveColumn(config.data && config.data.locations,
                                 update.locationLabelColumn)) {
          console.warn("mapgl flowmap '" + id + "': locations have no column '" +
            update.locationLabelColumn + "'; labels use the name column.");
        }
        Object.assign(config.settings, update);
        if (settings.hoverToSpotlight === false) {
          if (map._flowmapHoverTimers && map._flowmapHoverTimers[id]) {
            clearTimeout(map._flowmapHoverTimers[id]);
            map._flowmapHoverTimers[id] = null;
          }
          if (map._flowmapHoveredLocation) {
            map._flowmapHoveredLocation[id] = null;
          }
        }
        found = true;
      }
    });
    if (found) {
      redrawFlowmaps(map, map._flowmapHTMLWidgets);
      return true;
    }
    return false;
  }

  return {
    init: init,
    hasLayer: hasLayer,
    getVisibility: getVisibility,
    setVisibility: setVisibility,
    setFilter: setFilter,
    setSettings: setSettings,
  };
})();
