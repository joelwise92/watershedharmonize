# Offline tests: the MTBS perimeter layer and severity image service are
# replaced with local stand-ins.

fire_ws <- function(dir) {
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(0, 0), c(3000, 0), c(3000, 3000), c(0, 3000),
                                             c(0, 0)))), crs = 5070)
  f <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "100301030705", geometry = sq), f, quiet = TRUE)
  f
}

# Two fires: 2021 covers the west half of the watershed and extends 2 km
# beyond it; 2025 is too recent for the severity service
fake_fires <- function(...) {
  poly <- function(x0, x1) sf::st_polygon(list(rbind(c(x0, -500), c(x1, -500), c(x1, 3500),
                                                     c(x0, 3500), c(x0, -500))))
  g <- sf::st_sfc(poly(-2000, 1500), poly(2500, 4000), crs = 5070)
  v <- data.frame(fire_id = c("MT0001", "MT0002"), fire_name = c("ELLIS", "LATE"),
                  fire_type = "Wildfire", irwinid = NA_character_, map_prog = "MTBS",
                  asmnt_type = "Extended", pre_id = "a", post_id = "b", perim_id = "c",
                  comments = NA_character_, year = c(2021, 2025), startmonth = c(7, 8),
                  startday = c(8, 1), acres = c(1155, 400), map_id = 1:2,
                  ig_date = c(20210708, 20250801), dnbr_offst = 10, dnbr_stddv = 20,
                  nodata_threshold = -970, greenness_threshold = -150, low_threshold = 75,
                  moderate_threshold = 300, high_threshold = 580, stringsAsFactors = FALSE)
  sf::st_transform(sf::st_sf(v, geometry = g), 4269)
}

mock_mtbs <- function(env) function(url, dest, ...) {
  env$urls <- c(env$urls, url)
  if (grepl("MapServer/63\\?f=json", url)) {
    writeLines('{"name":"Burned Area Boundaries (All Years)"}', dest)
  } else if (grepl("ImageServer\\?f=json", url)) {
    writeLines('{"name":"MTBS","maxImageWidth" : 4100,"maxImageHeight":15000}', dest)
  } else if (grepl("ImageServer/query", url)) {
    writeLines(paste0('{"features":[', paste0('{"attributes":{"name":"mtbs_CONUS_', 1984:2024,
                                              '","year":', 1984:2024, '}}', collapse = ","),
                      ']}'), dest)
  } else {
    bb <- as.numeric(strsplit(sub(".*bbox=([^&]+)&.*", "\\1", url), ",")[[1]])
    r <- terra::rast(xmin = bb[1], ymin = bb[2], xmax = bb[3], ymax = bb[4], resolution = 30,
                     crs = "EPSG:5070")
    x <- terra::crds(r)[, 1]
    terra::values(r) <- ifelse(x < 750, 4, ifelse(x < 1500, 2, 0))
    terra::writeRaster(r, dest, filetype = "GTiff", datatype = "INT1U", overwrite = TRUE)
  }
  invisible(dest)
}

test_that("get_fires keeps fires touching the watershed and gets severity per year", {
  dir <- withr::local_tempdir()
  env <- new.env(); env$urls <- character(0)
  local_mocked_bindings(fetch_file = mock_mtbs(env), arcgis_features = fake_fires)
  ws <- fire_ws(dir)
  args <- list(ws, out_dir = file.path(dir, "f"), meta_dir = file.path(dir, "m"),
               log_path = file.path(dir, "log.csv"))
  expect_message(out <- do.call(get_fires, args), "no 2025 mosaic yet")
  expect_named(out, c("perimeters", "severity_2021"))
  exp_url <- env$urls[grepl("exportImage", env$urls)]
  expect_length(exp_url, 1)
  expect_match(exp_url, "bboxSR=5070&imageSR=5070&size=120,120")   # 3000 m + 2 x 300 m, 30 m cells
  expect_match(exp_url, "year%3D2021")
  expect_equal(terra::res(terra::rast(out[["severity_2021"]])), c(30, 30))
  log <- read.csv(file.path(dir, "log.csv"))
  expect_equal(log$layer, "fire")
  expect_match(log$version, "2 fire\\(s\\), years 2021, 2025; severity mosaics held 1984-2024")

  # Second call: nothing new is requested (2025 still has no severity)
  env$urls <- character(0)
  local_mocked_bindings(fetch_file = mock_mtbs(env), arcgis_features = function(...) stop("no"))
  expect_message(do.call(get_fires, c(args, list(severity = FALSE))), "Using existing MTBS")
  expect_length(env$urls, 0)

  # Year limits
  local_mocked_bindings(fetch_file = mock_mtbs(env), arcgis_features = fake_fires)
  only <- get_fires(ws, end_year = 2022, out_dir = file.path(dir, "f2"),
                    meta_dir = file.path(dir, "m"), log_path = file.path(dir, "log.csv"))
  expect_equal(nrow(sf::st_read(only[["perimeters"]], quiet = TRUE)), 1)
})

