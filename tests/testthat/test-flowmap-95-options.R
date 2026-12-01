# FlowmapGL 9.5 public R controls and the standalone Deck canvas contract.

test_that("FlowmapGL 9.5 options preserve legacy positional calls", {
  locations <- data.frame(
    id = c("a", "b"), lat = c(0, 1), lon = c(0, 1)
  )
  flows <- data.frame(origin = "a", dest = "b", count = 3)
  # Pre-9.5 positional order: map, id, locations, flows, colorScheme,
  # opacity, darkMode, CSS blend. Adding options must not shift it.
  map <- do.call(add_flowmap, list(
    maplibre(), "legacy", locations, flows, "Teal", 0.8, FALSE, FALSE
  ))
  settings <- map$x$flowmaps[[1L]]$settings
  expect_equal(settings$opacity, 0.8)
  expect_false(settings$darkMode)
  expect_false(settings$flowBlend)
  expect_identical(settings$blendingMode, "normal")
  expect_false(settings$wrapLongitude)
})

test_that("FlowmapGL 9.5 controls serialize with safe defaults and CSS colors", {
  locations <- data.frame(id = c("a", "b"), name = c("East", "West"),
                          lat = c(0, 0), lon = c(179, -179))
  flows <- data.frame(origin = "a", dest = "b", count = 3)
  map <- maplibre() |>
    add_flowmap(
      "international", locations, flows,
      flow_overlap = "non-accumulating",
      flow_wrap_longitude = TRUE,
      flow_location_labels_enabled = TRUE,
      flow_location_label_props = list(
        size = 12, color = "#ff0033",
        outline_color = c(0, 20, 50), outline_width = 2,
        background = TRUE, background_color = "#000000cc",
        background_padding = c(2, 3, 2, 3),
        collision_enabled = FALSE, font_family = "Arial",
        text_anchor = "start", pixel_offset = c(4, 0)
      )
    )
  settings <- map$x$flowmaps[[1L]]$settings
  expect_true(settings$wrapLongitude)
  expect_identical(settings$blendingMode, "non-accumulating")
  expect_true(settings$locationLabelsEnabled)
  expect_equal(settings$locationLabelProps$getSize, 12)
  expect_equal(settings$locationLabelProps$getColor, c(255L, 0L, 51L, 255L))
  expect_equal(settings$locationLabelProps$outlineColor, c(0L, 20L, 50L, 255L))
  expect_equal(settings$locationLabelProps$getBackgroundColor, c(0L, 0L, 0L, 204L))
  expect_equal(settings$locationLabelProps$backgroundPadding, c(2, 3, 2, 3))
  expect_false(settings$locationLabelProps$collisionEnabled)
  expect_identical(settings$locationLabelProps$fontFamily, "Arial")
  expect_identical(settings$locationLabelProps$getTextAnchor, "start")
  expect_equal(settings$locationLabelProps$getPixelOffset, c(4, 0))
  expect_null(settings$locationLabelProps$size)
  # deck.gl TextLayer names remain accepted.
  deck_names <- maplibre() |>
    add_flowmap("deck", locations, flows,
                flow_location_label_props = list(getSize = 9, getColor = "red"))
  expect_equal(deck_names$x$flowmaps[[1L]]$settings$locationLabelProps$getSize, 9)
  deps <- stats::setNames(map$dependencies, vapply(
    map$dependencies, function(x) x$name, character(1)
  ))
  expect_equal(deps[["flowmap-gl"]]$version, "9.5.0")

  defaults <- maplibre() |> add_flowmap("default", locations, flows)
  expect_false(defaults$x$flowmaps[[1L]]$settings$wrapLongitude)
  expect_equal(defaults$x$flowmaps[[1L]]$settings$blendingMode, "normal")
  expect_null(defaults$x$flowmaps[[1L]]$settings$locationLabelProps)
})

