#' FlowMapGL color scheme names
#'
#' Returns the FlowMapGL 9.5.0 preset color scheme names supported by
#' [add_flowmap()]. These names are case-sensitive.
#'
#' @details
#' The bundled FlowMapGL presets are:
#' `r flowmap_color_schemes_markdown()`.
#'
#' @return A character vector of FlowMapGL preset names.
#' @export
#'
#' @examples
#' flowmap_color_schemes()
flowmap_color_schemes <- function() {
  flowmap_color_scheme_registry()
}



#' Adds a FlowmapGL layer for visualizing origin-destination flows between
#' point locations.
#'
#' @param map A map object created by [mapboxgl()] or [maplibre()].
#' @param id A unique layer ID.
#' @param locations A data frame or `sf` point object with location data.
#'   Data frames must include `id`, `lat`, and `lon` columns. `sf` point
#'   objects must include `id`; coordinates are transformed to EPSG:4326 and
#'   serialized as `lon`/`lat`.
#' @param flows A data frame with `origin`, `dest`, and `count` columns.
#' @param flow_color_scheme FlowMapGL preset color scheme name, a character
#'   vector of at least two CSS colors, or a `mapgl_continuous_scale` object
#'   created by [interpolate_palette()]. Preset names are case-sensitive; use
#'   [flowmap_color_schemes()] to list them.
#' @param flow_opacity Layer opacity between 0 and 1.
#' @param flow_dark_mode Logical (`TRUE` or `FALSE`), or `"auto"`; whether to use FlowMapGL dark-mode
#'   colors. If `"auto"`, the mode is dynamically detected based on the map style.
#' @param flow_blend Logical (`TRUE` or `FALSE`), `"auto"`, or a character string specifying a CSS
#'   mix-blend-mode.
#'
#'   Valid modes are: `"normal"`, `"multiply"`, `"screen"`, `"overlay"`, `"darken"`,
#'   `"lighten"`, `"color-dodge"`, `"color-burn"`, `"hard-light"`, `"soft-light"`,
#'   `"difference"`, `"exclusion"`, `"hue"`, `"saturation"`, `"color"`, and `"luminosity"`.
#'
#'   **Recommendations**:
#'   * On **dark basemaps**: `"screen"` looks best, creating a glowing additive effect where flows overlap.
#'   * On **light basemaps**: `"multiply"` or `"darken"` looks best, increasing contrast against the light background.
#'
#'   If `"auto"`, automatically chooses `"screen"` for dark styles and `"multiply"` for light styles.
#'   If `before_id` or `slot` is specified (interleaved mode), `"auto"` quietly disables blending (`FALSE`)
#'   without throwing a warning. If `TRUE`, defaults to `"screen"` when `flow_dark_mode` is `TRUE`,
#'   and `"multiply"` when `FALSE`. If `FALSE`, no blending is applied. Note: CSS blending requires
#'   a standalone canvas overlay and is ignored when `before_id` or `slot` is specified.
#' @param flow_overlap How overlapping flow lines combine on the GPU.
#'   `"accumulate"` (the default, and the previous behavior) lets each
#'   overlapping line darken or brighten the result further.
#'   `"non-accumulating"` draws overlaps at a single line's intensity. This is
#'   separate from `flow_blend`, which blends the whole flow canvas with the
#'   basemap through CSS. On standalone overlays, `"non-accumulating"` needs a
#'   matching CSS blend, so it replaces `flow_blend` (with a warning if
#'   `flow_blend` was set explicitly). Flowmaps on one map share a canvas, so
#'   they must all use the same `flow_overlap`; non-accumulating flowmaps must
#'   also share `flow_dark_mode`, and none of them can use `before_id` or
#'   `slot` when there are several.
#' @param flow_fade_amount Controls how much lower-magnitude flows fade compared to higher ones. Range: 0-100.
#' @param flow_highlight_color Color used for FlowmapGL's hover highlight.
#'   When `flow_hover_to_spotlight = TRUE`, hovering spotlights locations and
#'   clusters; hover highlights on flows are suppressed.
#' @param flow_locations_enabled Whether to show location circles.
#' @param flow_location_totals_enabled Whether to show incoming/outgoing totals as concentric circles at each location.
#' @param flow_location_labels_enabled Whether to show text labels at locations.
#' @param flow_location_label_props Optional named list styling the location
#'   labels. Supported fields: `size`, `color`, `font_family`,
#'   `outline_color`, `outline_width`, `background`, `background_color`,
#'   `background_padding` (4 numbers), `collision_enabled`, `max_width`,
#'   `word_break`, `line_height`, `size_scale`, `text_anchor`
#'   (`"start"`, `"middle"`, `"end"`), `alignment_baseline` (`"top"`,
#'   `"center"`, `"bottom"`), `angle`, and `pixel_offset`
#'   (2 numbers). The equivalent deck.gl TextLayer names (`getSize`,
#'   `getColor`, `fontFamily`, `getBackgroundColor`, `collisionEnabled`, ...)
#'   are also accepted. Colors accept hex strings (`"#rgb"`, `"#rrggbb"`,
#'   `"#rrggbbaa"`), R color names such as `"white"`, CSS `rgb()`/`rgba()`
#'   strings with comma-separated 0-255 channels and an optional alpha
#'   (`"rgba(255, 0, 0, 0.5)"` or `50%`), or 3/4-element RGB(A) byte vectors
#'   (0-255).
#'   JavaScript callbacks, such as a custom `getText`, are not supported; use
#'   `flow_location_label_column` to change the label text.
#' @param flow_location_labels_min_zoom Optional zoom level below which location
#'   labels are hidden. Useful when labels crowd each other in a wide view, for
#'   example on a phone: the labels appear once the map is zoomed in this far.
#'   `NULL` (the default) shows labels at every zoom. Only applies when
#'   `flow_location_labels_enabled = TRUE`.
#' @param flow_lines_rendering_mode Controls how flow lines are rendered: `"straight"`, `"animated-straight"`, or `"curved"`.
#' @param flow_wrap_longitude If `TRUE`, flat-map flows crossing the
#'   antimeridian take the shorter route. Defaults to `FALSE` to preserve
#'   previous rendering; globe flows follow great circles regardless.
#' @param flow_line_thickness_scale Multiplier for flow line thickness.
#' @param flow_line_curviness Multiplier for flow line curviness (only used when `flow_lines_rendering_mode` is `"curved"`).
#' @param flow_clustering_enabled Whether to cluster nearby locations when zoomed out.
#' @param flow_clustering_auto Whether to automatically adjust clustering level based on zoom.
#' @param flow_clustering_level Fixed clustering zoom level. Only used when `flow_clustering_auto` is `FALSE`.
#' @param flow_fade_enabled Whether to apply color fading to lower-magnitude flows.
#' @param flow_fade_opacity_enabled Whether to also fade opacity for lower-magnitude flows.
#' @param flow_adaptive_scales_enabled Whether to adapt flow thickness and
#'   color scales to the current viewport. This controls the spatial scale
#'   domain while panning and zooming.
#' @param flow_temporal_scale_domain For temporal flowmaps, whether flow
#'   thickness and color scales use only the currently selected time range
#'   (`"selected"`) or all flow data across the full time extent (`"all"`).
#' @param flow_max_top_flows_display_num Maximum number of flows to display.
#' @param flow_endpoints_in_viewport_mode Controls when a flow is considered visible based on endpoint locations: `"any"` or `"both"`.
#' @param flow_time_column Optional column name in `flows` for time data.
#' @param flow_selected_time_range Optional initial time filter. Supply one
#'   range as a two-element vector, or several separate ranges as a list of
#'   two-element vectors, for example
#'   `list(as.Date(c("2026-11-09", "2026-11-10")), as.Date(c("2026-11-14", "2026-11-15")))`.
#'   Each range includes its start and excludes its end, so selecting one
#'   whole day needs that day and the next day. Ranges may be `Date`,
#'   `POSIXct`, ISO 8601 strings (`"2026-11-09"`, `"2026-11-09T08:00:00Z"`),
#'   or whole numbers. Numbers are compared with numeric flow times in the
#'   same units; with `Date`, `POSIXct` or string flow times, they are
#'   milliseconds since 1970-01-01 UTC. The browser stores times as whole
#'   milliseconds, so numeric flow times and ranges must be whole numbers.
#'   The browser reads a date alone, or a date-time with `Z` or an offset, as
#'   an absolute time, and a date-time without either in the viewer's local
#'   time, as it does for string times in `flows`; both ends of a range must
#'   be of the same kind. Requires `flow_time_column`. Several
#'   ranges use a mapgl patch to the bundled FlowmapGL; upstream FlowmapGL
#'   supports one range.
#' @param flow_selected_locations Optional vector of location IDs to select.
#' @param flow_location_filter_mode Optional location filter mode: `"ALL"` (the default,
#'   flows touching any selected location), `"INCOMING"`, `"OUTGOING"`, or
#'   `"BETWEEN"` (flows with both endpoints selected).
#' @param tooltip Hover tooltip content. Use `FALSE`/`NULL` to disable,
#'   `TRUE` for the default, a column name, a `{brace}` template, a
#'   `concat()`/`number_format()` expression, or a named `list(location = ,
#'   flow = )` to set different content for hovered locations vs flows.
#'   Available fields are, for locations: `name`, `id`, `lat`, `lon`,
#'   `incoming`, `outgoing`, `internal` (plus any `locations` columns); for
#'   flows: `count`, `origin_id`, `origin_name`, `dest_id`, `dest_name` (plus
#'   any `flows` columns). Extra `flows` columns are available when the hovered
#'   flow corresponds to exactly one row of `flows`; a flow summed from several
#'   rows (a clustered flow, or a pair repeated across time steps) carries only
#'   the built-in fields.
#' @param popup Click popup content. Same forms as `tooltip`; defaults to
#'   `FALSE` (disabled).
#' @param tooltip_style Tooltip appearance. A preset string (`"light"`,
#'   `"dark"`, or `"auto"`) or a [tooltip_style()] object (colors, border,
#'   radius, font, padding, shadow, and `position = "floating"`/`"anchored"`).
#'   Defaults to a light/dark preset matching `flow_dark_mode`.
#' @param popup_style Popup appearance; same forms as `tooltip_style`.
#' @param flow_click_to_filter Whether clicking a location filters flows using
#'   `flow_location_filter_mode`. Clicking an unselected location selects only
#'   it; clicking a selected location deselects it. Shift-click adds or removes
#'   locations. Defaults to `TRUE`.
#' @param flow_hover_to_spotlight Whether hovering over a location spotlights
#'   its connected flows after a 500 ms delay. Defaults to `TRUE`.
#' @param flow_spotlight_mode Appearance of flows while a location is
#'   spotlighted: `"spotlight"` dims unrelated flows in gray, `"grayscale"`
#'   renders all flows in gray and emphasizes connected flows, and `"brighten"`
#'   keeps all flows in their original colors and emphasizes connected flows.
#'   Defaults to `"spotlight"`.
#' @param visibility Whether the layer is initially `"visible"` or `"none"`.
#' @param before_id Optional map layer ID to render before.
#' @param slot Optional Mapbox Standard slot.
#' @param flow_scale_lock Whether to lock the flow-thickness and
#'   location-circle scales so they stop rescaling as the view, time filter or
#'   location filter changes. `NULL` (the default) locks only when
#'   `flow_scale_domains` is supplied. `TRUE` without `flow_scale_domains`
#'   freezes the scales at their values when the map first draws. `FALSE` with
#'   `flow_scale_domains` keeps the domains ready: [add_flowmap_legend()]'s
#'   lock button, or `set_flowmap_settings(..., "scaleLock", TRUE)`, then
#'   locks to them.
#' @param flow_scale_domains Optional fixed scale limits. A named list with
#'   `flow_magnitude` (flow-thickness scale) and/or `location_totals`
#'   (location-circle scale), each a numeric `c(min, max)`. While locked, only
#'   the scales named here are fixed; a scale left out keeps rescaling.
#' @param flow_location_label_column Optional column in `locations` to use
#'   for location labels instead of `name`. Rows with a missing or empty value
#'   fall back to `name`, then `id`. Tooltips and popups keep using `name`;
#'   clusters are named after the label column.
#' @param flow_projection `"map"` (the default) draws flows on the flat map.
#'   `"globe"` is experimental: it draws flows with deck.gl's GlobeView and
#'   needs a map created with `projection = "globe"`. It cannot be combined
#'   with `before_id` or `slot`. Check the alignment with the basemap visually
#'   before you rely on it.
#'
#' @return The modified map object with the flowmap layer added.
#'
#' @details
#' Mapbox and MapLibre layer paint arguments such as `fill_color`,
#' `circle_color`, and `line_color` require a scalar CSS color or a style
#' expression. Use `interpolate_palette(...)$expression` for data-driven layer
#' color ramps. FlowMapGL's `flow_color_scheme` accepts a preset name such as
#' `"Teal"`, a plain color ramp such as `c("red", "white", "blue")`, or an
#' `interpolate_palette(...)` scale object.
#'
#' Flow scale domains have separate spatial and temporal controls.
#' `flow_adaptive_scales_enabled = TRUE` rescales flow thickness and color for
#' the current viewport; `FALSE` keeps the scale tied to the broader map extent.
#' For temporal flowmaps, `flow_temporal_scale_domain = "selected"` rescales
#' within the selected time-control interval, while `"all"` keeps the scale
#' comparable across the full time extent. A scale lock (`flow_scale_lock`,
#' `flow_scale_domains`) takes precedence over both for every locked scale:
#' with fixed domains, only the scales named in `flow_scale_domains` are
#' locked.
#' @export
#'
#' @examples
#' # Create a flowmap centered on Montréal using the bundled datasets
#' maplibre(
#'   style = carto_style("dark-matter"),
#'   center = c(-73.58, 45.50),
#'   zoom = 11,
#'   projection = "mercator"
#' ) |>
#'   add_flowmap(
#'     id = "bixi-rides",
#'     locations = bixi_locations,
#'     flows = bixi_flows,
#'     flow_time_column = "time",
#'     flow_color_scheme = "Teal",
#'     flow_dark_mode = TRUE
#'   )
#'
#' # To animate the flows over time, pair the flowmap with a window-mode
#' # slider that targets the same layer id; see [add_slider_control()].
add_flowmap <- function(
  map,
  id,
  locations,
  flows,
  flow_color_scheme = "Teal",
  flow_opacity = 1,
  flow_dark_mode = "auto",
  flow_blend = "auto",
  flow_fade_amount = 50,
  flow_highlight_color = "#ff9b29",
  flow_locations_enabled = TRUE,
  flow_location_totals_enabled = TRUE,
  flow_location_labels_enabled = FALSE,
  flow_location_labels_min_zoom = NULL,
  flow_lines_rendering_mode = c("straight", "animated-straight", "curved"),
  flow_line_thickness_scale = 1,
  flow_line_curviness = 1,
  flow_clustering_enabled = TRUE,
  flow_clustering_auto = TRUE,
  flow_clustering_level = NULL,
  flow_fade_enabled = TRUE,
  flow_fade_opacity_enabled = FALSE,
  flow_adaptive_scales_enabled = TRUE,
  flow_temporal_scale_domain = c("selected", "all"),
  flow_max_top_flows_display_num = 5000,
  flow_endpoints_in_viewport_mode = c("any", "both"),
  flow_time_column = NULL,
  flow_selected_time_range = NULL,
  flow_selected_locations = NULL,
  flow_location_filter_mode = c("ALL", "INCOMING", "OUTGOING", "BETWEEN"),
  tooltip = TRUE,
  popup = FALSE,
  tooltip_style = NULL,
  popup_style = NULL,
  flow_click_to_filter = TRUE,
  flow_hover_to_spotlight = TRUE,
  flow_spotlight_mode = c("spotlight", "grayscale", "brighten"),
  visibility = c("visible", "none"),
  before_id = NULL,
  slot = NULL,
  flow_overlap = c("accumulate", "non-accumulating"),
  flow_location_label_props = NULL,
  flow_wrap_longitude = FALSE,
  flow_scale_lock = NULL,
  flow_scale_domains = NULL,
  flow_location_label_column = NULL,
  flow_projection = c("map", "globe")
) {
  if (!inherits(map, "mapboxgl") && !inherits(map, "maplibregl")) {
    rlang::abort("`map` must be created by `mapboxgl()` or `maplibre()`.")
  }

  if (!is.character(id) || length(id) != 1 || is.na(id) || !nzchar(id)) {
    rlang::abort("`id` must be a non-empty character string.")
  }

  visibility <- match.arg(visibility)
  flow_lines_rendering_mode <- match.arg(flow_lines_rendering_mode)
  flow_blending_mode <- flowmap_overlap_to_blending_mode(
    match.arg(flow_overlap)
  )
  flow_projection <- match.arg(flow_projection)
  flow_temporal_scale_domain <- match.arg(flow_temporal_scale_domain)
  flow_endpoints_in_viewport_mode <- match.arg(flow_endpoints_in_viewport_mode)
  flow_location_filter_mode <- match.arg(flow_location_filter_mode)
  flow_spotlight_mode <- match.arg(flow_spotlight_mode)

  flowmap_validate_logical(flow_click_to_filter, "flow_click_to_filter")
  flowmap_validate_logical(flow_hover_to_spotlight, "flow_hover_to_spotlight")

  if (
    !is.numeric(flow_opacity) ||
      length(flow_opacity) != 1 ||
      is.na(flow_opacity) ||
      flow_opacity < 0 ||
      flow_opacity > 1
  ) {
    rlang::abort("`flow_opacity` must be a number between 0 and 1.")
  }

  # Determine dark mode if "auto"
  if (identical(flow_dark_mode, "auto")) {
    flow_dark_mode <- is_dark_style(map$x$style)
  }

  flow_dark_mode <- flowmap_validate_dark_mode(flow_dark_mode)

  # Default the tooltip/popup style to a light/dark preset matching the
  # flowmap's dark mode (preserves the themed look); the user can override with
  # a preset string or a tooltip_style()/popup_style() object that also carries
  # the floating/anchored position.
  tooltip_style_spec <- mapgl_normalize_tooltip_style(
    tooltip_style %||% (if (flow_dark_mode) "dark" else "light"),
    dark_mode = flow_dark_mode,
    arg = "tooltip_style"
  )
  popup_style_spec <- mapgl_normalize_tooltip_style(
    popup_style %||% (if (flow_dark_mode) "dark" else "light"),
    dark_mode = flow_dark_mode,
    arg = "popup_style"
  )

  # Normalize interaction content (per object type)
  tooltip_config <- flowmap_normalize_interaction(
    tooltip,
    default_enabled = TRUE,
    behavior = "tooltip",
    locations_df = locations,
    flows_df = flows
  )

  popup_config <- flowmap_normalize_interaction(
    popup,
    default_enabled = FALSE,
    behavior = "popup",
    locations_df = locations,
    flows_df = flows
  )

  use_interleaved <- !is.null(before_id) || !is.null(slot)
  if (
    identical(flow_blending_mode, "non-accumulating") &&
      !use_interleaved && !identical(flow_blend, "auto")
  ) {
    rlang::warn(
      "`flow_blend` is overridden while standalone `flow_overlap = 'non-accumulating'` is active because the canvas requires compatible CSS blending."
    )
  }

  # Resolve blend mode if "auto"
  if (identical(flow_blend, "auto")) {
    if (use_interleaved) {
      flow_blend <- FALSE
    } else {
      flow_blend <- if (flow_dark_mode) "screen" else "multiply"
    }
  } else if (isTRUE(flow_blend)) {
    # If explicitly TRUE, we still resolve to the best blend mode
    flow_blend <- if (flow_dark_mode) "screen" else "multiply"
  }

  if (use_interleaved && (!is.logical(flow_blend) || flow_blend)) {
    rlang::warn(
      "`flow_blend` is ignored when `before_id` or `slot` is specified. CSS blending requires a separate canvas overlay, which is not supported in interleaved mode."
    )
  }

  if (is.logical(flow_blend)) {
    if (length(flow_blend) != 1 || is.na(flow_blend)) {
      rlang::abort("`flow_blend` must be `TRUE` or `FALSE`.")
    }
  } else if (is.character(flow_blend)) {
    if (
      length(flow_blend) != 1 ||
        is.na(flow_blend) ||
        !nzchar(trimws(flow_blend))
    ) {
      rlang::abort("`flow_blend` must be a valid CSS blend mode name.")
    }
    valid_modes <- c(
      "normal",
      "multiply",
      "screen",
      "overlay",
      "darken",
      "lighten",
      "color-dodge",
      "color-burn",
      "hard-light",
      "soft-light",
      "difference",
      "exclusion",
      "hue",
      "saturation",
      "color",
      "luminosity"
    )
    if (!flow_blend %in% valid_modes) {
      rlang::abort(paste0(
        "`flow_blend` must be one of the valid CSS mix-blend-mode values: ",
        paste(paste0("\"", valid_modes, "\""), collapse = ", ")
      ))
    }
  } else {
    rlang::abort(
      "`flow_blend` must be a logical (`TRUE` or `FALSE`) or a valid CSS blend mode string."
    )
  }

  flowmap_validate_logical(flow_locations_enabled, "flow_locations_enabled")
  flowmap_validate_logical(
    flow_location_totals_enabled,
    "flow_location_totals_enabled"
  )
  flowmap_validate_logical(
    flow_location_labels_enabled,
    "flow_location_labels_enabled"
  )
  flowmap_validate_logical(flow_wrap_longitude, "flow_wrap_longitude")
  flow_scale_domains <- flowmap_normalize_scale_domains(flow_scale_domains)
  if (is.null(flow_scale_lock)) {
    flow_scale_lock <- !is.null(flow_scale_domains)
  }
  flowmap_validate_logical(flow_scale_lock, "flow_scale_lock")
  flow_time_selection <- flowmap_normalize_time_selection(
    flow_selected_time_range, "flow_selected_time_range",
    numeric_times = flowmap_has_numeric_times(flows, flow_time_column)
  )
  if (!is.null(flow_selected_time_range) && is.null(flow_time_column)) {
    rlang::abort("`flow_selected_time_range` requires `flow_time_column`.")
  }
  flow_location_label_column <- flowmap_validate_optional_string(
    flow_location_label_column, "flow_location_label_column"
  )
  if (length(map$x$flowmaps) > 0L) {
    projections <- vapply(map$x$flowmaps, function(x) {
      x$settings$flowProjection %||% "map"
    }, character(1))
    if (any(projections != flow_projection)) {
      rlang::abort("A single map cannot mix flat and globe FlowmapGL views.")
    }
  }
  flowmap_check_shared_canvas(
    map$x$flowmaps,
    list(
      blendingMode = flow_blending_mode,
      darkMode = flow_dark_mode,
      interleaved = !is.null(before_id) || !is.null(slot)
    )
  )
  if (identical(flow_projection, "globe")) {
    if (!identical(map$x$projection, "globe")) {
      rlang::abort("`flow_projection = 'globe'` requires a map with `projection = 'globe'`.")
    }
    if (!is.null(before_id) || !is.null(slot)) {
      rlang::abort("`flow_projection = 'globe'` cannot be combined with `before_id` or `slot`.")
    }
  }
  flow_location_label_props <- flowmap_normalize_location_label_props(
    flow_location_label_props
  )
  flowmap_validate_nullable_numeric_scalar(
    flow_location_labels_min_zoom,
    "flow_location_labels_min_zoom"
  )
  flowmap_validate_logical(flow_clustering_enabled, "flow_clustering_enabled")
  flowmap_validate_logical(flow_clustering_auto, "flow_clustering_auto")
  flowmap_validate_logical(flow_fade_enabled, "flow_fade_enabled")
  flowmap_validate_logical(
    flow_fade_opacity_enabled,
    "flow_fade_opacity_enabled"
  )
  flowmap_validate_logical(
    flow_adaptive_scales_enabled,
    "flow_adaptive_scales_enabled"
  )
  if (
    !is.character(flow_highlight_color) ||
      length(flow_highlight_color) != 1 ||
      is.na(flow_highlight_color)
  ) {
    rlang::abort("`flow_highlight_color` must be a single string.")
  }

  if (
    !is.numeric(flow_fade_amount) ||
      length(flow_fade_amount) != 1 ||
      is.na(flow_fade_amount) ||
      flow_fade_amount < 0 ||
      flow_fade_amount > 100
  ) {
    rlang::abort("`flow_fade_amount` must be a number between 0 and 100.")
  }

  if (
    !is.numeric(flow_max_top_flows_display_num) ||
      length(flow_max_top_flows_display_num) != 1 ||
      is.na(flow_max_top_flows_display_num) ||
      flow_max_top_flows_display_num <= 0
  ) {
    rlang::abort("`flow_max_top_flows_display_num` must be a positive number.")
  }

  if (
    !is.numeric(flow_line_thickness_scale) ||
      length(flow_line_thickness_scale) != 1 ||
      is.na(flow_line_thickness_scale)
  ) {
    rlang::abort("`flow_line_thickness_scale` must be a number.")
  }

  if (
    !is.numeric(flow_line_curviness) ||
      length(flow_line_curviness) != 1 ||
      is.na(flow_line_curviness)
  ) {
    rlang::abort("`flow_line_curviness` must be a number.")
  }

  if (!is.null(flow_clustering_level)) {
    if (
      !is.numeric(flow_clustering_level) ||
        length(flow_clustering_level) != 1 ||
        is.na(flow_clustering_level)
    ) {
      rlang::abort("`flow_clustering_level` must be a number or NULL.")
    }
  }

  if (!is.null(flow_selected_locations)) {
    flow_selected_locations <- I(as.character(flow_selected_locations))
  }

  flow_color_scheme <- flowmap_normalize_color_scheme(flow_color_scheme)
  before_id <- flowmap_validate_optional_string(before_id, "before_id")
  slot <- flowmap_validate_optional_string(slot, "slot")

  locations <- flowmap_locations_to_df(locations)
  if (!is.null(flow_location_label_column) &&
      !flow_location_label_column %in% names(locations)) {
    rlang::abort("`flow_location_label_column` must name a column in `locations`.")
  }
  flows <- flowmap_flows_to_df(flows, time_column = flow_time_column)
  flowmap_validate_ids(locations, flows)

  flowmap_config <- list(
    id = id,
    data = list(
      locations = locations,
      flows = flows
    ),
    settings = list(
      colorScheme = flow_color_scheme,
      darkMode = flow_dark_mode,
      opacity = flow_opacity,
      flowBlend = flow_blend,
      blendingMode = flow_blending_mode,
      fadeAmount = flow_fade_amount,
      highlightColor = flow_highlight_color,
      locationsEnabled = flow_locations_enabled,
      locationTotalsEnabled = flow_location_totals_enabled,
      locationLabelsEnabled = flow_location_labels_enabled,
      locationLabelProps = flow_location_label_props,
      locationLabelsMinZoom = flow_location_labels_min_zoom,
      flowLinesRenderingMode = flow_lines_rendering_mode,
      wrapLongitude = flow_wrap_longitude,
      scaleLock = list(enabled = flow_scale_lock, domains = flow_scale_domains),
      selectedTimeRanges = flow_time_selection$selectedTimeRanges,
      locationLabelColumn = flow_location_label_column,
      flowProjection = flow_projection,
      flowLineThicknessScale = flow_line_thickness_scale,
      flowLineCurviness = flow_line_curviness,
      clusteringEnabled = flow_clustering_enabled,
      clusteringAuto = flow_clustering_auto,
      clusteringLevel = flow_clustering_level,
      fadeEnabled = flow_fade_enabled,
      fadeOpacityEnabled = flow_fade_opacity_enabled,
      adaptiveScalesEnabled = flow_adaptive_scales_enabled,
      temporalScaleDomain = flow_temporal_scale_domain,
      maxTopFlowsDisplayNum = flow_max_top_flows_display_num,
      flowEndpointsInViewportMode = flow_endpoints_in_viewport_mode,
      timeColumn = flow_time_column,
      selectedTimeRange = flow_time_selection$selectedTimeRange,
      selectedLocations = flow_selected_locations,
      locationFilterMode = flow_location_filter_mode,
      clickToFilter = flow_click_to_filter,
      hoverToSpotlight = flow_hover_to_spotlight,
      spotlightMode = flow_spotlight_mode
    ),
    visibility = visibility,
    beforeId = before_id,
    slot = slot
  )

  if (isTRUE(tooltip_config$enabled)) {
    tooltip_config$style <- tooltip_style_spec
    flowmap_config$tooltip <- tooltip_config
  }

  if (isTRUE(popup_config$enabled)) {
    popup_config$style <- popup_style_spec
    flowmap_config$popup <- popup_config
  }

  if (is.null(map$x$flowmaps)) {
    map$x$flowmaps <- list()
  }

  map <- attach_flowmap_dependencies(map)

  map$x$flowmaps <- c(map$x$flowmaps, list(flowmap_config))
  mapgl_record_flowmap_order(
    map,
    flowmap_index = length(map$x$flowmaps),
    # Globe and non-accumulating flows need the standalone canvas, so later
    # layers must not move them into interleaved mode.
    pending = is.null(before_id) && (is.logical(flow_blend) && !flow_blend) &&
      identical(flow_projection, "map") &&
      identical(flow_blending_mode, "normal")
  )
}

