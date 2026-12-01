#' Add an interactive FlowmapGL legend
#'
#' Shows the current flow-width and location-circle scale, with an optional
#' button to lock or unlock the scales. With fixed `flow_scale_domains`, the
#' lock fixes only the scales named there. Legend values refresh as the flowmap
#' updates. Requires a flowmap already added with [add_flowmap()].
#'
#' @param map A map object created with [maplibre()] or [mapboxgl()].
#' @param id ID of an existing flowmap layer (not the legend's ID).
#' @param position One of `"bottom-left"` (the default), `"bottom-right"`,
#'   `"top-left"`, or `"top-right"`.
#' @param sections Which sections to show: `"flow_thickness"` and/or
#'   `"location_circles"`.
#' @param show_lock_control Whether to show the button for locking the scales.
#'   Locking uses the layer's `flow_scale_domains` when they are set, and
#'   otherwise freezes the scales at their current values.
#'
#' @return The modified map object.
#' @export
#'
#' @examples
#' maplibre(projection = "mercator") |>
#'   add_flowmap("trips", bixi_locations, bixi_flows) |>
#'   add_flowmap_legend("trips")
add_flowmap_legend <- function(
  map,
  id,
  position = c("bottom-left", "bottom-right", "top-left", "top-right"),
  sections = c("flow_thickness", "location_circles"),
  show_lock_control = TRUE
) {
  if (!inherits(map, "mapboxgl") && !inherits(map, "maplibregl")) {
    rlang::abort("`map` must be a map created by `maplibre()` or `mapboxgl()`.")
  }
  id <- flowmap_validate_optional_string(id, "id")
  if (is.null(id) || !length(map$x$flowmaps) ||
      !any(vapply(map$x$flowmaps, function(layer) identical(layer$id, id), logical(1)))) {
    rlang::abort("`id` must identify a flowmap already added to `map`.")
  }
  position <- match.arg(position)
  choices <- c(flow_thickness = "flowThickness", location_circles = "locationCircles")
  if (!is.character(sections) || !length(sections) || anyNA(sections) ||
      anyDuplicated(sections) || any(!sections %in% names(choices))) {
    rlang::abort("`sections` must contain unique values from `flow_thickness` and `location_circles`.")
  }
  flowmap_validate_logical(show_lock_control, "show_lock_control")
  entry <- list(
    id = id,
    placement = position,
    sections = I(unname(choices[sections])),
    showLockControl = show_lock_control
  )
  old <- map$x$flowmapLegends
  if (is.null(old)) old <- list()
  old <- Filter(function(legend) !identical(legend$id, id), old)
  map$x$flowmapLegends <- c(old, list(entry))
  map
}
