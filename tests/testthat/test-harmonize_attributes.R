make_layer <- function(dir) {
  pts <- sf::st_sfc(sf::st_point(c(0, 0)), sf::st_point(c(1, 1)), crs = 5070)
  v <- sf::st_sf(
    elev_cm  = c(164800, -9998),              # cm, with the NHDPlus NoData code
    fdate    = c(1329264000000, 1329264000000), # milliseconds since 1970
    name_src = c("Tenderfoot Creek", NA),
    dropme   = c(1, 2),
    geometry = pts)
  f <- file.path(dir, "layer.gpkg")
  sf::st_write(v, f, quiet = TRUE)
  f
}

make_crosswalk <- function(dir, extra = NULL) {
  cw <- data.frame(
    layer = "test",
    source_attribute = c("elev_cm", "fdate", "name_src", "dropme"),
    keep = c("TRUE", "TRUE", "TRUE", "FALSE"),
    harmonized_name = c("elev_m", "feature_date", "stream_name", ""),
    source_units = c("cm", "milliseconds since 1970", "", ""),
    units = c("m", "date", "", ""),
    multiply_by = c("0.01", "", "", ""),
    nodata_source = c("-9998", "", "", ""),
    description = "")
  if (!is.null(extra)) cw <- rbind(cw, extra)
  f <- file.path(dir, "crosswalk.csv")
  write.csv(cw, f, row.names = FALSE, na = "")
  f
}

test_that("kept attributes are renamed, converted, and NoData becomes NA", {
  dir <- withr::local_tempdir()
  out <- harmonize_attributes(make_layer(dir), "test", make_crosswalk(dir),
                              out_dir = file.path(dir, "out"))
  r <- sf::st_read(out, quiet = TRUE)

  expect_setequal(setdiff(names(r), attr(r, "sf_column")),
                  c("elev_m", "feature_date", "stream_name"))
  expect_equal(r$elev_m, c(1648, NA))
  expect_equal(r$feature_date, as.Date(c("2012-02-15", "2012-02-15")))
  expect_equal(r$stream_name, c("Tenderfoot Creek", NA))
})

test_that("a crosswalk attribute missing from the data stops with a clear error", {
  dir <- withr::local_tempdir()
  extra <- data.frame(layer = "test", source_attribute = "renamed_by_provider",
                      keep = "TRUE", harmonized_name = "x", source_units = "",
                      units = "", multiply_by = "", nodata_source = "", description = "")
  expect_error(harmonize_attributes(make_layer(dir), "test", make_crosswalk(dir, extra),
                                    out_dir = file.path(dir, "out")),
               "not found in test: renamed_by_provider")
})

test_that("an unknown layer name stops instead of writing an empty layer", {
  dir <- withr::local_tempdir()
  expect_error(harmonize_attributes(make_layer(dir), "nope", make_crosswalk(dir),
                                    out_dir = file.path(dir, "out")),
               "no attributes marked keep = TRUE")
})

test_that("the default crosswalk keeps the pilot's six watershed attributes", {
  cw <- read.csv(crosswalk_path())
  kept <- cw$harmonized_name[cw$layer == "watershed_boundary" & cw$keep]
  expect_setequal(kept, c("wbd_load_date", "area_km2", "states", "huc12",
                          "watershed_name", "downstream_huc12"))
})
