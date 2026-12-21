
test_that("a HUC10 is fetched as one watershed and carries its code as huc12", {
  dir <- withr::local_tempdir()
  env <- new.env()
  local_mocked_bindings(.package = "nhdplusTools", get_huc = function(id, type, ...) {
    env$type <- type
    sq <- function(x0) sf::st_polygon(list(rbind(c(x0, 46), c(x0 + 0.1, 46), c(x0 + 0.1, 46.1),
                                                 c(x0, 46.1), c(x0, 46))))
    sf::st_sf(huc10 = id, name = "Eagle Creek", states = "MT", areasqkm = 400,
              loaddate = as.POSIXct("2025-01-01"), geometry = sf::st_sfc(sq(-111), crs = 4326))
  })
  f <- get_watershed("1003010307", out_dir = dir, log_path = file.path(dir, "log.csv"))
  expect_equal(env$type, "huc10")
  expect_match(basename(f), "^wbd_huc10_1003010307\\.gpkg$")
  ws <- sf::st_read(f, quiet = TRUE)
  expect_equal(ws$huc12, "1003010307")
  expect_equal(watershedharmonize:::map_title(ws), "Eagle Creek (HUC10 1003010307)")
  expect_error(get_watershed("10030103071"), "12-, 10-, or 8-digit")
})