test_that("FlowmapGL new controls validate and normalize dynamic settings", {
  locations <- data.frame(id = c("a", "b"), lat = c(0, 0), lon = c(179, -179))
  flows <- data.frame(origin = "a", dest = "b", count = 3)
  make <- function(...) add_flowmap(maplibre(), "a", locations, flows, ...)
  expect_error(make(flow_wrap_longitude = "true"), "flow_wrap_longitude")
  expect_error(make(flow_overlap = "screen"), "should be one of")
  expect_error(make(flow_blending_mode = "normal"), "unused argument")
  expect_error(make(flow_location_label_props = 1), "named list")
  expect_error(make(flow_location_label_props = list(getText = "No")), "Unsupported")
  expect_error(make(flow_location_label_props = list(size = 0)), "flow_location_label_props\\$size.*positive")
  expect_error(make(flow_location_label_props = list(color = "notacolor")), "hex color")
  expect_error(make(flow_location_label_props = list(getColor = c(256, 0, 0))), "RGB")
  expect_error(make(flow_location_label_props = list(background = "true")), "TRUE or FALSE")
  expect_error(make(flow_location_label_props = list(collision_enabled = NA)), "TRUE or FALSE")
  expect_error(make(flow_location_label_props = list(background_padding = 1)), "length 4")
  expect_error(make(flow_location_label_props = list(pixel_offset = 1)), "length 2")
  expect_error(make(flow_location_label_props = list(word_break = "bad")), "one of")
  expect_error(make(flow_location_label_props = list(alignment_baseline = "baseline")),
               "one of")
  expect_error(make(flow_location_label_props = list(color = "rgb(300, 0, 0)")),
               "rgb\\(\\)/rgba\\(\\)")
  colors <- make(flow_location_label_props = list(
    color = "rgba(255, 0, 0, 0.5)", outline_color = "rgb(1, 2, 3)",
    background_color = "#00ff00"
  ))$x$flowmaps[[1L]]$settings$locationLabelProps
  expect_equal(colors$getColor, c(255L, 0L, 0L, 128L))
  expect_equal(colors$outlineColor, c(1L, 2L, 3L, 255L))
  # deck.gl deprecated backgroundColor for getBackgroundColor.
  expect_equal(colors$getBackgroundColor, c(0L, 255L, 0L, 255L))
  expect_null(colors$backgroundColor)
  legacy <- make(flow_location_label_props = list(backgroundColor = "red"))
  expect_equal(legacy$x$flowmaps[[1L]]$settings$locationLabelProps$getBackgroundColor,
               c(255L, 0L, 0L, 255L))
  expect_error(make(flow_location_label_props = list(background_color = "red",
                                                     getBackgroundColor = "blue")),
               "same field twice")
  expect_error(make(flow_location_label_props = setNames(list(1, 2), c("getSize", "getSize"))),
               "unique non-empty")
  expect_error(make(flow_location_label_props = list(size = 1, getSize = 2)),
               "same field twice")
  expect_warning(make(flow_overlap = "non-accumulating", flow_blend = FALSE),
                 "overridden")

  map <- make() |>
    set_flowmap_settings("a", "overlap", "non-accumulating") |>
    set_flowmap_settings("a", "wrap_longitude", TRUE) |>
    set_flowmap_settings("a", "location_label_props",
                         list(color = "red", size = 14))
  settings <- map$x$flowmaps[[1L]]$settings
  expect_equal(settings$blendingMode, "non-accumulating")
  expect_true(settings$wrapLongitude)
  expect_equal(settings$locationLabelProps$getColor, c(255L, 0L, 0L, 255L))
  expect_equal(settings$locationLabelProps$getSize, 14)
  map <- set_flowmap_settings(map, "a", "blending_mode", "accumulate")
  expect_equal(map$x$flowmaps[[1L]]$settings$blendingMode, "normal")
  map <- set_flowmap_settings(map, "a", "blendingMode", "normal")
  expect_equal(map$x$flowmaps[[1L]]$settings$blendingMode, "normal")
  expect_error(set_flowmap_settings(map, "a", "blendingMode", "multiply"), "one of")
  expect_error(set_flowmap_settings(map, "a", "wrapLongitude", "yes"), "TRUE or FALSE")
  expect_error(set_flowmap_settings(map, "a", "locationLabelProps", list(getText = 1)),
               "Unsupported")
  map <- set_flowmap_settings(map, "a", "locationLabelProps", NULL)
  expect_null(map$x$flowmaps[[1L]]$settings$locationLabelProps)
})

