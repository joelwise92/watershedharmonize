# Offline tests: input checks and reuse of an existing download.

test_that("a HUC12 code must be 12 digits given as text", {
  expect_error(get_watershed(100301030801), "given as text")
  expect_error(get_watershed("10030103080"), "12-, 10-, or 8-digit")
  expect_error(get_watershed(c("100301030801", "100301030802")), "one 12-, 10-, or 8-digit")
})

test_that("an existing download is reused without contacting the service", {
  dir <- withr::local_tempdir()
  f <- file.path(dir, "wbd_huc12_100301030801.gpkg")
  sq <- sf::st_polygon(list(rbind(c(0, 0), c(1, 0), c(1, 1), c(0, 1), c(0, 0))))
  sf::st_write(sf::st_sf(huc12 = "100301030801", geometry = sf::st_sfc(sq, crs = 4269)),
               f, quiet = TRUE)
  log_file <- file.path(dir, "log.csv")

  expect_message(out <- get_watershed("100301030801", out_dir = dir, log_path = log_file),
                 "existing watershed download")
  expect_equal(out, f)
  expect_false(file.exists(log_file))   # nothing new was downloaded or logged
})

test_that("harmonize_watershed reprojects and keeps the attributes", {
  dir <- withr::local_tempdir()
  sq <- sf::st_polygon(list(rbind(c(-111, 46.9), c(-110.9, 46.9), c(-110.9, 47),
                                  c(-111, 47), c(-111, 46.9))))
  ws <- sf::st_sf(huc12 = "100301030801", name = "Test", geometry = sf::st_sfc(sq, crs = 4269))
  f <- file.path(dir, "wbd.gpkg"); sf::st_write(ws, f, quiet = TRUE)

  out <- harmonize_watershed(f, crs = 5070, out_dir = file.path(dir, "clipped"))
  expect_equal(basename(out), "watershed_100301030801.gpkg")
  r <- sf::st_read(out, quiet = TRUE)
  expect_equal(sf::st_crs(r)$epsg, 5070L)
  expect_equal(r$name, "Test")
})