#' Update flowmap filter
#'
#' Updates the filter state of a flowmap layer, including selected locations
#' and time range.
#'
#' @param proxy A map proxy object created by [mapboxgl_proxy()] or
#'   [maplibre_proxy()], or a map object created by [mapboxgl()] or
#'   [maplibre()].
#' @param id The ID of the flowmap layer to update.
#' @param selected_locations Optional vector of location IDs to select.
#' @param location_filter_mode Optional location filter mode: `"ALL"`, `"INCOMING"`, `"OUTGOING"`, or `"BETWEEN"`.
#' @param selected_time_range Optional time filter: one two-element range, or
#'   a list of ranges, in the forms accepted by `flow_selected_time_range` in
#'   [add_flowmap()]. Use `list()` to clear the time filter. `NULL` (the
#'   default) leaves the current time filter unchanged. On a map object, the
#'   layer must have a `flow_time_column`, and number ranges that look like
#'   seconds give the same warning as in [add_flowmap()].
#'
#' @return The modified map proxy or map object.
#' @export
set_flowmap_filter <- function(
  proxy,
  id,
  selected_locations = NULL,
  location_filter_mode = NULL,
  selected_time_range = NULL
) {
  if (!is.character(id) || length(id) != 1 || is.na(id) || !nzchar(id)) {
    rlang::abort("`id` must be a non-empty character string.")
  }

  filter <- list()
  if (!is.null(selected_locations)) {
    if (!is.character(selected_locations) || anyNA(selected_locations)) {
      rlang::abort(
        "`selected_locations` must be a character vector (or `NULL`)."
      )
    }
    filter$selectedLocations <- I(selected_locations)
  }
  if (!is.null(location_filter_mode)) {
    filter$locationFilterMode <- flowmap_validate_choice(
      location_filter_mode,
      "location_filter_mode",
      c("ALL", "INCOMING", "OUTGOING", "BETWEEN")
    )
  }
  if (!is.null(selected_time_range)) {
    # Map objects carry their data, so check them like add_flowmap() does.
    # Shiny proxies have no data in R; the browser applies the filter.
    numeric_times <- NA
    for (layer in proxy$x$flowmaps) {
      if (!identical(layer$id, id)) next
      if (is.null(layer$settings$timeColumn)) {
        rlang::abort(paste0(
          "`selected_time_range` requires flowmap `", id,
          "` to have a `flow_time_column`."
        ))
      }
      numeric_times <- is.numeric(layer$data$flows$time)
    }
    selection <- flowmap_normalize_time_selection(
      selected_time_range, "selected_time_range", numeric_times = numeric_times
    )
    # Send exactly one of the two keys so the browser replaces the other.
    if (!is.null(selection$selectedTimeRange)) {
      filter$selectedTimeRange <- selection$selectedTimeRange
    } else {
      filter$selectedTimeRanges <- selection$selectedTimeRanges
    }
  }

  if (length(filter) == 0) {
    return(proxy)
  }

  flowmap_invoke_method(proxy, "set_flowmap_filter", id = id, filter = filter)
}

