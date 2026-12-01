test_that("FlowmapGL scale locks and several time ranges serialize", {
  locations <- data.frame(
    id = c("a", "b"), lat = c(0, 0), lon = c(179, -179),
    name = c("A", "B"), label = c("Station A", "Station B")
  )
  flows <- data.frame(
    origin = c("a", "a"), dest = c("b", "b"), count = c(4, 40),
    time = as.Date(c("2026-11-09", "2026-11-16"))
  )
  map <- maplibre(projection = "mercator") |>
    add_flowmap(
      id = "commutes", locations = locations, flows = flows,
      flow_time_column = "time",
      flow_selected_time_range = list(
        c("2026-11-09", "2026-11-10"),
        c("2026-11-16", "2026-11-17")
      ),
      flow_scale_domains = list(flow_magnitude = c(0, 100), location_totals = c(0, 50)),
      flow_location_label_column = "label"
    ) |>
    add_flowmap_legend("commutes", sections = "flow_thickness", position = "top-left")

  opts <- map$x$flowmaps[[1]]$settings
  # Fixed domains lock the scale without a separate `flow_scale_lock = TRUE`.
  expect_true(opts$scaleLock$enabled)
  expect_equal(opts$scaleLock$domains$flowMagnitude, c(0, 100))
  expect_equal(opts$scaleLock$domains$locationTotals, c(0, 50))
  expect_equal(opts$selectedTimeRanges[[1]], c("2026-11-09", "2026-11-10"))
  expect_length(opts$selectedTimeRanges, 2)
  expect_null(opts$selectedTimeRange)
  expect_equal(opts$locationLabelColumn, "label")
  expect_identical(opts$flowProjection, "map")
  expect_null(opts$viewId)
  expect_length(map$x$flowmapLegends, 1)
  expect_identical(map$x$flowmapLegends[[1]]$id, "commutes")
  expect_identical(map$x$flowmapLegends[[1]]$placement, "top-left")
  expect_identical(as.character(map$x$flowmapLegends[[1]]$sections), "flowThickness")
  expect_true(map$x$flowmapLegends[[1]]$showLockControl)

  # Updating a legend for the same layer replaces, rather than duplicates, it.
  map <- add_flowmap_legend(map, "commutes", position = "bottom-right")
  expect_length(map$x$flowmapLegends, 1)
  expect_identical(map$x$flowmapLegends[[1]]$placement, "bottom-right")

  # Domains can be kept ready for the legend lock button without locking.
  unlocked <- maplibre(projection = "mercator") |>
    add_flowmap("u", locations, flows, flow_scale_lock = FALSE,
                flow_scale_domains = list(flow_magnitude = c(0, 10)))
  lock <- unlocked$x$flowmaps[[1]]$settings$scaleLock
  expect_false(lock$enabled)
  expect_equal(lock$domains$flowMagnitude, c(0, 10))
  # FlowmapGL fixes only the scales named in the domains while locked.
  partial <- maplibre(projection = "mercator") |>
    add_flowmap("p", locations, flows,
                flow_scale_domains = list(flow_magnitude = c(0, 10)))
  lock <- partial$x$flowmaps[[1]]$settings$scaleLock
  expect_true(lock$enabled)
  expect_identical(names(lock$domains), "flowMagnitude")
  default <- maplibre(projection = "mercator") |> add_flowmap("d", locations, flows)
  expect_false(default$x$flowmaps[[1]]$settings$scaleLock$enabled)
})

