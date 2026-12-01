# Chromium checks for FlowmapGL state that only shows up in the browser:
# serialized Shiny filters, label/tooltip names, and scale-lock captures.

flowmap_edge_map <- function() {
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
  flows <- data.frame(
    origin = c("a", "b", "a"), dest = c("b", "c", "c"),
    count = c(20, 5, 9), day = as.Date(c("2026-11-09", "2026-11-10", "2026-11-11"))
  )
  maplibre(style = blank_style, center = c(-73.98, 40.77), zoom = 11) |>
    add_flowmap(
      "f", locations, flows,
      flow_time_column = "day",
      flow_scale_lock = TRUE,
      flow_location_labels_enabled = TRUE,
      flow_location_label_column = "code",
      flow_hover_to_spotlight = FALSE,
      tooltip = list(location = "{name}", flow = "{origin_name}>{dest_name}")
    ) |>
    add_flowmap_legend("f")
}

# The `filter` that set_flowmap_filter() sends to Shiny, as Shiny's JSON.
flowmap_filter_payload <- function(selected_time_range) {
  sent <- NULL
  proxy <- structure(
    list(id = "map", session = list(sendCustomMessage = function(type, message) {
      sent <<- message
    })),
    class = "maplibre_proxy"
  )
  set_flowmap_filter(proxy, "f", selected_time_range = selected_time_range)
  as.character(shiny:::toJSON(sent$message$filter))
}