#' Update a flowmap setting
#'
#' Updates one setting of a flowmap layer.
#'
#' @param map A map object created by [mapboxgl()] or [maplibre()], or a proxy
#'   object created by [mapboxgl_proxy()] or [maplibre_proxy()].
#' @param id The ID of the flowmap layer to update.
#' @param name The setting name to update. Supported canonical FlowMapGL
#'   setting names are `opacity`, `colorScheme`, `darkMode`, `fadeAmount`,
#'   `highlightColor`, `locationsEnabled`, `locationTotalsEnabled`,
#'   `locationLabelsEnabled`, `locationLabelsMinZoom`, `locationLabelProps`,
#'   `locationLabelColumn`, `scaleLock`, `scaleDomains`, `blendingMode`,
#'   `wrapLongitude`, `flowLinesRenderingMode`,
#'   `flowLineThicknessScale`, `flowLineCurviness`, `clusteringEnabled`,
#'   `clusteringAuto`, `clusteringLevel`, `fadeEnabled`,
#'   `fadeOpacityEnabled`, `adaptiveScalesEnabled`, `temporalScaleDomain`,
#'   `maxTopFlowsDisplayNum`, `flowEndpointsInViewportMode`, `clickToFilter`,
#'   `hoverToSpotlight`, and `spotlightMode`. Equivalent snake-case aliases
#'   such as `color_scheme`, `temporal_scale_domain`,
#'   `max_top_flows_display_num`, `flow_endpoints_in_viewport_mode`,
#'   `location_label_props`, `location_label_column`, `scale_lock`,
#'   `scale_domains`, `blending_mode` (or `overlap`), `wrap_longitude`,
#'   `click_to_filter`, `hover_to_spotlight`, and `spotlight_mode` are accepted
#'   and normalized internally.
#'   Filter state (`selectedTimeRange`, `selectedLocations`, and
#'   `locationFilterMode`) must be updated with [set_flowmap_filter()].
#' @param value The setting value.
#'
#' @return The modified map object.
#'
#' @details
#' `colorScheme` accepts the same values as `flow_color_scheme` in
#' [add_flowmap()]: a FlowMapGL preset name, a character vector of at least two
#' CSS colors, or a `mapgl_continuous_scale` object from
#' [interpolate_palette()]. `opacity` must be between 0 and 1. `fadeAmount`
#' must be between 0 and 100. `maxTopFlowsDisplayNum` must be positive.
#' `clusteringLevel` must be numeric or `NULL`. `flowLinesRenderingMode` must
#' be `"straight"`, `"animated-straight"`, or `"curved"`.
#' `temporalScaleDomain` must be `"selected"` or `"all"`.
#' `flowEndpointsInViewportMode` must be `"any"` or `"both"`.
#' `spotlightMode` must be `"spotlight"`, `"grayscale"`, or `"brighten"`.
#' `overlap` (canonical name `blendingMode`) takes the values of
#' `flow_overlap` in [add_flowmap()]: `"accumulate"` or `"non-accumulating"`
#' (`"normal"` is accepted for `"accumulate"`). It is separate from the CSS
#' `flow_blend`, which cannot be changed after the map is created. On standalone overlays, changing it also changes the
#' canvas clear effect and CSS blend. `wrapLongitude` must be logical.
#' `locationLabelProps` follows `flow_location_label_props`, and `NULL` resets
#' it. `locationLabelColumn` must name a column in the flowmap's `locations`
#' (checked when `map` is a map object), and `NULL` resets labels to `name`.
#' `scaleLock` must be `TRUE` or `FALSE` and keeps any configured domains;
#' `scaleDomains` follows `flow_scale_domains` and does not change whether the
#' scale is locked. `NULL` clears the domains; a locked scale then freezes at
#' its current values.
#' Boolean settings must be scalar `TRUE` or `FALSE`.
#' @export
set_flowmap_settings <- function(map, id, name, value) {
  setting <- flowmap_normalize_setting(name, value)
  if (identical(setting$name, "locationLabelColumn") && !is.null(setting$value)) {
    flowmap_check_label_column(map, id, setting$value)
  }
  if (setting$name %in% c("blendingMode", "darkMode") && length(map$x$flowmaps) > 1L) {
    target <- Filter(function(layer) identical(layer$id, id), map$x$flowmaps)
    if (length(target)) {
      layer <- target[[1L]]
      next_settings <- layer$settings
      next_settings[setting$name] <- list(setting$value)
      flowmap_check_shared_canvas(
        Filter(function(other) !identical(other$id, id), map$x$flowmaps),
        list(
          blendingMode = next_settings$blendingMode %||% "normal",
          darkMode = isTRUE(next_settings$darkMode),
          interleaved = !is.null(layer$beforeId) || !is.null(layer$slot)
        )
      )
    }
  }
  settings <- stats::setNames(list(setting$value), setting$name)

  flowmap_invoke_method(
    map,
    "set_flowmap_settings",
    id = id,
    settings = settings
  )
}