test_that("FlowmapGL time ranges accept ISO date-times and normalize R times", {
  locations <- data.frame(id = c("a", "b"), lat = c(0, 1), lon = c(0, 1))
  flows <- data.frame(origin = "a", dest = "b", count = 1,
                      time = "2026-11-09T08:30:00Z")
  make <- function(range) {
    add_flowmap(maplibre(projection = "mercator"), "x", locations, flows,
                flow_time_column = "time", flow_selected_time_range = range)$
      x$flowmaps[[1]]$settings
  }
  # Ranges within one day were rejected before the parser read the time.
  same_day <- c("2026-11-09T08:00:00Z", "2026-11-09T10:00:00Z")
  expect_identical(make(same_day)$selectedTimeRange, same_day)
  expect_identical(make(list(same_day))$selectedTimeRanges[[1]], same_day)
  expect_identical(
    make(c("2026-11-09 08:00", "2026-11-09T08:00:30.5"))$selectedTimeRange,
    c("2026-11-09 08:00", "2026-11-09T08:00:30.5")
  )
  expect_identical(
    make(c("2026-11-09T07:00Z", "2026-11-09T08:00:30.5+00:00"))$selectedTimeRange,
    c("2026-11-09T07:00Z", "2026-11-09T08:00:30.5+00:00")
  )
  # +02:00 is two hours earlier in UTC than the same clock time in Z.
  expect_error(make(c("2026-11-09T09:00:00+02:00", "2026-11-09T08:00:00Z")), NA)
  expect_error(make(c("2026-11-09T08:00:00Z", "2026-11-09T09:00:00+02:00")),
               "start before its end")

  posix <- as.POSIXct(c("2026-11-09 08:00", "2026-11-09 10:00"), tz = "Europe/Berlin")
  expect_identical(make(posix)$selectedTimeRange,
                   c("2026-11-09T07:00:00Z", "2026-11-09T09:00:00Z"))
  expect_identical(make(as.POSIXlt(posix))$selectedTimeRange,
                   c("2026-11-09T07:00:00Z", "2026-11-09T09:00:00Z"))
  expect_identical(make(posix + 0.25)$selectedTimeRange,
                   c("2026-11-09T07:00:00.250Z", "2026-11-09T09:00:00.250Z"))
  expect_identical(make(as.Date(c("2026-11-09", "2026-11-10")))$selectedTimeRange,
                   c("2026-11-09", "2026-11-10"))
  ms <- c(1793865600000, 1793872800000)
  expect_equal(make(ms)$selectedTimeRange, ms)
})

test_that("FlowmapGL time ranges reject values the browser would misread", {
  locations <- data.frame(id = c("a", "b"), lat = c(0, 1), lon = c(0, 1))
  flows <- data.frame(origin = "a", dest = "b", count = 1,
                      time = as.Date("2026-11-09"))
  make <- function(range) {
    add_flowmap(maplibre(projection = "mercator"), "x", locations, flows,
                flow_time_column = "time", flow_selected_time_range = range)
  }
  expect_error(make(c("01/02/2026", "03/02/2026")), "ISO 8601")
  expect_error(make(c("2026-02-30", "2026-03-01")), "ISO 8601")
  expect_error(make(c("2026-11-09T25:00", "2026-11-10")), "ISO 8601")
  # A zone without a time, or an impossible offset or second, is an Invalid
  # Date in browsers.
  expect_error(make(c("2026-11-09+02:00", "2026-11-10+02:00")), "ISO 8601")
  expect_error(make(c("2026-11-09Z", "2026-11-10Z")), "ISO 8601")
  expect_error(make(c("2026-11-09T08:00:00+25:00", "2026-11-10T08:00:00Z")), "ISO 8601")
  expect_error(make(c("2026-11-09T08:00:60Z", "2026-11-10T08:00:00Z")), "ISO 8601")
  expect_error(make(structure(c(0, Inf), class = "Date")), "finite")
  expect_error(make(as.POSIXct(c(0, Inf), origin = "1970-01-01", tz = "UTC")), "finite")
  expect_error(make(c("2026-11-09", "2026-11-09")), "start before its end")
  expect_error(make(as.Date(c("2026-11-10", "2026-11-09"))), "start before its end")
  expect_error(make(list(c("2026-11-09", "2026-11-10"), "2026-11-11")),
               "flow_selected_time_range\\[\\[2\\]\\]")
  expect_error(make(c(TRUE, FALSE)), "two elements")
  expect_error(make(data.frame(a = 1, b = 2)), "list of them")
  expect_warning(make(c(1793865600, 1793872800)), "look like seconds")
  expect_warning(
    set_flowmap_filter(make(NULL), "x", selected_time_range = c(1793865600, 1793872800)),
    "look like seconds"
  )
  # Numeric flow times may use any unit shared with the range, such as hours.
  hourly <- data.frame(origin = "a", dest = "b", count = 1, hour = 7)
  expect_no_warning(
    add_flowmap(maplibre(projection = "mercator"), "h", locations, hourly,
                flow_time_column = "hour", flow_selected_time_range = c(6, 9)) |>
      set_flowmap_filter("h", selected_time_range = list(c(6, 9), c(17, 19)))
  )
  expect_error(
    add_flowmap(maplibre(projection = "mercator"), "x", locations, flows,
                flow_selected_time_range = as.Date(c("2026-11-09", "2026-11-10"))),
    "requires `flow_time_column`"
  )
})

