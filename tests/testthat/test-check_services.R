test_that("each kind of reply is judged up or down, with a reason", {
  dir <- withr::local_tempdir()
  w <- function(name, txt) { f <- file.path(dir, name); writeLines(txt, f); paste0("file://", f) }
  good  <- w("good.json", '{"currentVersion": 11.1, "layers": []}')
  bad   <- w("bad.json", '{"error": {"code": 500, "message": "Unable to complete operation."}}')
  html  <- w("page.html", "<html><body>Service Unavailable</body></html>")
  r <- terra::rast(nrows = 2, ncols = 2, vals = 1:4); tif <- file.path(dir, "x.tif")
  terra::writeRaster(r, tif)
  fake <- data.frame(layer = c("a", "b", "c", "d", "e", "f"),
                     service = c("good", "error", "html", "page", "missing", "cog"),
                     kind = c("json", "json", "json", "page", "page", "cog"),
                     url = c(good, bad, html, html, paste0("file://", file.path(dir, "none.json")), tif),
                     stringsAsFactors = FALSE)
  local_mocked_bindings(service_list = function() fake)
  s <- check_services(quiet = TRUE)
  expect_named(s, c("layer", "service", "status", "seconds", "detail", "url"))
  expect_equal(s$status, c("up", "down", "down", "up", "down", "up"))
  expect_match(s$detail[2], "service error: Unable to complete operation")
  expect_match(s$detail[3], "not JSON")
  expect_false(is.na(s$detail[5]))
  expect_true(all(is.na(s$detail[s$status == "up"])))
  expect_message(check_services(c("a", "b")), "1 of 2 service\\(s\\) up; down: b")
  expect_error(check_services("nope"), "No service is listed for layer\\(s\\): nope")
})

test_that("checking named layers also checks the boundary service", {
  local_mocked_bindings(probe_service = function(kind, url, timeout_s) NULL)
  expect_equal(unique(check_services("dem", quiet = TRUE)$layer), c("watershed", "dem"))
})

test_that("every build layer that downloads has a service to check", {
  sv <- service_list()
  expect_true(all(c("watershed", "dem", "streams", "roads", "roads_tiger", "roads_blm", "ownership",
                    "landcover", "soils", "precip", "forest", "disturbance", "gauges",
                    "climate_gridmet", "climate_terraclimate", "fire", "snotel", "waterbodies",
                    "wetlands", "dams", "geology", "water_quality") %in% sv$layer))
  expect_true(all(sv$kind %in% c("json", "page", "cog")))
  expect_true(all(grepl("^https?://", sv$url)))
})