flowmap_invoke_method <- function(map, type, ...) {
  args <- list(...)
  if (any(inherits(map, "mapboxgl_proxy"), inherits(map, "maplibre_proxy"))) {
    if (
      inherits(map, "mapboxgl_compare_proxy") ||
        inherits(map, "maplibre_compare_proxy")
    ) {
      proxy_class <- if (inherits(map, "mapboxgl_compare_proxy")) {
        "mapboxgl-compare-proxy"
      } else {
        "maplibre-compare-proxy"
      }
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = c(list(type = type, map = map$map_side), args)
        )
      )
    } else {
      proxy_class <- if (inherits(map, "mapboxgl_proxy")) {
        "mapboxgl-proxy"
      } else {
        "maplibre-proxy"
      }
      map$session$sendCustomMessage(
        proxy_class,
        list(
          id = map$id,
          message = c(list(type = type), args)
        )
      )
    }
  } else {
    # Handle non-proxy case by updating map$x
    # This ensures that if called on a map object, the settings are applied on first render
    if (!is.null(map$x$flowmaps)) {
      id <- args$id
      for (i in seq_along(map$x$flowmaps)) {
        if (map$x$flowmaps[[i]]$id == id) {
          if (type == "set_flowmap_filter") {
            # Merge filter into settings (JS init will pick it up)
            if (!is.null(args$filter[["selectedTimeRange", exact = TRUE]])) {
              map$x$flowmaps[[i]]$settings$selectedTimeRange <- args$filter[["selectedTimeRange", exact = TRUE]]
              map$x$flowmaps[[i]]$settings$selectedTimeRanges <- NULL
            }
            if (!is.null(args$filter[["selectedTimeRanges", exact = TRUE]])) {
              map$x$flowmaps[[i]]$settings$selectedTimeRanges <- args$filter[["selectedTimeRanges", exact = TRUE]]
              map$x$flowmaps[[i]]$settings$selectedTimeRange <- NULL
            }
            if (!is.null(args$filter$selectedLocations)) {
              map$x$flowmaps[[
                i
              ]]$settings$selectedLocations <- args$filter$selectedLocations
            }
            if (!is.null(args$filter$locationFilterMode)) {
              map$x$flowmaps[[
                i
              ]]$settings$locationFilterMode <- args$filter$locationFilterMode
            }
          } else if (type == "set_flowmap_settings") {
            # Merge settings. The lock state and its domains are separate R
            # settings but share FlowmapGL's single `scaleLock` object.
            for (s in names(args$settings)) {
              if (s %in% c("scaleLock", "scaleDomains")) {
                lock <- map$x$flowmaps[[i]]$settings$scaleLock %||%
                  list(enabled = FALSE, domains = NULL)
                if (identical(s, "scaleLock")) {
                  lock["enabled"] <- args$settings[s]
                } else {
                  lock["domains"] <- list(args$settings[[s]])
                }
                map$x$flowmaps[[i]]$settings$scaleLock <- lock
              } else {
                map$x$flowmaps[[i]]$settings[s] <- args$settings[s]
              }
            }
          }
        }
      }
    }
  }
  return(map)
}

flowmap_validate_logical <- function(value, arg) {
  if (!is.logical(value) || length(value) != 1 || is.na(value)) {
    rlang::abort(paste0("`", arg, "` must be TRUE or FALSE."))
  }
}