test_that("set_flowmap_filter switches between one range, several and none", {
  locations <- data.frame(id = c("a", "b"), lat = c(0, 1), lon = c(0, 1))
  flows <- data.frame(origin = "a", dest = "b", count = 10,
                      day = as.Date("2026-11-09"))
  map <- maplibre(projection = "mercator") |>
    add_flowmap("flows", locations, flows, flow_time_column = "day")

  map <- set_flowmap_filter(map, "flows", selected_time_range = list(
    as.Date(c("2026-11-09", "2026-11-10")),
    as.Date(c("2026-11-16", "2026-11-17"))
  ))
  opts <- map$x$flowmaps[[1]]$settings
  expect_length(opts$selectedTimeRanges, 2)
  expect_equal(opts$selectedTimeRanges[[2]], c("2026-11-16", "2026-11-17"))
  expect_null(opts[["selectedTimeRange", exact = TRUE]])

  map <- set_flowmap_filter(map, "flows",
                            selected_time_range = as.Date(c("2026-11-10", "2026-11-12")))
  opts <- map$x$flowmaps[[1]]$settings
  expect_null(opts[["selectedTimeRanges", exact = TRUE]])
  expect_equal(opts$selectedTimeRange, c("2026-11-10", "2026-11-12"))

  map <- set_flowmap_filter(map, "flows", selected_time_range = list())
  expect_length(map$x$flowmaps[[1]]$settings$selectedTimeRanges, 0)
  expect_null(map$x$flowmaps[[1]]$settings[["selectedTimeRange", exact = TRUE]])
  expect_error(set_flowmap_filter(map, "flows", selected_time_range = c("x", "y")),
               "ISO 8601")
  expect_error(set_flowmap_settings(map, "flows", "selected_time_range", list()),
               "filter state")
  expect_error(set_flowmap_settings(map, "flows", "selected_time_ranges", list()),
               "filter state")
  untimed <- maplibre(projection = "mercator") |>
    add_flowmap("u", locations, data.frame(origin = "a", dest = "b", count = 1))
  expect_error(set_flowmap_filter(untimed, "u", selected_time_range = list()),
               "flow_time_column")
})

test_that("set_flowmap_settings changes scale lock and domains independently", {
  locations <- data.frame(id = c("a", "b"), lat = c(0, 1), lon = c(0, 1),
                          name = c("A", "B"), code = c("AA", "BB"))
  flows <- data.frame(origin = "a", dest = "b", count = 10)
  map <- maplibre(projection = "mercator") |>
    add_flowmap("flows", locations, flows,
                flow_scale_domains = list(flow_magnitude = c(0, 20)))

  map <- set_flowmap_settings(map, "flows", "scale_lock", FALSE)
  lock <- map$x$flowmaps[[1]]$settings$scaleLock
  expect_false(lock$enabled)
  expect_equal(lock$domains$flowMagnitude, c(0, 20))

  map <- set_flowmap_settings(map, "flows", "scaleDomains",
                              list(location_totals = c(0, 5)))
  lock <- map$x$flowmaps[[1]]$settings$scaleLock
  expect_false(lock$enabled)
  expect_equal(lock$domains, list(locationTotals = c(0, 5)))

  map <- set_flowmap_settings(map, "flows", "scaleLock", TRUE) |>
    set_flowmap_settings("flows", "scale_domains", NULL)
  lock <- map$x$flowmaps[[1]]$settings$scaleLock
  expect_true(lock$enabled)
  expect_null(lock$domains)
  expect_true("domains" %in% names(lock))

  expect_error(set_flowmap_settings(map, "flows", "scaleLock",
                                    list(enabled = TRUE)), "TRUE or FALSE")
  expect_error(set_flowmap_settings(map, "flows", "scaleDomains",
                                    list(flowMagnitude = c(0, 1))), "flow_magnitude")

  map <- set_flowmap_settings(map, "flows", "location_label_column", "code")
  expect_identical(map$x$flowmaps[[1]]$settings$locationLabelColumn, "code")
  expect_error(set_flowmap_settings(map, "flows", "locationLabelColumn", "nope"),
               "column in the `locations`")
  map <- set_flowmap_settings(map, "flows", "locationLabelColumn", NULL)
  expect_null(map$x$flowmaps[[1]]$settings$locationLabelColumn)
})

