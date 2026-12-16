# Weight helpers on a 4 x 4 grid with known disturbance histories.

grid4 <- function(vals) {
  r <- terra::rast(xmin = 0, xmax = 40, ymin = 0, ymax = 40, resolution = 10, crs = "EPSG:5070")
  terra::values(r) <- vals
  r
}

write_dist <- function(dir) {
  # Cells are filled row by row from the top. Cell 16 is outside the watershed.
  fire    <- c(2024, 2024, 2024, 2019,  NA,   NA, NA, 2010,  NA, NA, NA, NA,  NA, NA, NA, NA)
  harvest <- c(  NA,   NA,   NA,   NA, 2023,  NA, NA,   NA,  NA, NA, NA, NA,  NA, NA, NA, NA)
  insect  <- c(  NA,   NA,   NA,   NA,   NA, 2015, NA, 2020,  NA, NA, NA, NA,  NA, NA, NA, NA)
  sev     <- c(   3,    2,    1,    2,    0,    0, NA,    0,  NA, NA, NA, NA,  NA, NA, NA, NA)
  count   <- c(   1,    1,    1,    1,    1,    1,  0,    2,   0,  0,  0,  0,   0,  0,  0, NA)
  files <- c(dist_last_fire_year = fire, dist_last_harvest_year = harvest,
             dist_last_insect_year = insect, dist_last_severity = sev, dist_count = count)
  out <- character(0)
  for (nm in c("dist_last_fire_year", "dist_last_harvest_year", "dist_last_insect_year",
               "dist_last_severity", "dist_count")) {
    v <- list(dist_last_fire_year = fire, dist_last_harvest_year = harvest,
              dist_last_insect_year = insect, dist_last_severity = sev, dist_count = count)[[nm]]
    f <- file.path(dir, paste0(nm, ".tif")); terra::writeRaster(grid4(v), f)
    out[nm] <- f
  }
  out
}

table_ok <- function() data.frame(
  type      = c("undisturbed", "fire", "fire", "fire", "fire", "harvest", "insect"),
  severity  = c("any", "3", "2", "any", "any", "any", "any"),
  years_min = c(NA, 0, 0, 0, 3, 0, 0),
  years_max = c(NA, 2, 2, 2, NA, NA, NA),
  c_factor  = c(0.002, 0.30, 0.15, 0.05, 0.01, 0.04, 0.008),
  source    = "test")

test_that("the template is blank and refuses to run until filled", {
  t <- read.csv(disturbance_weight_template(), colClasses = "character", na.strings = "")
  expect_true(all(is.na(t$c_factor)))
  expect_equal(sum(t$type == "undisturbed"), 1)
  expect_error(watershedharmonize:::read_weight_table(disturbance_weight_template()),
               "Fill in c_factor")
})

test_that("each cell gets the right C value", {
  dir <- withr::local_tempdir()
  d <- write_dist(dir)
  out <- suppressMessages(disturbance_weight(d, table_ok(), out_file = file.path(dir, "w.tif")))
  w <- terra::values(terra::rast(out))[, 1]
  expect_equal(w[1], 0.30, tolerance = 1e-6)   # high-severity fire, 0 years
  expect_equal(w[2], 0.15, tolerance = 1e-6)   # moderate, 0 years
  expect_equal(w[3], 0.05, tolerance = 1e-6)   # low: no exact row, so 'any'
  expect_equal(w[4], 0.01, tolerance = 1e-6)   # 5 years since fire
  expect_equal(w[5], 0.04, tolerance = 1e-6)   # harvest
  expect_equal(w[6], 0.008, tolerance = 1e-6)  # insects
  expect_equal(w[7], 0.002, tolerance = 1e-6)  # undisturbed
  expect_equal(w[8], 0.01, tolerance = 1e-6)   # fire 2010 and insects 2020: the higher C wins
  expect_true(is.na(w[16]))                    # outside the watershed
})

test_that("missing cases, bad values, and bad inputs stop with clear messages", {
  dir <- withr::local_tempdir()
  d <- write_dist(dir)
  t <- table_ok(); t <- t[t$type != "harvest", ]
  expect_error(suppressMessages(disturbance_weight(d, t, out_file = file.path(dir, "w.tif"))),
               "harvest, severity 0, 1 years since")
  t <- table_ok(); t$c_factor[2] <- 1.5
  expect_error(disturbance_weight(d, t), "at most 1")
  expect_error(disturbance_weight(d[1:3], table_ok()), "missing")
  expect_error(suppressMessages(disturbance_weight(d, table_ok(), reference_year = 2020)),
               "after reference_year")
})

test_that("cover_weight scales linearly and fills non-forest", {
  dir <- withr::local_tempdir()
  cc  <- grid4(c(0, 25, 50, 75, rep(NA, 12)))
  dem <- grid4(c(rep(1000, 15), NA))
  cf <- file.path(dir, "cc.tif"); terra::writeRaster(cc, cf)
  df <- file.path(dir, "dem.tif"); terra::writeRaster(dem, df)
  out <- cover_weight(cf, df, w_full_cover = 0.2, w_no_cover = 1, nonforest_weight = 0.5,
                      out_file = file.path(dir, "w.tif"))
  w <- terra::values(terra::rast(out))[, 1]
  expect_equal(w[1:4], c(1, 0.8, 0.6, 0.4), tolerance = 1e-6)
  expect_equal(w[5], 0.5, tolerance = 1e-6)
  expect_true(is.na(w[16]))
  expect_error(cover_weight(cf, df, w_full_cover = 0), "greater than 0")
})

test_that("a weight raster plugs into connectivity_index", {
  dir <- withr::local_tempdir()
  dem <- terra::rast(xmin = 0, xmax = 200, ymin = 0, ymax = 200, resolution = 10, crs = "EPSG:5070")
  xy <- terra::crds(dem)
  terra::values(dem) <- 1000 + 0.1 * xy[, 2] + 0.2 * abs(xy[, 1] - 100)
  df <- file.path(dir, "dem_999999999999_10m.tif"); terra::writeRaster(dem, df)
  low  <- file.path(dir, "low.tif");  terra::writeRaster(dem * 0 + 0.01, low)
  high <- file.path(dir, "high.tif"); terra::writeRaster(dem * 0 + 0.5, high)
  ic_low  <- terra::rast(connectivity_index(df, weight = low,  out_dir = file.path(dir, "a"))[["ic"]])
  ic_high <- terra::rast(connectivity_index(df, weight = high, out_dir = file.path(dir, "b"))[["ic"]])
  # A uniform weight scales both terms: IC rises by log10(W^2 ratio) = 2 * log10(50)
  diff <- terra::values(ic_high - ic_low)[, 1]
  expect_equal(stats::median(diff, na.rm = TRUE), 2 * log10(50), tolerance = 1e-4)
})