flowmap_setting_name_map <- c(
  opacity = "opacity",
  colorScheme = "colorScheme",
  color_scheme = "colorScheme",
  darkMode = "darkMode",
  dark_mode = "darkMode",
  fadeAmount = "fadeAmount",
  fade_amount = "fadeAmount",
  highlightColor = "highlightColor",
  highlight_color = "highlightColor",
  locationsEnabled = "locationsEnabled",
  locations_enabled = "locationsEnabled",
  locationTotalsEnabled = "locationTotalsEnabled",
  location_totals_enabled = "locationTotalsEnabled",
  locationLabelsEnabled = "locationLabelsEnabled",
  location_labels_enabled = "locationLabelsEnabled",
  locationLabelProps = "locationLabelProps",
  location_label_props = "locationLabelProps",
  locationLabelColumn = "locationLabelColumn",
  location_label_column = "locationLabelColumn",
  scaleLock = "scaleLock",
  scale_lock = "scaleLock",
  scaleDomains = "scaleDomains",
  scale_domains = "scaleDomains",
  blendingMode = "blendingMode",
  blending_mode = "blendingMode",
  overlap = "blendingMode",
  wrapLongitude = "wrapLongitude",
  wrap_longitude = "wrapLongitude",
  locationLabelsMinZoom = "locationLabelsMinZoom",
  location_labels_min_zoom = "locationLabelsMinZoom",
  flowLinesRenderingMode = "flowLinesRenderingMode",
  flow_lines_rendering_mode = "flowLinesRenderingMode",
  flowLineThicknessScale = "flowLineThicknessScale",
  flow_line_thickness_scale = "flowLineThicknessScale",
  flowLineCurviness = "flowLineCurviness",
  flow_line_curviness = "flowLineCurviness",
  clusteringEnabled = "clusteringEnabled",
  clustering_enabled = "clusteringEnabled",
  clusteringAuto = "clusteringAuto",
  clustering_auto = "clusteringAuto",
  clusteringLevel = "clusteringLevel",
  clustering_level = "clusteringLevel",
  fadeEnabled = "fadeEnabled",
  fade_enabled = "fadeEnabled",
  fadeOpacityEnabled = "fadeOpacityEnabled",
  fade_opacity_enabled = "fadeOpacityEnabled",
  adaptiveScalesEnabled = "adaptiveScalesEnabled",
  adaptive_scales_enabled = "adaptiveScalesEnabled",
  temporalScaleDomain = "temporalScaleDomain",
  temporal_scale_domain = "temporalScaleDomain",
  maxTopFlowsDisplayNum = "maxTopFlowsDisplayNum",
  max_top_flows_display_num = "maxTopFlowsDisplayNum",
  flowEndpointsInViewportMode = "flowEndpointsInViewportMode",
  flow_endpoints_in_viewport_mode = "flowEndpointsInViewportMode",
  clickToFilter = "clickToFilter",
  click_to_filter = "clickToFilter",
  hoverToSpotlight = "hoverToSpotlight",
  hover_to_spotlight = "hoverToSpotlight",
  spotlightMode = "spotlightMode",
  spotlight_mode = "spotlightMode"
)

flowmap_filter_setting_names <- c(
  "selectedTimeRange",
  "selected_time_range",
  "selectedTimeRanges",
  "selected_time_ranges",
  "selectedLocations",
  "selected_locations",
  "locationFilterMode",
  "location_filter_mode"
)

flowmap_supported_setting_names <- function() {
  unique(unname(flowmap_setting_name_map))
}

flowmap_normalize_setting <- function(name, value) {
  if (
    !is.character(name) ||
      length(name) != 1 ||
      is.na(name) ||
      !nzchar(trimws(name))
  ) {
    rlang::abort("`name` must be a non-empty character string.")
  }

  if (name %in% flowmap_filter_setting_names) {
    rlang::abort(
      paste0(
        "`",
        name,
        "` is flowmap filter state. Use `set_flowmap_filter()` instead."
      )
    )
  }

  normalized_name <- unname(flowmap_setting_name_map[name])
  if (is.na(normalized_name)) {
    supported <- paste0("`", flowmap_supported_setting_names(), "`")
    rlang::abort(paste0(
      "`name` must be a supported FlowMapGL setting. Supported names are ",
      paste(supported, collapse = ", "),
      "."
    ))
  }

  list(
    name = normalized_name,
    value = flowmap_validate_setting_value(normalized_name, value)
  )
}

flowmap_validate_setting_value <- function(name, value) {
  switch(
    name,
    opacity = flowmap_validate_numeric_range(
      value,
      "value",
      min = 0,
      max = 1
    ),
    colorScheme = flowmap_normalize_color_scheme(value, arg = "value"),
    darkMode = flowmap_validate_logical_setting(value),
    fadeAmount = flowmap_validate_numeric_range(
      value,
      "value",
      min = 0,
      max = 100
    ),
    highlightColor = flowmap_validate_single_string(value, "value"),
    locationsEnabled = flowmap_validate_logical_setting(value),
    locationTotalsEnabled = flowmap_validate_logical_setting(value),
    locationLabelsEnabled = flowmap_validate_logical_setting(value),
    locationLabelProps = flowmap_normalize_location_label_props(value, arg = "value"),
    blendingMode = flowmap_overlap_to_blending_mode(flowmap_validate_choice(
      value, "value", c("accumulate", "normal", "non-accumulating")
    )),
    wrapLongitude = flowmap_validate_logical_setting(value),
    scaleLock = flowmap_validate_logical_setting(value),
    scaleDomains = flowmap_normalize_scale_domains(value, arg = "value"),
    locationLabelColumn = flowmap_validate_optional_string(value, "value"),
    locationLabelsMinZoom = flowmap_validate_nullable_numeric_scalar(
      value,
      "value"
    ),
    flowLinesRenderingMode = flowmap_validate_choice(
      value,
      "value",
      c("straight", "animated-straight", "curved")
    ),
    flowLineThicknessScale = flowmap_validate_numeric_scalar(value, "value"),
    flowLineCurviness = flowmap_validate_numeric_scalar(value, "value"),
    clusteringEnabled = flowmap_validate_logical_setting(value),
    clusteringAuto = flowmap_validate_logical_setting(value),
    clusteringLevel = flowmap_validate_nullable_numeric_scalar(value, "value"),
    fadeEnabled = flowmap_validate_logical_setting(value),
    fadeOpacityEnabled = flowmap_validate_logical_setting(value),
    adaptiveScalesEnabled = flowmap_validate_logical_setting(value),
    temporalScaleDomain = flowmap_validate_choice(
      value,
      "value",
      c("selected", "all")
    ),
    maxTopFlowsDisplayNum = flowmap_validate_positive_numeric_scalar(
      value,
      "value"
    ),
    flowEndpointsInViewportMode = flowmap_validate_choice(
      value,
      "value",
      c("any", "both")
    ),
    clickToFilter = flowmap_validate_logical_setting(value),
    hoverToSpotlight = flowmap_validate_logical_setting(value),
    spotlightMode = flowmap_validate_choice(
      value,
      "value",
      c("spotlight", "grayscale", "brighten")
    )
  )
}

# Scale domains use snake_case names in R and FlowmapGL's camelCase names in
# the browser.
flowmap_scale_domain_names <- c(
  flow_magnitude = "flowMagnitude",
  location_totals = "locationTotals"
)

flowmap_normalize_scale_domains <- function(value, arg = "flow_scale_domains") {
  if (is.null(value)) return(NULL)
  keys <- names(value)
  if (!is.list(value) || is.data.frame(value) || !length(value) ||
      is.null(keys) || anyNA(keys) || anyDuplicated(keys) ||
      any(!keys %in% names(flowmap_scale_domain_names))) {
    rlang::abort(paste0(
      "`", arg, "` must be a named list with `flow_magnitude` and/or `location_totals`."
    ))
  }
  for (key in keys) {
    v <- value[[key]]
    if (!is.numeric(v) || length(v) != 2L || any(!is.finite(v)) || v[1L] > v[2L]) {
      rlang::abort(paste0(
        "`", arg, "$", key, "` must be two finite numbers ordered `c(min, max)`."
      ))
    }
    value[[key]] <- as.numeric(v)
  }
  names(value) <- unname(flowmap_scale_domain_names[keys])
  value
}

# All flowmaps on a map share one Deck canvas (or, if any uses `before_id` or
# `slot`, one interleaved overlay). Non-accumulating rendering sets that
# canvas's clear effect and CSS blend from its dark mode and needs the
# standalone canvas, so it cannot be mixed with other overlap modes, dark
# modes, or interleaved flowmaps on the same map.
flowmap_check_shared_canvas <- function(existing, new) {
  layers <- c(
    lapply(existing, function(layer) list(
      blendingMode = layer$settings$blendingMode %||% "normal",
      darkMode = isTRUE(layer$settings$darkMode),
      interleaved = !is.null(layer$beforeId) || !is.null(layer$slot)
    )),
    list(new)
  )
  if (length(layers) < 2L) return(invisible(TRUE))
  modes <- vapply(layers, function(x) x$blendingMode, character(1))
  if (length(unique(modes)) > 1L) {
    rlang::abort(paste0(
      "Flowmaps on one map share a canvas, so they must use the same ",
      "`flow_overlap`."
    ))
  }
  if (identical(modes[[1L]], "non-accumulating")) {
    dark <- vapply(layers, function(x) isTRUE(x$darkMode), logical(1))
    if (length(unique(dark)) > 1L) {
      rlang::abort(paste0(
        "Non-accumulating flowmaps on one map share a canvas, so they must ",
        "use the same `flow_dark_mode`."
      ))
    }
    if (any(vapply(layers, function(x) isTRUE(x$interleaved), logical(1)))) {
      rlang::abort(paste0(
        "Non-accumulating flowmaps need the standalone canvas, so no flowmap ",
        "on the same map can use `before_id` or `slot`."
      ))
    }
  }
  invisible(TRUE)
}

flowmap_overlap_to_blending_mode <- function(value) {
  if (identical(value, "non-accumulating")) "non-accumulating" else "normal"
}

# A label column can only be checked when the locations are in `map`; Shiny
# proxies are checked in the browser, which falls back to `name`.
flowmap_check_label_column <- function(map, id, column) {
  for (layer in map$x$flowmaps) {
    if (identical(layer$id, id) &&
        !column %in% names(layer$data$locations)) {
      rlang::abort(paste0(
        "`value` must name a column in the `locations` of flowmap `", id, "`."
      ))
    }
  }
  invisible(TRUE)
}