test_that("FlowmapGL extended options fail on invalid configurations", {
  locations <- data.frame(id = c("a", "b"), lat = c(0, 1),
                          lon = c(0, 1), label = c("A", "B"))
  flows <- data.frame(origin = "a", dest = "b", count = 3, time = as.Date("2026-11-09"))
  make <- function(...) add_flowmap(maplibre(projection = "mercator"), "x",
                                     locations, flows, flow_time_column = "time", ...)
  expect_error(make(flow_scale_lock = "true"), "flow_scale_lock")
  expect_error(make(flow_scale_domains = list(flow_magnitude = c(5, 1))), "c\\(min, max\\)")
  expect_error(make(flow_scale_domains = list(bogus = c(0, 1))), "flow_magnitude")
  expect_error(make(flow_scale_domains = list(flowMagnitude = c(0, 1))), "flow_magnitude")
  expect_error(make(flow_location_label_column = "missing"), "column")
  expect_error(make(flow_projection = "globe"), "requires a map")
  expect_error(make(flow_view_id = "maplibre"), "unused argument")
  expect_error(make(flow_selected_time_ranges = list()), "unused argument")

  map <- make()
  expect_error(add_flowmap_legend(map, "absent"), "already added")
  expect_error(add_flowmap_legend(map, "x", sections = "flowThickness"), "flow_thickness")
  expect_error(add_flowmap_legend(map, "x", position = "middle"), "should be one of")
  expect_error(add_flowmap_legend(map, "x", show_lock_control = "false"), "TRUE or FALSE")
})

test_that("FlowmapGL globe is an explicit opt-in without a view ID", {
  locations <- data.frame(id = c("a", "b"), lat = c(40, 41), lon = c(-74, -73))
  flows <- data.frame(origin = "a", dest = "b", count = 3)
  m <- maplibre(projection = "globe") |>
    add_flowmap("global", locations, flows, flow_projection = "globe")
  opts <- m$x$flowmaps[[1]]$settings
  expect_identical(opts$flowProjection, "globe")
  expect_null(opts$viewId)
  expect_error(
    maplibre(projection = "globe") |>
      add_flowmap("global", locations, flows, flow_projection = "globe",
                  before_id = "water"),
    "cannot be combined"
  )
  expect_error(
    m |> add_flowmap("flat", locations, flows),
    "cannot mix flat and globe"
  )

  # A later layer must not move globe or non-accumulating flows into the
  # interleaved overlay, which has neither GlobeView nor canvas clearing.
  pts <- sf::st_as_sf(data.frame(lon = -74, lat = 40), coords = c("lon", "lat"), crs = 4326)
  globe <- maplibre(projection = "globe") |>
    add_flowmap("g", locations, flows, flow_projection = "globe", flow_blend = FALSE) |>
    add_circle_layer(id = "pts", source = pts)
  expect_null(globe$x$flowmaps[[1]]$beforeId)
  overlap <- suppressWarnings(
    maplibre(projection = "mercator") |>
      add_flowmap("n", locations, flows, flow_overlap = "non-accumulating",
                  flow_blend = FALSE) |>
      add_circle_layer(id = "pts", source = pts)
  )
  expect_null(overlap$x$flowmaps[[1]]$beforeId)
  plain <- maplibre(projection = "mercator") |>
    add_flowmap("p", locations, flows, flow_blend = FALSE) |>
    add_circle_layer(id = "pts", source = pts)
  expect_identical(plain$x$flowmaps[[1]]$beforeId, "pts")
})