test_that("harmonize_fires clips, renames, grids, labels, and tabulates", {
  dir <- withr::local_tempdir()
  env <- new.env(); env$urls <- character(0)
  local_mocked_bindings(fetch_file = mock_mtbs(env), arcgis_features = fake_fires)
  ws <- fire_ws(dir)
  raw <- suppressMessages(get_fires(ws, out_dir = file.path(dir, "f"),
                                    meta_dir = file.path(dir, "m"),
                                    log_path = file.path(dir, "log.csv")))
  out <- harmonize_fires(raw, ws, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  expect_named(out, c("fires", "fire_severity_2021", "fire_severity_summary"))

  f <- sf::st_read(out[["fires"]], quiet = TRUE)
  expect_equal(f$fire_name, c("ELLIS", "LATE"))
  expect_equal(f$fire_area_km2[1], 1155 * 0.0040468564224, tolerance = 1e-9)
  expect_equal(f$area_in_watershed_km2, c(1.5 * 3, 0.5 * 3), tolerance = 1e-3)
  expect_true(all(c("fire_year", "dnbr_high_threshold", "irwin_id") %in% names(f)))
  expect_false("ig_date" %in% names(f))

  r <- terra::rast(out[["fire_severity_2021"]])
  expect_equal(terra::res(r), c(10, 10))
  code_at <- function(x, y) unname(terra::values(r)[terra::cellFromXY(r, cbind(x, y)), 1])
  expect_equal(code_at(300, 1500), 4)
  expect_equal(code_at(1000, 1500), 2)
  expect_equal(code_at(2500, 1500), 0)
  expect_equal(as.character(terra::extract(r, cbind(300, 1500))[[1]]), "High")

  s <- read.csv(out[["fire_severity_summary"]])
  expect_equal(s$class_name[s$class_code == 4], "High")
  expect_equal(s$area_km2[s$class_code == 4], 0.75 * 3, tolerance = 0.01)
  expect_equal(sum(s$percent_of_watershed), 100, tolerance = 0.01)

  dict <- read.csv(build_data_dictionary(as.list(out), out_file = file.path(dir, "dict.csv")))
  expect_true(all(c("fire_name", "area_in_watershed_km2", "fire_severity_2021",
                    "percent_of_watershed") %in% dict$variable))
  t <- watershedharmonize:::eml_attribute_table(dict, "fire_severity_2021", TRUE)
  expect_equal(t$cls, "factor")
  expect_equal(nrow(t$codes), 7)
})

test_that("a watershed with no fires gives an empty perimeter layer and no severity", {
  dir <- withr::local_tempdir()
  env <- new.env(); env$urls <- character(0)
  local_mocked_bindings(fetch_file = mock_mtbs(env),
                        arcgis_features = function(...) fake_fires()[0, ])
  ws <- fire_ws(dir)
  raw <- suppressMessages(get_fires(ws, out_dir = file.path(dir, "f"),
                                    meta_dir = file.path(dir, "m"),
                                    log_path = file.path(dir, "log.csv")))
  expect_named(raw, "perimeters")
  expect_false(any(grepl("ImageServer", env$urls)))
  out <- harmonize_fires(raw, ws, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  expect_named(out, "fires")
  expect_equal(nrow(sf::st_read(out[["fires"]], quiet = TRUE)), 0)
})