# Parse the ISO 8601 forms accepted for time ranges into seconds since the
# epoch, only to check that a range is ordered. Times without a zone are
# compared as UTC; both ends of a range normally share a zone. Returns NA for
# anything else, including formats the browser would read differently.
flowmap_parse_iso_time <- function(x) {
  # A zone needs a time: browsers reject "2026-11-09Z" or "2026-11-09+02:00".
  pattern <- paste0(
    "^(\\d{4}-\\d{2}-\\d{2})",
    "(?:[T ]([01]\\d|2[0-3]):([0-5]\\d)(?::([0-5]\\d(?:\\.\\d+)?))?",
    "(Z|[+-](?:[01]\\d|2[0-3]):?[0-5]\\d)?)?$"
  )
  parts <- regmatches(x, regexec(pattern, x, perl = TRUE))
  vapply(parts, function(p) {
    if (!length(p)) return(NA_real_)
    hour <- if (nzchar(p[3L])) p[3L] else "00"
    minute <- if (nzchar(p[4L])) p[4L] else "00"
    seconds <- if (nzchar(p[5L])) p[5L] else "00"
    time <- as.POSIXct(
      paste0(p[2L], " ", hour, ":", minute, ":", seconds),
      format = "%Y-%m-%d %H:%M:%OS", tz = "UTC"
    )
    value <- as.numeric(time)
    # strptime normalizes some impossible dates, such as 2026-02-30.
    if (is.na(value) || format(time, "%Y-%m-%d") != p[2L]) return(NA_real_)
    zone <- p[6L]
    if (nzchar(zone) && zone != "Z") {
      digits <- gsub("[^0-9]", "", zone)
      offset <- as.numeric(substr(digits, 1L, 2L)) * 3600 +
        as.numeric(substr(digits, 3L, 4L)) * 60
      value <- value - (if (startsWith(zone, "-")) -offset else offset)
    }
    value
  }, numeric(1))
}

# TRUE for ISO date-times without `Z` or an offset, which browsers read in
# the viewer's local time. Dates alone are read as UTC.
flowmap_is_local_time <- function(x) {
  grepl("[T ]\\d{2}:\\d{2}", x) & !grepl("(Z|[+-]\\d{2}:?\\d{2})$", x)
}

# Browser dates are whole milliseconds within +/- 8.64e15 ms of the epoch.
flowmap_check_js_milliseconds <- function(x, arg) {
  x <- x[is.finite(x)]
  if (any(x != round(x))) {
    rlang::abort(paste0(
      "`", arg, "` numbers must be whole: the browser stores times as whole ",
      "milliseconds, so fractions would be dropped."
    ))
  }
  if (any(abs(x) > 8.64e15)) {
    rlang::abort(paste0(
      "`", arg, "` numbers must lie within +/- 8.64e15, the browser's date range."
    ))
  }
  invisible(TRUE)
}

# ISO 8601 UTC strings with exact milliseconds when any value has a fraction
# (format("%OS3") can truncate 0.25 to 0.249), and whole seconds otherwise.
flowmap_format_utc_time <- function(seconds) {
  ms <- round(seconds * 1000)
  whole <- floor(ms / 1000)
  base <- format(
    as.POSIXct(whole, origin = "1970-01-01", tz = "UTC"),
    "%Y-%m-%dT%H:%M:%S", tz = "UTC"
  )
  out <- if (any(ms %% 1000 != 0, na.rm = TRUE)) {
    paste0(base, ".", sprintf("%03d", as.integer(ms - whole * 1000)), "Z")
  } else {
    paste0(base, "Z")
  }
  out[is.na(seconds)] <- NA_character_
  out
}

# Flow times reach the browser as JavaScript dates. POSIXct with fractional
# seconds is sent as exact millisecond strings (the widget's JSON would round
# them to whole seconds); numbers must be whole milliseconds.
flowmap_normalize_flow_times <- function(time, time_column) {
  arg <- paste0("flows$", time_column)
  if (inherits(time, "POSIXt")) {
    seconds <- as.numeric(as.POSIXct(time))
    if (any(seconds %% 1 != 0, na.rm = TRUE)) {
      return(flowmap_format_utc_time(seconds))
    }
  } else if (is.numeric(time) && !inherits(time, "Date")) {
    flowmap_check_js_milliseconds(time, arg)
  }
  time
}

# Validate one time range and return it in the form sent to the browser.
flowmap_normalize_time_range <- function(range, arg, numeric_times = NA) {
  if (length(range) != 2L || anyNA(range) ||
      !(is.character(range) || is.numeric(range) ||
        inherits(range, "Date") || inherits(range, "POSIXt"))) {
    rlang::abort(paste0(
      "`", arg, "` must be two elements (start and end): non-missing `Date`, ",
      "`POSIXct`, ISO 8601 string, or numeric (milliseconds) values."
    ))
  }
  if (!is.character(range) && any(!is.finite(as.numeric(range)))) {
    rlang::abort(paste0("`", arg, "` must contain finite times."))
  }
  if (inherits(range, "Date")) {
    out <- format(range, "%Y-%m-%d")
    ordered <- as.numeric(range)
  } else if (inherits(range, "POSIXt")) {
    ordered <- as.numeric(as.POSIXct(range))
    out <- flowmap_format_utc_time(ordered)
  } else if (is.character(range)) {
    out <- range
    ordered <- flowmap_parse_iso_time(range)
    if (anyNA(ordered)) {
      rlang::abort(paste0(
        "`", arg, "` strings must be ISO 8601 dates or date-times, such as ",
        "\"2026-11-09\" or \"2026-11-09T08:00:00Z\"."
      ))
    }
    # Browsers read a date alone, or a date-time with `Z` or an offset, as an
    # absolute time, but a date-time without a zone as the viewer's local
    # time. R cannot know that local time, so both ends must be of one kind.
    local <- flowmap_is_local_time(range)
    if (local[[1L]] != local[[2L]]) {
      rlang::abort(paste0(
        "`", arg, "` mixes a local date-time (no `Z` or offset) with a date or ",
        "a date-time that has a zone. Use the same kind for both ends."
      ))
    }
  } else {
    out <- as.numeric(range)
    ordered <- out
    flowmap_check_js_milliseconds(ordered, arg)
    # Against Date, POSIXct or string flow times, JavaScript compares numbers
    # as milliseconds. Values below 1e11 ms fall before March 1973 and are
    # most likely seconds. Numeric flow times may use any shared unit.
    if (identical(numeric_times, FALSE) && all(abs(ordered) < 1e11)) {
      rlang::warn(paste0(
        "`", arg, "` numbers are read as milliseconds since 1970-01-01 UTC; ",
        "these values look like seconds. Multiply by 1000 or use `POSIXct`."
      ))
    }
  }
  if (ordered[1L] >= ordered[2L]) {
    rlang::abort(paste0("`", arg, "` must have its start before its end."))
  }
  unname(out)
}

# TRUE/FALSE when the flow time column is known, NA otherwise.
flowmap_has_numeric_times <- function(flows, time_column) {
  if (is.null(time_column) || !is.data.frame(flows) ||
      !time_column %in% names(flows)) {
    return(NA)
  }
  is.numeric(flows[[time_column]])
}

# One time-range argument accepts one range or a list of ranges. One range
# keeps FlowmapGL's `selectedTimeRange`; a list uses mapgl's patched
# `selectedTimeRanges`. `list()` clears the time filter.
flowmap_normalize_time_selection <- function(value, arg, numeric_times = NA) {
  if (is.null(value)) {
    return(list(selectedTimeRange = NULL, selectedTimeRanges = NULL))
  }
  if (is.data.frame(value)) {
    rlang::abort(paste0(
      "`", arg, "` must be a two-element vector or a list of them."
    ))
  }
  if (!is.list(value) || inherits(value, "POSIXt")) {
    return(list(
      selectedTimeRange = flowmap_normalize_time_range(value, arg, numeric_times),
      selectedTimeRanges = NULL
    ))
  }
  ranges <- lapply(seq_along(value), function(i) {
    flowmap_normalize_time_range(value[[i]], paste0(arg, "[[", i, "]]"), numeric_times)
  })
  list(selectedTimeRange = NULL, selectedTimeRanges = ranges)
}

flowmap_validate_logical_setting <- function(value) {
  flowmap_validate_logical(value, "value")
  value
}

flowmap_validate_numeric_scalar <- function(value, arg) {
  if (!is.numeric(value) || length(value) != 1 || is.na(value)) {
    rlang::abort(paste0("`", arg, "` must be a number."))
  }

  value
}

flowmap_validate_nullable_numeric_scalar <- function(value, arg) {
  if (is.null(value)) {
    return(NULL)
  }

  if (!is.numeric(value) || length(value) != 1 || is.na(value)) {
    rlang::abort(paste0("`", arg, "` must be a number or NULL."))
  }

  value
}

flowmap_validate_positive_numeric_scalar <- function(value, arg) {
  if (!is.numeric(value) || length(value) != 1 || is.na(value) || value <= 0) {
    rlang::abort(paste0("`", arg, "` must be a positive number."))
  }

  value
}

flowmap_validate_numeric_range <- function(value, arg, min, max) {
  if (
    !is.numeric(value) ||
      length(value) != 1 ||
      is.na(value) ||
      value < min ||
      value > max
  ) {
    rlang::abort(paste0(
      "`",
      arg,
      "` must be a number between ",
      min,
      " and ",
      max,
      "."
    ))
  }

  value
}

flowmap_validate_choice <- function(value, arg, choices) {
  if (
    !is.character(value) ||
      length(value) != 1 ||
      is.na(value) ||
      !value %in% choices
  ) {
    quoted <- paste0("`", choices, "`", collapse = ", ")
    rlang::abort(paste0("`", arg, "` must be one of ", quoted, "."))
  }

  value
}

# R names for the serializable subset of deck.gl TextLayer label props.
flowmap_label_prop_names <- c(
  size = "getSize",
  color = "getColor",
  font_family = "fontFamily",
  outline_color = "outlineColor",
  outline_width = "outlineWidth",
  background = "background",
  background_color = "getBackgroundColor",
  background_padding = "backgroundPadding",
  collision_enabled = "collisionEnabled",
  max_width = "maxWidth",
  word_break = "wordBreak",
  line_height = "lineHeight",
  size_scale = "sizeScale",
  text_anchor = "getTextAnchor",
  alignment_baseline = "getAlignmentBaseline",
  angle = "getAngle",
  pixel_offset = "getPixelOffset"
)

