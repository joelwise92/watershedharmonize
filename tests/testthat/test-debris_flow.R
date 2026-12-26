# A V-shaped valley draining south on a 41 x 41 grid of 10 m cells: side
# slopes of about 27 degrees, a gentle valley floor, so the outlet at the
# bottom of the floor drains the whole grid. West half burned at high
# severity, east half unburned to low; KF 0.3 everywhere.
df_fixture <- function(dir, sev_west = 4L, sev_east = 1L) {
  g <- terra::rast(xmin = 0, xmax = 410, ymin = 0, ymax = 410, resolution = 10, crs = "EPSG:5070")
  xy <- terra::crds(g)
  dem <- g; terra::values(dem) <- 100 + 0.5 * abs(xy[, 1] - 205) + 0.1 * xy[, 2]
  df <- file.path(dir, "dem_999999999999_10m.tif"); terra::writeRaster(dem, df)
  sev <- g; terra::values(sev) <- ifelse(xy[, 1] < 205, sev_west, sev_east)
  sf_ <- file.path(dir, "sev.tif"); terra::writeRaster(sev, sf_, datatype = "INT2S")
  kf <- g; terra::values(kf) <- 0.3
  kff <- file.path(dir, "kf.tif"); terra::writeRaster(kf, kff)
  st <- file.path(dir, "streams.gpkg")
  sf::st_write(sf::st_sf(nhdplus_id = c(1, 2), drainage_area_km2 = c(0.17, 1),
                         geometry = sf::st_sfc(sf::st_linestring(rbind(c(205, 210), c(205, 0))),
                                               sf::st_linestring(rbind(c(205, 410), c(205, 215))),
                                               crs = 5070)), st, quiet = TRUE)
  list(dem = df, sev = sf_, kf = kff, st = st, dem_r = dem, sev_r = sev)
}

test_that("catchment T, F, S and the likelihood follow the M1 equations", {
  dir <- withr::local_tempdir()
  f <- df_fixture(dir)
  expect_message(out <- debris_flow_likelihood(f$dem, f$st, f$sev, f$kf, rainfall_mm = c(6, 10),
                                               out_file = file.path(dir, "df.gpkg")),
                 "2 segment\\(s\\)")
  d <- sf::st_read(out, quiet = TRUE)
  low <- d[d$nhdplus_id == 1, ]
  expect_equal(low$area_km2, 0.1681)                        # the whole grid
  # Expected values over the whole grid, computed directly
  slope <- terra::values(terra::terrain(f$dem_r, "slope", unit = "degrees"))[, 1]
  sv <- terra::values(f$sev_r)[, 1]
  T_exp <- sum(sv %in% c(3, 4) & !is.na(slope) & slope >= 23) / length(sv)
  F_exp <- mean(ifelse(sv == 4, 0.8, 0.05))
  expect_equal(low$T, T_exp, tolerance = 1e-3)
  expect_equal(low$F, F_exp, tolerance = 1e-3)
  expect_equal(low$S, 0.3)
  expect_equal(low$pct_mod_high, round(100 * mean(sv == 4), 2))
  X <- -3.63 + (0.41 * low$T + 0.67 * low$F + 0.70 * low$S) * 10
  expect_equal(low$p_10mm, round(exp(X) / (1 + exp(X)), 4), tolerance = 1e-3)
  expect_equal(low$r50_mm, round(3.63 / (0.41 * low$T + 0.67 * low$F + 0.70 * low$S), 2),
               tolerance = 1e-3)
  expect_gt(low$p_10mm, low$p_6mm)                          # more rain, more likely
  expect_equal(low$dnbr_source, "estimated from severity class")
  expect_false(low$edge_catchment)
  # The upper segment drains about half the valley; NHD says 1 km2, so its
  # catchment must extend beyond the DEM
  up <- d[d$nhdplus_id == 2, ]
  expect_equal(up$area_km2 / low$area_km2, 0.5, tolerance = 0.1)
  expect_true(up$edge_catchment)
  expect_true(all(d$class_10mm %in% c("0-20%", "20-40%", "40-60%", "60-80%", "80-100%")))
})

test_that("an unburned catchment is unlikely and a real dNBR raster is used when given", {
  dir <- withr::local_tempdir()
  f <- df_fixture(dir, sev_west = 0L, sev_east = 0L)
  d <- sf::st_read(suppressMessages(debris_flow_likelihood(f$dem, f$st, f$sev, f$kf, rainfall_mm = 10,
                                          out_file = file.path(dir, "df.gpkg"))), quiet = TRUE)
  expect_equal(d$T, c(0, 0)); expect_equal(d$F, c(0, 0))
  expect_equal(d$r50_mm[1], round(3.63 / (0.70 * 0.3), 2))
  expect_lt(d$p_10mm[1], 0.2)
  dn <- terra::rast(f$dem_r); terra::values(dn) <- 500
  dnf <- file.path(dir, "dnbr.tif"); terra::writeRaster(dn, dnf)
  d2 <- sf::st_read(suppressMessages(debris_flow_likelihood(f$dem, f$st, f$sev, f$kf, rainfall_mm = 10,
                                                            dnbr_file = dnf, out_file = file.path(dir, "d2.gpkg"))),
                    quiet = TRUE)
  expect_equal(d2$F[1], 0.5)
  expect_equal(d2$dnbr_source[1], "dnbr.tif")
})

test_that("tributaries meeting at a junction each get their own catchment", {
  dir <- withr::local_tempdir()
  f <- df_fixture(dir)
  # Two side branches join the valley floor at the same point, from west and east
  st <- file.path(dir, "branches.gpkg")
  sf::st_write(sf::st_sf(nhdplus_id = c(10, 11, 12),
                         geometry = sf::st_sfc(sf::st_linestring(rbind(c(205, 205), c(205, 0))),
                                               sf::st_linestring(rbind(c(205, 410), c(205, 205))),
                                               sf::st_linestring(rbind(c(5, 205), c(205, 205))),
                                               crs = 5070)), st, quiet = TRUE)
  d <- sf::st_read(suppressMessages(debris_flow_likelihood(f$dem, st, f$sev, f$kf, rainfall_mm = 10,
                                                           out_file = file.path(dir, "b.gpkg"))), quiet = TRUE)
  main <- d$area_km2[d$nhdplus_id == 10]; up <- d$area_km2[d$nhdplus_id == 11]
  side <- d$area_km2[d$nhdplus_id == 12]
  expect_lt(up, main)                                # the upper valley stops above the junction
  expect_lt(side, up)                                # the side branch is not given the valley
  expect_false(isTRUE(all.equal(up, side)))
})

test_that("other durations use their own coefficients, and bad input is refused", {
  expect_equal(m1_coefficients(30), c(B = -3.61, Ct = 0.26, Cf = 0.39, Cs = 0.50))
  expect_equal(m1_coefficients(60), c(B = -3.21, Ct = 0.17, Cf = 0.20, Cs = 0.22))
  expect_error(m1_coefficients(20), "15, 30, or 60")
  dir <- withr::local_tempdir()
  f <- df_fixture(dir)
  off <- terra::rast(xmin = 5, xmax = 415, ymin = 0, ymax = 410, resolution = 10, crs = "EPSG:5070")
  terra::values(off) <- 0.3; of <- file.path(dir, "off.tif"); terra::writeRaster(off, of)
  expect_error(debris_flow_likelihood(f$dem, f$st, f$sev, of), "KF raster off.tif is not on the DEM's grid")
})