test_that("FlowmapGL time values match what the browser can represent", {
  locations <- data.frame(id = c("a", "b"), lat = c(0, 1), lon = c(0, 1))
  t0 <- as.POSIXct("2026-11-09 08:00:00", tz = "UTC")
  make <- function(time, range = NULL) {
    flows <- data.frame(origin = "a", dest = "b", count = 1)
    flows$time <- time
    add_flowmap(maplibre(projection = "mercator"), "x", locations, flows,
                flow_time_column = "time", flow_selected_time_range = range)
  }
  # Fractional POSIXct flow times keep exact milliseconds, like the range.
  m <- make(t0 + 0.25, t0 + c(0.24, 0.26))
  expect_identical(m$x$flowmaps[[1]]$data$flows$time, "2026-11-09T08:00:00.250Z")
  expect_identical(m$x$flowmaps[[1]]$settings$selectedTimeRange,
                   c("2026-11-09T08:00:00.240Z", "2026-11-09T08:00:00.260Z"))
  # Whole-second POSIXct is left to the widget's JSON, as before.
  expect_s3_class(make(t0)$x$flowmaps[[1]]$data$flows$time, "POSIXct")
  # Browser dates are whole milliseconds within +/- 8.64e15.
  expect_error(make(0.5), "whole")
  expect_error(make(1, c(0.24, 0.26)), "whole")
  expect_error(make(1, c(0, 9e15)), "8.64e15")
  expect_no_error(make(7, c(0, 9)))

  # A local date-time (no zone) and an absolute time cannot share a range.
  expect_error(make(t0, c("2026-11-09T08:00:00Z", "2026-11-09T08:30:00")), "mixes a local")
  expect_error(make(t0, c("2026-11-09", "2026-11-09T18:00")), "mixes a local")
  expect_no_error(make(t0, c("2026-11-09T08:00", "2026-11-09T09:00")))
  expect_no_error(make(t0, c("2026-11-09", "2026-11-10T00:00:00+01:00")))
})

test_that("Flowmaps on one map must agree on the shared canvas", {
  locations <- data.frame(id = c("a", "b"), lat = c(0, 1), lon = c(0, 1))
  flows <- data.frame(origin = "a", dest = "b", count = 1)
  base <- maplibre(projection = "mercator") |> add_flowmap("a", locations, flows)
  expect_error(add_flowmap(base, "b", locations, flows, flow_overlap = "non-accumulating"),
               "same `flow_overlap`")
  non_acc <- add_flowmap(maplibre(projection = "mercator"), "a", locations, flows,
                         flow_overlap = "non-accumulating", flow_dark_mode = FALSE)
  expect_error(add_flowmap(non_acc, "b", locations, flows,
                           flow_overlap = "non-accumulating", flow_dark_mode = TRUE),
               "same `flow_dark_mode`")
  expect_error(suppressWarnings(add_flowmap(non_acc, "b", locations, flows,
                                            flow_overlap = "non-accumulating",
                                            flow_dark_mode = FALSE, before_id = "x")),
               "before_id")
  both <- add_flowmap(non_acc, "b", locations, flows,
                      flow_overlap = "non-accumulating", flow_dark_mode = FALSE)
  expect_length(both$x$flowmaps, 2)
  expect_error(set_flowmap_settings(both, "b", "overlap", "accumulate"), "same `flow_overlap`")
  expect_error(set_flowmap_settings(both, "b", "darkMode", TRUE), "same `flow_dark_mode`")
  # One flowmap alone may still change mode or use before_id.
  expect_no_error(set_flowmap_settings(non_acc, "a", "overlap", "accumulate"))
  expect_no_error(add_flowmap(maplibre(projection = "mercator"), "a", locations, flows,
                              flow_overlap = "non-accumulating", before_id = "x"))
  expect_no_error(add_flowmap(base, "b", locations, flows, before_id = "x"))
})