# Never pass JS callbacks, data, custom extensions, or update triggers from R.
flowmap_normalize_location_label_props <- function(
  value,
  arg = "flow_location_label_props"
) {
  if (is.null(value)) return(NULL)
  if (!is.list(value) || is.data.frame(value)) {
    rlang::abort(paste0("`", arg, "` must be a named list or NULL."))
  }
  if (length(value) == 0L) return(NULL)
  keys <- names(value)
  if (is.null(keys) || anyNA(keys) || any(!nzchar(keys)) || anyDuplicated(keys)) {
    rlang::abort(paste0("`", arg, "` must have unique non-empty names."))
  }
  # deck.gl deprecated `backgroundColor` for `getBackgroundColor`.
  allowed <- c(flowmap_label_prop_names, backgroundColor = "getBackgroundColor")
  unknown <- setdiff(keys, c(names(allowed), allowed))
  if (length(unknown)) {
    rlang::abort(paste0(
      "Unsupported `", arg, "` field(s): ", paste(unknown, collapse = ", "),
      ". Supported fields are ", paste(names(flowmap_label_prop_names), collapse = ", "),
      ". JavaScript callbacks and custom accessors are not supported."
    ))
  }
  # Translate R names to the deck.gl TextLayer names used in the browser.
  keys <- ifelse(keys %in% names(allowed), unname(allowed[keys]), keys)
  if (anyDuplicated(keys)) {
    rlang::abort(paste0(
      "`", arg, "` names the same field twice (with different names)."
    ))
  }
  supplied <- names(value)
  names(value) <- keys
  for (i in seq_along(keys)) {
    key <- keys[[i]]
    item <- value[[key]]
    field <- paste0(arg, "$", supplied[[i]])
    if (key %in% c("getColor", "outlineColor", "getBackgroundColor")) {
      value[[key]] <- flowmap_normalize_label_color(item, field)
    } else if (key %in% c("background", "collisionEnabled")) {
      flowmap_validate_logical(item, field)
    } else if (key %in% c(
      "getSize", "outlineWidth", "maxWidth", "lineHeight", "sizeScale", "getAngle"
    )) {
      positive <- key %in% c("getSize", "maxWidth", "lineHeight", "sizeScale")
      nonnegative <- key == "outlineWidth"
      if (!is.numeric(item) || length(item) != 1L ||
          !is.finite(item) || (positive && item <= 0) ||
          (nonnegative && item < 0)) {
        rlang::abort(paste0(
          "`", field, "` must be a finite ",
          if (positive) "positive" else if (nonnegative) "non-negative" else "numeric",
          " scalar."
        ))
      }
    } else if (key %in% c("getPixelOffset", "backgroundPadding")) {
      expected <- if (key == "getPixelOffset") 2L else 4L
      if (!is.numeric(item) || length(item) != expected ||
          any(!is.finite(item)) ||
          (key == "backgroundPadding" && any(item < 0))) {
        rlang::abort(paste0(
          "`", field, "` must be a finite numeric vector of length ",
          expected, "."
        ))
      }
    } else if (key == "fontFamily") {
      if (!is.character(item) || length(item) != 1L ||
          is.na(item) || !nzchar(trimws(item))) {
        rlang::abort(paste0("`", field, "` must be a non-empty string."))
      }
    } else if (key %in% c("wordBreak", "getTextAnchor", "getAlignmentBaseline")) {
      choices <- switch(key,
        wordBreak = c("break-word", "break-all"),
        getTextAnchor = c("start", "middle", "end"),
        getAlignmentBaseline = c("top", "center", "bottom")
      )
      flowmap_validate_choice(item, field, choices)
    }
  }
  value
}

flowmap_label_color_error <- function(arg) {
  rlang::abort(paste0(
    "`", arg, "` must be a hex color, an R color name, a CSS rgb()/rgba() ",
    "string, or an RGB(A) byte vector."
  ))
}

# Parse CSS rgb()/rgba() with comma-separated 0-255 channels and an alpha
# of 0-1 or a percentage. Returns NULL for other strings.
flowmap_parse_css_rgb <- function(value) {
  m <- regmatches(value, regexec(paste0(
    "^\\s*rgba?\\(\\s*(\\d{1,3})\\s*,\\s*(\\d{1,3})\\s*,\\s*(\\d{1,3})",
    "\\s*(?:,\\s*(\\d*\\.?\\d+)(%?)\\s*)?\\)\\s*$"
  ), value, perl = TRUE))[[1L]]
  if (!length(m)) return(NULL)
  rgb <- as.numeric(m[2:4])
  alpha <- if (nzchar(m[5L])) as.numeric(m[5L]) / if (nzchar(m[6L])) 100 else 1 else 1
  if (any(rgb > 255) || alpha > 1) return(NULL)
  as.integer(c(rgb, round(alpha * 255)))
}

flowmap_normalize_label_color <- function(value, arg) {
  if (is.character(value) && length(value) == 1L && !is.na(value)) {
    css <- flowmap_parse_css_rgb(value)
    if (!is.null(css)) return(css)
    rgba <- tryCatch(
      grDevices::col2rgb(value, alpha = TRUE),
      error = function(e) NULL
    )
    if (is.null(rgba)) flowmap_label_color_error(arg)
    return(unname(as.integer(rgba[, 1L])))
  }
  if (!is.numeric(value) || !length(value) %in% c(3L, 4L) ||
      any(!is.finite(value)) || any(value < 0 | value > 255) ||
      any(value != floor(value))) {
    flowmap_label_color_error(arg)
  }
  unname(as.integer(if (length(value) == 3L) c(value, 255L) else value))
}

flowmap_validate_single_string <- function(value, arg) {
  if (!is.character(value) || length(value) != 1 || is.na(value)) {
    rlang::abort(paste0("`", arg, "` must be a single string."))
  }

  value
}

# Normalize a flowmap tooltip/popup `input` into per-object-type content.
# A flowmap has two pickable object types (location, flow), so the content
# can differ per type via a named list(location=, flow=). Each content value
# is one of the package-wide tooltip forms (resolved in JS by
# resolveTooltipContent): TRUE (default template), FALSE/NULL (disabled), a
# column name, a {brace} template, or a concat()/number_format() expression.
flowmap_normalize_interaction <- function(
  input,
  default_enabled,
  behavior,
  locations_df,
  flows_df
) {
  if (is.null(input) || identical(input, FALSE)) {
    return(list(enabled = FALSE))
  }

  has_named_types <- is.list(input) &&
    !is.null(names(input)) &&
    any(c("location", "flow") %in% names(input))

  if (isTRUE(input)) {
    loc <- TRUE
    flw <- TRUE
  } else if (is.character(input) && length(input) == 1 && !is.na(input)) {
    loc <- input
    flw <- input
  } else if (has_named_types) {
    loc <- input$location %||% default_enabled
    flw <- input$flow %||% default_enabled
  } else if (is.list(input)) {
    # An expression (concat()/number_format()) applied to both object types.
    loc <- input
    flw <- input
  } else {
    rlang::abort(paste0(
      "`",
      behavior,
      "` must be TRUE, FALSE, NULL, a column name, a {brace} template, a ",
      "concat()/number_format() expression, or a named list with ",
      "`location` and/or `flow`."
    ))
  }

  location <- flowmap_normalize_content(loc, behavior, "location")
  flow <- flowmap_normalize_content(flw, behavior, "flow")

  enabled <- !identical(location, FALSE) || !identical(flow, FALSE)

  list(enabled = enabled, location = location, flow = flow)
}

# Normalize a single content value for one object type. Returns TRUE (default),
# FALSE (disabled), a string (column name or {brace} template), or an
# expression list (concat()/number_format()), passed through to JS as-is.
flowmap_normalize_content <- function(value, behavior, type) {
  if (is.null(value) || identical(value, FALSE)) {
    return(FALSE)
  }
  if (isTRUE(value)) {
    return(TRUE)
  }
  if (
    is.character(value) &&
      length(value) == 1 &&
      !is.na(value) &&
      nzchar(trimws(value))
  ) {
    return(value)
  }
  if (is.list(value)) {
    # A Mapbox-style expression (concat()/number_format()/get_column()).
    return(value)
  }
  rlang::abort(paste0(
    "`",
    behavior,
    "` content for `",
    type,
    "` must be TRUE, FALSE, a column name, a {brace} template string, or a ",
    "concat()/number_format() expression."
  ))
}

# On-demand HTML dependencies for flowmap layers. Kept out of the always-on
# widget YAML so a map that never adds a flowmap does not ship ~1.6MB of JS.
# d3 is shared with the slider histogram strip; htmlwidgets dedupes by
# name + version, so attaching it from both places is safe. flowmap-gl and
# d3 are listed before flowmap-plugin so the plugin's globals are available.
flowmap_dependencies <- function() {
  list(
    htmltools::htmlDependency(
      name = "d3",
      version = "7.9.0",
      src = c(file = system.file("htmlwidgets/lib/d3", package = "mapgl")),
      script = "d3.min.js"
    ),
    htmltools::htmlDependency(
      name = "flowmap-gl",
      version = "9.5.0",
      src = c(
        file = system.file("htmlwidgets/lib/flowmap-gl", package = "mapgl")
      ),
      script = "flowmap-gl-bundle.min.js"
    ),
    htmltools::htmlDependency(
      name = "flowmap-plugin",
      version = "1.0.2",
      src = c(file = system.file("htmlwidgets", package = "mapgl")),
      script = "flowmap.js",
      stylesheet = "flowmap.css"
    )
  )
}

# Attach the flowmap dependencies to a map once, regardless of how many
# flowmap layers are added.
attach_flowmap_dependencies <- function(map) {
  existing <- vapply(
    map$dependencies,
    function(dep) dep$name %||% "",
    character(1)
  )
  if ("flowmap-plugin" %in% existing) {
    return(map)
  }
  map$dependencies <- c(map$dependencies, flowmap_dependencies())
  map
}

mapgl_layer_order <- function(map) {
  order <- attr(map, "mapgl_layer_order", exact = TRUE)
  if (is.null(order)) {
    order <- list(markers = list(), pending_flowmaps = integer())
  }
  order
}

mapgl_set_layer_order <- function(map, order) {
  attr(map, "mapgl_layer_order") <- order
  map
}

mapgl_record_flowmap_order <- function(map, flowmap_index, pending) {
  order <- mapgl_layer_order(map)
  order$markers <- c(
    order$markers,
    list(list(type = "flowmap", index = flowmap_index))
  )

  if (pending) {
    order$pending_flowmaps <- c(order$pending_flowmaps, flowmap_index)
  }

  mapgl_set_layer_order(map, order)
}

