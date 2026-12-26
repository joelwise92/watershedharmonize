# Offline tests. Downloads are replaced with small local files.

sq <- function(crs = 5070) {
  sf::st_sfc(sf::st_polygon(list(rbind(c(0, 0), c(200, 0), c(200, 200), c(0, 200), c(0, 0)))),
             crs = crs)
}

test_that("huc12s_in checks the code and keeps only HUC12s inside it", {
  expect_error(huc12s_in("1003"), "8-digit")
  outer <- sf::st_sf(huc8 = "10030103", geometry = sq(4326))
  inner <- sf::st_sf(huc12 = c("100301030802", "100301030801", "100301040101", "100301030801"),
                     name = c("B", "A", "Neighbor", "A"), states = "MT", areasqkm = 1,
                     geometry = rep(sq(4326), 4))
  local_mocked_bindings(
    get_huc = function(AOI = NULL, id = NULL, type) if (is.null(id)) inner else outer,
    .package = "nhdplusTools")
  hu <- huc12s_in("10030103")
  expect_equal(hu$huc12, c("100301030801", "100301030802"))
  expect_named(hu, c("huc12", "name", "states", "areasqkm"))
})

test_that("build_watershed records a failed layer and finishes the rest", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(
    get_watershed = function(huc12, out_dir, log_path, ...) {
      dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
      f <- file.path(out_dir, paste0("wbd_huc12_", huc12, ".gpkg"))
      sf::st_write(sf::st_sf(huc12 = huc12, name = "Test Creek", states = "MT", areasqkm = 0.04,
                             tohuc = "999999999998",
                             loaddate = as.POSIXct("2024-05-01", tz = "UTC"), geometry = sq()),
                   f, quiet = TRUE)
      log_retrieval("watershed_boundary", "test", "x", "1", f, log_path)
      f
    },
    get_dem = function(ws, out_dir, meta_dir, log_path, ...) {
      dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
      f <- file.path(out_dir, "dem.tif")
      terra::writeRaster(terra::rast(xmin = 0, xmax = 200, ymin = 0, ymax = 200, resolution = 10,
                                     crs = "EPSG:5070", vals = 1000 + 1:400), f)
      log_retrieval("dem", "test", "x", "1", f, log_path)
      f
    },
    get_soils = function(...) stop("Soil Data Access is down"))

  expect_message(
    res <- build_watershed("999999999999", project_dir = dir, layers = c("dem", "soils")),
    "soils failed: Soil Data Access is down")
  expect_equal(names(res$failed), "soils")
  expect_named(res$files, c("watershed_boundary", "dem"))
  expect_true(all(file.exists(unlist(res$metadata))))
  expect_equal(basename(res$metadata$catalog), "layer_catalog_999999999999.csv")
  expect_equal(basename(res$metadata$map), "map_999999999999.png")
  dict <- read.csv(res$metadata$dictionary)
  expect_true("elevation_m" %in% dict$variable)
  expect_null(res$metadata$eml)
  expect_error(build_watershed("999999999999", project_dir = dir, layers = "lidar"), "Unknown layer")
})

test_that("build_watersheds keeps going and saves a summary", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(build_watershed = function(huc12, ...) {
    if (huc12 == "000000000003") stop("boundary service down")
    list(huc12 = huc12, failed = if (huc12 == "000000000002") c(precip = "no Atlas 14") else character(0))
  })
  s <- suppressMessages(build_watersheds(c("000000000001", "000000000002", "000000000003"),
                                         project_dir = dir, layers = "dem"))
  expect_equal(s$status, c("complete", "partial", "failed"))
  expect_equal(s$failed_layers, c("", "precip", "all"))
  expect_match(s$message[3], "boundary service down")
  expect_true(file.exists(file.path(dir, "4_product", "build_summary.csv")))
})

test_that("build_watersheds checks codes and the LANDFIRE email before starting", {
  expect_error(build_watersheds(c("100301030801", "1003"), layers = "dem"), "Not 12-, 10-, or 8-digit")
  expect_error(build_watersheds("100301030801", layers = "forest", email = ""), "LANDFIRE_EMAIL")
})

test_that("final files are named the way the data dictionary expects", {
  f <- watershedharmonize:::dictionary_files(list(
    watershed_boundary = "ws.gpkg", dem = "dem.tif",
    soils = c(soil_kw = "kw.tif", soil_kf = "kf.tif")))
  expect_named(f, c("watershed_boundary", "dem", "soil_kw", "soil_kf"))
})

test_that("per-watershed logs from a parallel build are merged into the project log", {
  dir <- withr::local_tempdir()
  main <- file.path(dir, "retrieval_log.csv")
  old <- data.frame(layer = c("dem", "streams"), source = "s", url = "u", version = "v",
                    file = c("a.tif", "b.gpkg"), retrieved = "2026-12-01 10:00:00 MST", md5 = "x")
  utils::write.table(old, main, sep = ",", row.names = FALSE)
  own <- file.path(dir, c("retrieval_log_1.csv", "retrieval_log_2.csv"))
  for (k in 1:2) {
    file.copy(main, own[k])
    add <- old[1, ]; add$file <- paste0("new_", k, ".tif")
    utils::write.table(add, own[k], sep = ",", row.names = FALSE, col.names = FALSE, append = TRUE)
  }
  expect_equal(merge_logs(main, own, n_before = 2), 2L)
  d <- utils::read.csv(main)
  expect_equal(d$file, c("a.tif", "b.gpkg", "new_1.tif", "new_2.tif"))
  expect_false(any(file.exists(own)))
  # Nothing new: the project log is unchanged
  file.copy(main, own[1])
  expect_equal(merge_logs(main, own[1], n_before = 4), 0L)
  expect_equal(nrow(utils::read.csv(main)), 4)
})

test_that("downloads land whole or not at all", {
  dir <- withr::local_tempdir()
  src <- file.path(dir, "src.txt"); writeLines(c("one", "two"), src)
  dest <- file.path(dir, "out", "copy.txt"); dir.create(dirname(dest))
  download_atomic(paste0("file://", src), dest)
  expect_equal(readLines(dest), c("one", "two"))
  expect_length(list.files(dirname(dest), "\\.part"), 0)
  expect_error(suppressWarnings(download_atomic(paste0("file://", file.path(dir, "none.txt")), dest)))
  expect_equal(readLines(dest), c("one", "two"))             # the good copy survives a failed retry
  expect_length(list.files(dirname(dest), "\\.part"), 0)
})