test_that("FlowmapGL standalone blending configures canvas clearing and supports live updates", {
  skip_on_cran()
  skip_if_not_installed("chromote")

  blank_style <- list(
    version = 8,
    sources = structure(list(), names = character(0)),
    layers = list(list(
      id = "bg", type = "background",
      paint = list(`background-color` = "#e5e5e5")
    ))
  )
  locations <- data.frame(
    id = c("a", "b"), name = c("East", "West"), code = c("EE", "WW"),
    lat = c(40.75, 40.75), lon = c(-74.01, -73.98)
  )
  flows <- data.frame(origin = "a", dest = "b", count = 3)
  map <- maplibre(style = blank_style, center = c(-73.98, 40.75), zoom = 11) |>
    add_flowmap(
      id = "flows", locations = locations, flows = flows,
      flow_overlap = "non-accumulating",
      flow_wrap_longitude = TRUE,
      flow_location_labels_enabled = TRUE,
      flow_location_label_props = list(
        size = 13, color = "#ff0000", collision_enabled = TRUE
      ),
      flow_scale_lock = FALSE,
      flow_scale_domains = list(flow_magnitude = c(0, 50)),
      flow_clustering_enabled = FALSE, tooltip = FALSE
    ) |>
    add_flowmap_legend("flows", position = "bottom-left")

  dir <- tempfile("mapgl-flowmap-95-browser-")
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  path <- file.path(dir, "map.html")
  htmlwidgets::saveWidget(map, path, selfcontained = FALSE)

  b <- tryCatch(chromote::ChromoteSession$new(), error = function(e) NULL)
  if (is.null(b)) skip("chromote could not start a browser")
  on.exit(b$close(), add = TRUE)
  b$Emulation$setDeviceMetricsOverride(
    width = 1000, height = 700, deviceScaleFactor = 1, mobile = FALSE
  )
  js <- function(code) {
    out <- b$Runtime$evaluate(
      paste0("JSON.stringify((function() {", code, "})())"),
      returnByValue = TRUE
    )
    if (is.null(out$result$value) || identical(out$result$value, "null")) return(NULL)
    jsonlite::fromJSON(out$result$value, simplifyVector = TRUE)
  }
  wait_for <- function(code, timeout = 30) {
    until <- Sys.time() + timeout
    repeat {
      if (isTRUE(tryCatch(js(code), error = function(e) FALSE))) return(TRUE)
      if (Sys.time() > until) return(FALSE)
      Sys.sleep(0.25)
    }
  }
  b$Page$addScriptToEvaluateOnNewDocument(source = paste0(
    "window._flowmapDebugErrors=[];",
    "window.addEventListener('error',e=>window._flowmapDebugErrors.push(e.message+' '+(e.error?.stack||'')));",
    "window.addEventListener('unhandledrejection',e=>window._flowmapDebugErrors.push(String(e.reason)));",
    "const orig=console.error;console.error=function(...args){window._flowmapDebugErrors.push(args.join(' '));orig.apply(console,args);};"
  ))
  b$Page$navigate(paste0("file://", path))
  ready <- wait_for(
    "var m=document.querySelector('.html-widget')?.map;
     return !!(m && m._deckgl && m._mapglFlowmapLayers?.[0]?.state?.dataProvider);"
  )
  if (!ready) {
    diagnostic <- tryCatch(js(
      "var e=document.querySelector('.html-widget'),m=e?.map;
       return {widget:!!e,map:!!m,body:e?.innerText?.slice(0,700),
         readyState:document.readyState,
         maplibre:typeof window.maplibregl,
         widgets:typeof window.HTMLWidgets,
         bundle:typeof window.FlowmapGL,
         canvasHelpers:window.FlowmapGL && [
           typeof window.FlowmapGL.getFlowmapCanvasEffects,
           typeof window.FlowmapGL.getFlowmapCanvasStyle
         ],
         deck:!!m?._deckgl,layers:m?._mapglFlowmapLayers?.map(l=>({
           id:l.id,hasState:!!l.state,hasProvider:!!l.state?.dataProvider
         })),errors:window._flowmapDebugErrors||[]};"
    ), error = function(e) list(evaluationError = conditionMessage(e)))
    stop(paste("FlowmapGL 9.5 failed to initialize:", jsonlite::toJSON(
      diagnostic, auto_unbox = TRUE
    )))
  }
  initial <- js(
    "var m=document.querySelector('.html-widget').map;
     var p=m._mapglFlowmapLayers[0].props;
     return {
       blendingMode:p.blendingMode,
       wrapLongitude:p.wrapLongitude,
       size:p.locationLabelProps.getSize,
       getColor:p.locationLabelProps.getColor,
       collision:p.locationLabelProps.collisionEnabled,
       css:m._deckCanvas.style.mixBlendMode,
       effects:(m._deckgl.props.effects||[]).map(function(x){return x.id;}),
       legends:(m._deckgl.props.widgets||[]).map(function(w){return w.id;})
     };"
  )
  expect_equal(initial$blendingMode, "non-accumulating")
  expect_true(initial$wrapLongitude)
  expect_equal(initial$size, 13)
  expect_equal(as.integer(initial$getColor), c(255L, 0L, 0L, 255L))
  expect_true(initial$collision)
  expect_equal(initial$css, "darken")
  expect_true("flowmap-canvas-clear" %in% initial$effects)
  expect_true("mapgl-flowmap-legend-flows" %in% initial$legends)

  # The built-in legend lock button must change the canonical FlowmapLayer
  # and lock to the configured domains, also after unlocking and relocking.
  toggle <- function(locked) {
    js(paste0(
      "var m=document.querySelector('.html-widget').map;
       var w=(m._deckgl.props.widgets||[]).find(x=>x.id==='mapgl-flowmap-legend-flows');
       if(!w)return false;
       w.props.onToggleLock(", tolower(locked), ");
       return m._flowmapsConfig[0].settings.scaleLock.enabled;"
    ))
  }
  expect_true(toggle(TRUE))
  expect_true(wait_for(
    "var m=document.querySelector('.html-widget').map;
     var l=m._mapglFlowmapLayers[0];
     return l.props.scaleLock.enabled === true &&
       l.state.lockedScaleDomains && l.state.lockedScaleDomains.flowMagnitude[1] === 50;"
  ))
  expect_false(toggle(FALSE))
  expect_true(toggle(TRUE))
  expect_true(wait_for(
    "var m=document.querySelector('.html-widget').map;
     var l=m._mapglFlowmapLayers[0];
     return l.props.scaleLock.enabled === true &&
       l.props.scaleLock.domains.flowMagnitude[1] === 50 &&
       l.state.lockedScaleDomains.flowMagnitude[1] === 50;"
  ))

  # Shiny updates of the domains keep the lock state, and vice versa.
  js("var m=document.querySelector('.html-widget').map;
      return MapGLFlowmapPlugin.setSettings(m, 'flows', {scaleDomains:{flowMagnitude:[0,80]}});")
  expect_true(wait_for(
    "var m=document.querySelector('.html-widget').map;
     var l=m._mapglFlowmapLayers[0];
     return l.props.scaleLock.enabled === true &&
       l.state.lockedScaleDomains.flowMagnitude[1] === 80;"
  ))
  js("var m=document.querySelector('.html-widget').map;
      return MapGLFlowmapPlugin.setSettings(m, 'flows', {scaleLock:false});")
  expect_true(wait_for(
    "var m=document.querySelector('.html-widget').map;
     var p=m._mapglFlowmapLayers[0].props;
     return p.scaleLock.enabled === false && p.scaleLock.domains.flowMagnitude[1] === 80;"
  ))

  # A new label column must reach FlowmapGL's label data, not only its props.
  expect_true(wait_for(
    "var m=document.querySelector('.html-widget').map;
     var labels=m._mapglFlowmapLayers[0].state.layersData.locationLabels||[];
     return labels.indexOf('East') >= 0;"
  ))
  js("var m=document.querySelector('.html-widget').map;
      return MapGLFlowmapPlugin.setSettings(m, 'flows', {locationLabelColumn:'code'});")
  expect_true(wait_for(
    "var m=document.querySelector('.html-widget').map;
     var labels=m._mapglFlowmapLayers[0].state.layersData.locationLabels||[];
     return labels.indexOf('EE') >= 0 && labels.indexOf('East') < 0;"
  ))

  js("var m=document.querySelector('.html-widget').map;
      return MapGLFlowmapPlugin.setSettings(m, 'flows', {blendingMode:'normal'});")
  expect_true(wait_for(
    "var m=document.querySelector('.html-widget').map;
     return m._deckCanvas.style.mixBlendMode === 'multiply' &&
       !(m._deckgl.props.effects||[]).some(function(x){return x.id==='flowmap-canvas-clear';});"
  ))
  js("var m=document.querySelector('.html-widget').map;
      return MapGLFlowmapPlugin.setSettings(m, 'flows', {
        blendingMode:'non-accumulating', wrapLongitude:false,
        locationLabelProps:{getSize:20,getColor:[1,2,3,255]}
      });")
  expect_true(wait_for(
    "var m=document.querySelector('.html-widget').map;
     var p=m._mapglFlowmapLayers[0].props;
     return m._deckCanvas.style.mixBlendMode === 'darken' &&
       p.wrapLongitude === false && p.locationLabelProps.getSize === 20 &&
       (m._deckgl.props.effects||[]).some(function(x){return x.id==='flowmap-canvas-clear';});"
  ))
})

test_that("FlowmapGL runtime updates work with clustering, cleared domains and time zero", {
  blank_style <- list(
    version = 8,
    sources = structure(list(), names = character(0)),
    layers = list(list(
      id = "bg", type = "background",
      paint = list(`background-color` = "#e5e5e5")
    ))
  )
  locations <- data.frame(
    id = c("a", "b", "c"), name = c("Alpha", "Beta", "Gamma"),
    code = c("AA", "BB", "CC"),
    lat = c(40.75, 40.75, 40.80), lon = c(-74.01, -73.95, -73.98)
  )
  # Numeric hours: hour 0 must count as a time, not as a missing one.
  flows <- data.frame(origin = c("a", "b", "a"), dest = c("b", "c", "c"),
                      count = c(20, 5, 9), hour = c(0, 7, 12))
  map <- maplibre(style = blank_style, center = c(-73.98, 40.77), zoom = 11) |>
    add_flowmap(
      "f", locations, flows,
      flow_time_column = "hour", flow_selected_time_range = c(0, 9),
      flow_location_labels_enabled = TRUE,
      flow_scale_domains = list(flow_magnitude = c(0, 80)),
      tooltip = FALSE
    ) |>
    add_flowmap_legend("f")
  page <- flowmap_browser(map)

  expect_true(page$wait_for(
    "var l=m._mapglFlowmapLayers[0];
     return l.props.clusteringEnabled === true &&
       l.state.layersData.lineAttributes.length === 2;"
  ))

  # Clustering stores names in FlowmapGL's cluster index; a new label column
  # must still reach the labels.
  expect_true(page$wait_for(
    "return m._mapglFlowmapLayers[0].state.layersData.locationLabels.indexOf('Alpha') >= 0;"
  ))
  page$js("return MapGLFlowmapPlugin.setSettings(m, 'f', {locationLabelColumn:'code'});")
  expect_true(page$wait_for(
    "var labels=m._mapglFlowmapLayers[0].state.layersData.locationLabels;
     return labels.indexOf('AA') >= 0 && labels.indexOf('Alpha') < 0;"
  ))

  # Clearing fixed domains while locked freezes the scale at current values.
  expect_true(page$wait_for(
    "return m._mapglFlowmapLayers[0].state.lockedScaleDomains.flowMagnitude[1] === 80;"
  ))
  page$js("return MapGLFlowmapPlugin.setSettings(m, 'f', {scaleDomains:null});")
  expect_true(page$wait_for(
    "var l=m._mapglFlowmapLayers[0];
     return l.props.scaleLock.enabled === true &&
       l.state.lockedScaleDomains.flowMagnitude[1] === 20;"
  ))

  # The rendered legend button toggles the lock.
  clicked <- page$js(
    "var b=Array.from(document.querySelectorAll('button')).find(function(x){
       return /lock/i.test((x.textContent||'')+(x.title||'')+(x.getAttribute('aria-label')||''));
     });
     if(!b)return false; b.click(); return true;"
  )
  expect_true(clicked)
  expect_true(page$wait_for(
    "return m._flowmapsConfig[0].settings.scaleLock.enabled === false &&
       m._mapglFlowmapLayers[0].props.scaleLock.enabled === false;"
  ))
})