mapgl_resolve_pending_flowmaps <- function(map, before_id) {
  order <- mapgl_layer_order(map)
  pending_flowmaps <- order$pending_flowmaps

  if (length(pending_flowmaps) == 0) {
    return(map)
  }

  for (flowmap_index in pending_flowmaps) {
    if (flowmap_index > length(map$x$flowmaps)) {
      next
    }

    if (is.null(map$x$flowmaps[[flowmap_index]]$beforeId)) {
      map$x$flowmaps[[flowmap_index]]$beforeId <- before_id
    }
  }

  order$pending_flowmaps <- integer()
  mapgl_set_layer_order(map, order)
}

mapgl_record_layer_order <- function(map, id) {
  order <- mapgl_layer_order(map)
  order$markers <- c(order$markers, list(list(type = "layer", id = id)))
  mapgl_set_layer_order(map, order)
}

flowmap_color_scheme_registry <- local({
  schemes <- NULL

  function() {
    if (!is.null(schemes)) {
      return(schemes)
    }

    manifest_path <- system.file(
      "htmlwidgets/lib/flowmap-gl/flowmap-gl-vendor-manifest.json",
      package = "mapgl",
      mustWork = TRUE
    )
    manifest <- jsonlite::read_json(manifest_path, simplifyVector = TRUE)
    names <- manifest$colorSchemes$names

    if (
      !is.character(names) ||
        length(names) == 0 ||
        anyNA(names) ||
        any(!nzchar(names))
    ) {
      rlang::abort(
        "FlowMapGL color scheme metadata is missing from the vendored manifest."
      )
    }

    schemes <<- names
    schemes
  }
})

flowmap_color_schemes_markdown <- function() {
  schemes <- paste0("`", flowmap_color_scheme_registry(), "`")
  if (length(schemes) == 1) {
    return(schemes)
  }

  paste0(
    paste(schemes[-length(schemes)], collapse = ", "),
    ", and ",
    schemes[[length(schemes)]]
  )
}

flowmap_validate_dark_mode <- function(flow_dark_mode) {
  if (
    !is.logical(flow_dark_mode) ||
      length(flow_dark_mode) != 1 ||
      is.na(flow_dark_mode)
  ) {
    rlang::abort("`flow_dark_mode` must be `TRUE` or `FALSE`.")
  }

  flow_dark_mode
}

flowmap_validate_optional_string <- function(value, arg) {
  if (is.null(value)) {
    return(NULL)
  }

  if (
    !is.character(value) ||
      length(value) != 1 ||
      is.na(value) ||
      !nzchar(trimws(value))
  ) {
    rlang::abort(paste0(
      "`",
      arg,
      "` must be `NULL` or a non-empty character string."
    ))
  }

  value
}

flowmap_normalize_color_scheme <- function(
  flow_color_scheme,
  arg = "flow_color_scheme"
) {
  arg_label <- paste0("`", arg, "`")

  if (inherits(flow_color_scheme, "mapgl_continuous_scale")) {
    colors <- flow_color_scheme$colors
    if (is.null(colors)) {
      rlang::abort(
        paste0(arg_label, " scale objects must contain a `colors` vector.")
      )
    }
    colors_arg_label <- paste0("`", arg, "$colors`")
    return(mapgl_validate_color_vector(colors, colors_arg_label))
  }

  if (!is.character(flow_color_scheme)) {
    rlang::abort(paste0(
      arg_label,
      " must be a FlowMapGL preset name, a CSS color vector, or a mapgl_continuous_scale object."
    ))
  }

  if (length(flow_color_scheme) == 1) {
    if (is.na(flow_color_scheme) || !nzchar(trimws(flow_color_scheme))) {
      rlang::abort(paste0(arg_label, " must not be missing or empty."))
    }

    if (flow_color_scheme %in% flowmap_color_scheme_registry()) {
      return(flow_color_scheme)
    }

    rlang::abort(paste0(
      arg_label,
      " must be one of `flowmap_color_schemes()` or a ",
      "character vector of at least two CSS colors. Scalar color strings ",
      "such as \"",
      flow_color_scheme,
      "\" are not valid FlowMapGL preset names."
    ))
  }

  mapgl_validate_color_vector(flow_color_scheme, arg_label)
}

flowmap_locations_to_df <- function(locations) {
  if (inherits(locations, "sfc")) {
    locations <- sf::st_as_sf(
      data.frame(id = seq_along(locations)),
      geometry = locations
    )
  }

  if (inherits(locations, "sf")) {
    geometry_type <- as.character(sf::st_geometry_type(
      locations,
      by_geometry = TRUE
    ))
    if (!all(geometry_type == "POINT")) {
      rlang::abort("`locations` must contain only POINT geometries.")
    }

    if (
      !is.na(sf::st_crs(locations)) && sf::st_crs(locations) != sf::st_crs(4326)
    ) {
      locations <- sf::st_transform(locations, crs = 4326)
    }

    coords <- sf::st_coordinates(locations)
    locations <- sf::st_drop_geometry(locations)
    locations$lon <- coords[, "X"]
    locations$lat <- coords[, "Y"]
  } else if (!is.data.frame(locations)) {
    rlang::abort("`locations` must be a data frame or an sf point object.")
  }

  locations <- as.data.frame(locations)
  required <- c("id", "lat", "lon")
  missing <- setdiff(required, names(locations))
  if (length(missing) > 0) {
    rlang::abort(paste0(
      "`locations` is missing required column",
      if (length(missing) == 1) "" else "s",
      ": ",
      paste(missing, collapse = ", ")
    ))
  }

  if (!is.numeric(locations$lat) || !is.numeric(locations$lon)) {
    rlang::abort("`locations$lat` and `locations$lon` must be numeric.")
  }

  if (anyNA(locations$id) || anyNA(locations$lat) || anyNA(locations$lon)) {
    rlang::abort(
      "`locations` must not contain missing values in `id`, `lat`, or `lon`."
    )
  }

  if (any(!is.finite(locations$lat)) || any(!is.finite(locations$lon))) {
    rlang::abort(
      "`locations$lat` and `locations$lon` must contain finite values."
    )
  }

  locations$id <- as.character(locations$id)
  if (anyDuplicated(locations$id)) {
    rlang::abort("`locations$id` values must be unique.")
  }

  if (!"name" %in% names(locations)) {
    locations$name <- locations$id
  } else {
    locations$name <- as.character(locations$name)
  }

  locations[,
    unique(c(
      "id",
      "lat",
      "lon",
      "name",
      setdiff(names(locations), c("id", "lat", "lon", "name"))
    )),
    drop = FALSE
  ]
}

flowmap_flows_to_df <- function(flows, time_column = NULL) {
  if (!is.data.frame(flows)) {
    rlang::abort("`flows` must be a data frame.")
  }

  flows <- as.data.frame(flows)
  required <- c("origin", "dest", "count")
  missing <- setdiff(required, names(flows))
  if (length(missing) > 0) {
    rlang::abort(paste0(
      "`flows` is missing required column",
      if (length(missing) == 1) "" else "s",
      ": ",
      paste(missing, collapse = ", ")
    ))
  }

  if (!is.numeric(flows$count)) {
    rlang::abort("`flows$count` must be numeric.")
  }

  if (anyNA(flows$origin) || anyNA(flows$dest) || anyNA(flows$count)) {
    rlang::abort(
      "`flows` must not contain missing values in `origin`, `dest`, or `count`."
    )
  }

  if (any(!is.finite(flows$count))) {
    rlang::abort("`flows$count` must contain finite values.")
  }

  if (!is.null(time_column)) {
    if (!time_column %in% names(flows)) {
      rlang::abort(paste0(
        "Time column '",
        time_column,
        "' not found in `flows`."
      ))
    }
    flows$time <- flowmap_normalize_flow_times(flows[[time_column]], time_column)
  }

  flows$origin <- as.character(flows$origin)
  flows$dest <- as.character(flows$dest)
  flows[,
    unique(c(
      "origin",
      "dest",
      "count",
      if (!is.null(time_column)) "time",
      setdiff(
        names(flows),
        c("origin", "dest", "count", if (!is.null(time_column)) "time")
      )
    )),
    drop = FALSE
  ]
}

flowmap_validate_ids <- function(locations, flows) {
  ids <- locations$id
  invalid_origins <- setdiff(unique(flows$origin), ids)
  invalid_dests <- setdiff(unique(flows$dest), ids)
  invalid <- unique(c(invalid_origins, invalid_dests))

  if (length(invalid) > 0) {
    rlang::abort(paste0(
      "`flows$origin` and `flows$dest` must match `locations$id`; unknown ID",
      if (length(invalid) == 1) "" else "s",
      ": ",
      paste(utils::head(invalid, 5), collapse = ", "),
      if (length(invalid) > 5) ", ..." else ""
    ))
  }
}

is_dark_style <- function(style) {
  if (is.null(style)) {
    # Default to light: the default Mapbox Standard / MapLibre styles are light,
    # and dark mode is only assumed when a style explicitly looks dark.
    return(FALSE)
  }

  if (!is.character(style) || length(style) != 1 || is.na(style)) {
    # If it's a list (like from basemap_style)
    if (is.list(style)) {
      bg_layer <- Filter(
        function(l) isTRUE(l$type == "background"),
        style$layers
      )
      if (length(bg_layer) > 0) {
        color <- bg_layer[[1]]$paint$`background-color`
        if (is.character(color) && length(color) == 1) {
          if (grepl("white|light|grey|gray", color, ignore.case = TRUE)) {
            return(FALSE)
          }
          if (grepl("black|dark", color, ignore.case = TRUE)) {
            return(TRUE)
          }
        }
      }
    }
    return(FALSE) # Safe fallback: assume a light basemap
  }

  # Dark patterns
  if (
    grepl(
      "dark|night|midnight|satellite|hybrid|imagery|nova",
      style,
      ignore.case = TRUE
    )
  ) {
    return(TRUE)
  }

  # Light patterns
  if (
    grepl(
      "light|day|positron|voyager|streets|outdoors|basic|bright|topo|terrain",
      style,
      ignore.case = TRUE
    )
  ) {
    return(FALSE)
  }

  # Default fallback if unknown: assume a light basemap
  FALSE
}