test_that("FlowmapGL browser state survives Shiny filters, hiding and lock resets", {
  skip_if_not_installed("shiny")
  page <- flowmap_browser(flowmap_edge_map())
  flows_drawn <- "return m._mapglFlowmapLayers[0].state.layersData.lineAttributes.length"
  set_filter <- function(json) {
    page$js(paste0("MapGLFlowmapPlugin.setFilter(m, 'f', ", json, "); return true;"))
  }

  # The serialized Shiny payloads for several ranges, one range and list().
  set_filter(flowmap_filter_payload(list(
    as.Date(c("2026-11-09", "2026-11-10")), as.Date(c("2026-11-11", "2026-11-12"))
  )))
  expect_true(page$wait_for(paste0(flows_drawn, " === 2;")))
  set_filter(flowmap_filter_payload(as.Date(c("2026-11-10", "2026-11-11"))))
  expect_true(page$wait_for(paste0(flows_drawn, " === 1;")))
  set_filter(flowmap_filter_payload(list()))
  expect_true(page$wait_for(paste0(flows_drawn, " === 3;")))

  # Labels use the label column; tooltips keep the location's own name.
  expect_true(page$wait_for(
    "return m._mapglFlowmapLayers[0].state.layersData.locationLabels.indexOf('AA') >= 0;"
  ))
  tooltip <- "var t=document.querySelector('.mapgl-flowmap-example-tooltip');
    return t && t.style.display!=='none' ? t.innerText : '';"
  # Hover again on each poll: picking needs the layer to be installed.
  expect_true(page$wait_for(paste0(
    "var p=m.project([-74.01,40.75]);
     m.fire('mousemove',{point:p,lngLat:m.unproject(p),originalEvent:{}});
     var s=(function(){", tooltip, "})(); return s==='Alpha';"
  ), timeout = 10))
  page$js("m.fire('mousemove',{point:{x:5,y:5},lngLat:m.unproject([5,5]),originalEvent:{}});
    return true;")

  # The automatic lock keeps its capture while the layer is hidden.
  expect_true(page$wait_for(
    "var d=m._mapglFlowmapLayers[0].state.lockedScaleDomains;
     return !!(d && d.flowMagnitude && d.flowMagnitude[1] === 20);"
  ))
  page$js("MapGLFlowmapPlugin.setVisibility(m, 'f', 'none'); return true;")
  Sys.sleep(0.5)
  set_filter(flowmap_filter_payload(as.Date(c("2026-11-10", "2026-11-11"))))
  Sys.sleep(0.5)
  page$js("MapGLFlowmapPlugin.setVisibility(m, 'f', 'visible'); return true;")
  expect_true(page$wait_for(paste0(flows_drawn, " === 1;")))
  expect_true(page$wait_for(
    "var l=m._mapglFlowmapLayers[0], d=l.state.lockedScaleDomains;
     return l.state.layersData.scaleState.domains.flowMagnitude[1] === 20 &&
       !!(d && d.flowMagnitude[1] === 20);"
  ))

  # Clearing fixed domains in the same frame as a filter change recaptures
  # from the new selection instead of keeping the old limits.
  set_filter(flowmap_filter_payload(list()))
  page$js("MapGLFlowmapPlugin.setSettings(m, 'f', {scaleDomains:{flowMagnitude:[0,80]}});
    return true;")
  expect_true(page$wait_for(
    "return m._mapglFlowmapLayers[0].state.lockedScaleDomains.flowMagnitude[1] === 80;"
  ))
  page$js(paste0(
    "MapGLFlowmapPlugin.setFilter(m, 'f', ",
    flowmap_filter_payload(as.Date(c("2026-11-10", "2026-11-11"))), ");",
    "MapGLFlowmapPlugin.setSettings(m, 'f', {scaleDomains:null}); return true;"
  ))
  expect_true(page$wait_for(
    "var l=m._mapglFlowmapLayers[0], d=l.state.lockedScaleDomains;
     return l.props.scaleLock.enabled === true && !!(d && d.flowMagnitude) &&
       d.flowMagnitude[1] === 5 &&
       l.state.layersData.scaleState.domains.flowMagnitude[1] === 5;"
  ))

  # A capture from an empty selection waits for data instead of leaving the
  # scale adaptive.
  page$js("MapGLFlowmapPlugin.setSettings(m, 'f', {scaleDomains:{flowMagnitude:[0,80]}});
    return true;")
  expect_true(page$wait_for(
    "return m._mapglFlowmapLayers[0].state.lockedScaleDomains.flowMagnitude[1] === 80;"
  ))
  page$js(paste0(
    "MapGLFlowmapPlugin.setFilter(m, 'f', ",
    flowmap_filter_payload(as.Date(c("2027-01-01", "2027-01-02"))), ");",
    "MapGLFlowmapPlugin.setSettings(m, 'f', {scaleDomains:null}); return true;"
  ))
  expect_true(page$wait_for(paste0(flows_drawn, " === 0;")))
  set_filter(flowmap_filter_payload(as.Date(c("2026-11-09", "2026-11-10"))))
  expect_true(page$wait_for(
    "var d=m._mapglFlowmapLayers[0].state.lockedScaleDomains;
     return !!(d && d.flowMagnitude && d.flowMagnitude[1] === 20);"
  ))
  set_filter(flowmap_filter_payload(list()))
  expect_true(page$wait_for(paste0(flows_drawn, " === 3;")))
  expect_true(page$wait_for(
    "return m._mapglFlowmapLayers[0].state.layersData.scaleState.domains.flowMagnitude[1] === 20;"
  ))

  # An unrelated redraw keeps keyboard focus on the legend's lock button.
  focused <- page$js(
    "var w=(m._deckgl.props.widgets||[]).find(function(x){return x.id==='mapgl-flowmap-legend-f';});
     var b=w && w.rootElement && w.rootElement.querySelector('button');
     if(!b) return false; b.focus(); return document.activeElement === b;"
  )
  expect_true(focused)
  page$js("MapGLFlowmapPlugin.setSettings(m, 'f', {opacity:0.5}); return true;")
  Sys.sleep(0.5)
  expect_true(page$js(
    "var w=(m._deckgl.props.widgets||[]).find(function(x){return x.id==='mapgl-flowmap-legend-f';});
     var a=document.activeElement;
     return m._mapglFlowmapLayers[0].props.opacity === 0.5 &&
       !!(w && w.rootElement && w.rootElement.contains(a) && a.tagName === 'BUTTON');"
  ))
})

test_that("FlowmapGL ignores browser updates that would break a shared canvas", {
  locations <- data.frame(id = c("a", "b"), lat = c(40.75, 40.75), lon = c(-74.01, -73.98))
  flows <- data.frame(origin = "a", dest = "b", count = 3)
  map <- suppressWarnings(
    maplibre(center = c(-73.99, 40.75), zoom = 11, style = list(
      version = 8, sources = structure(list(), names = character(0)), layers = list()
    )) |>
      add_flowmap("one", locations, flows, flow_overlap = "non-accumulating", tooltip = FALSE) |>
      add_flowmap("two", locations, flows, flow_overlap = "non-accumulating", tooltip = FALSE)
  )
  page <- flowmap_browser(map)
  expect_true(page$js(
    "MapGLFlowmapPlugin.setSettings(m, 'two', {blendingMode:'normal', opacity:0.4});
     var s=m._flowmapsConfig[1].settings;
     return s.blendingMode === 'non-accumulating' && s.opacity === 0.4;"
  ))
})
