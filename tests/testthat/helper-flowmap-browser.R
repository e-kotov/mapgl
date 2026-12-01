# Open a saved widget in headless Chromium and return small JS helpers.
# Skips the calling test when chromote or a browser is unavailable.
flowmap_browser <- function(map, env = parent.frame()) {
  skip_on_cran()
  skip_if_not_installed("chromote")
  dir <- tempfile("mapgl-flowmap-browser-")
  dir.create(dir)
  withr::defer(unlink(dir, recursive = TRUE), envir = env)
  path <- file.path(dir, "map.html")
  htmlwidgets::saveWidget(map, path, selfcontained = FALSE)
  b <- tryCatch(chromote::ChromoteSession$new(), error = function(e) NULL)
  if (is.null(b)) skip("chromote could not start a browser")
  withr::defer(b$close(), envir = env)
  b$Emulation$setDeviceMetricsOverride(
    width = 1000, height = 700, deviceScaleFactor = 1, mobile = FALSE
  )
  js <- function(code) {
    out <- b$Runtime$evaluate(paste0(
      "JSON.stringify((function() {",
      "var m=document.querySelector('.html-widget').map;", code, "})())"
    ), returnByValue = TRUE)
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
  b$Page$navigate(paste0("file://", path))
  ready <- wait_for(
    "return !!(m && m.loaded() && m._deckgl && m._mapglFlowmapLayers?.[0]?.state?.layersData);"
  )
  if (!ready) stop("FlowmapGL did not initialize in Chromium.")
  list(js = js, wait_for = wait_for)
}
