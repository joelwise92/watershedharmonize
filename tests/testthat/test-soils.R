# Offline tests. Soil Data Access is replaced with made-up replies.

square <- function(xmin, ymin, size, crs) {
  sf::st_sfc(sf::st_polygon(list(rbind(c(xmin, ymin), c(xmin + size, ymin),
                                       c(xmin + size, ymin + size), c(xmin, ymin + size),
                                       c(xmin, ymin)))), crs = crs)
}

# Two map units: "1" is 70% soil (O horizon over mineral) + 30% rock outcrop;
# "2" is two soils with different K values.
fake_horizons <- function() {
  data.frame(
    mukey     = c("1", "1", "1", "2", "2"),
    cokey     = c("a", "a", "b", "c", "d"),
    compname  = c("Soil A", "Soil A", "Rock outcrop", "Soil C", "Soil D"),
    compkind  = c("Series", "Series", "Miscellaneous area", "Series", "Series"),
    comppct_r = c(70, 70, 30, 60, 40),
    majcompflag = "Yes",
    hzname    = c("Oi", "A", NA, "A", "A"),
    hzdept_r  = c(0, 5, NA, 0, 0),
    hzdepb_r  = c(5, 20, NA, 20, 20),
    kwfact    = c(NA, "0.28", NA, "0.20", "0.37"),
    kffact    = c(NA, "0.32", NA, "0.24", "0.43"))
}

test_that("K comes from the first horizon with a value, weighted by component percent", {
  mu <- soil_k_by_mapunit(fake_horizons())
  mu <- mu[order(mu$mukey), ]
  expect_equal(mu$mukey, c("1", "2"))
  expect_equal(mu$k_whole, c(0.28, 0.6 * 0.20 + 0.4 * 0.37))
  expect_equal(mu$k_fine,  c(0.32, 0.6 * 0.24 + 0.4 * 0.43))
  expect_equal(mu$pct_no_k, c(30, 0))
})

test_that("a map unit with no K anywhere gets NA and 100 percent without K", {
  hz <- data.frame(mukey = "9", cokey = "r", comppct_r = 100, hzdept_r = NA,
                   kwfact = NA, kffact = NA)
  mu <- soil_k_by_mapunit(hz)
  expect_true(is.na(mu$k_whole))
  expect_equal(mu$pct_no_k, 100)
})

test_that("map unit keys must be whole numbers before going into a query", {
  expect_equal(watershedharmonize:::sda_key_list(c(123, 123, 456)), "123,456")
  expect_equal(watershedharmonize:::sda_key_list(c("123", " 456 ", NA, "")), "123,456")
  expect_error(watershedharmonize:::sda_key_list(c("123", "1); DROP TABLE x")),
               "Unexpected map unit key")
  expect_error(watershedharmonize:::sda_key_list(character(0)), "No map unit keys")
  expect_match(watershedharmonize:::soil_sql("horizons", "1,2"), "IN \\(1,2\\)")
})

test_that("an outage reply stops with a clear message", {
  expect_error(watershedharmonize:::check_sda(simpleError("timeout"), "records", "x"),
               "service outage")
  expect_error(watershedharmonize:::check_sda(NA, "records", "x"), "returned logical")
  expect_equal(watershedharmonize:::check_sda(data.frame(a = 1), "records", "x"), data.frame(a = 1))
})

test_that("get_soils saves polygons, horizons, metadata, and a log row", {
  dir <- withr::local_tempdir()
  ws <- sf::st_sf(huc12 = "999999999999", geometry = square(-111, 46.9, 0.1, 4269))
  ws_file <- file.path(dir, "ws.gpkg"); sf::st_write(ws, ws_file, quiet = TRUE)

  polys <- sf::st_sf(mukey = c(1L, 2L), geometry = c(square(-111.01, 46.89, 0.06, 4326),
                                                     square(-110.95, 46.89, 0.06, 4326)))
  local_mocked_bindings(
    SDA_spatialQuery = function(...) polys,
    SDA_query = function(q) {
      if (grepl("chorizon", q)) fake_horizons()
      else if (grepl("sacatalog", q)) data.frame(areasymbol = "MT999", areaname = "Test",
                                                saverest = "09/01/2026")
      else data.frame(mukey = c(1, 2), musym = c("A", "B"), muname = "x", mukind = "Consociation")
    },
    .package = "soilDB")

  log <- file.path(dir, "log.csv")
  files <- get_soils(ws_file, out_dir = file.path(dir, "soils"),
                     meta_dir = file.path(dir, "meta"), log_path = log)
  expect_named(files, c("polygons", "horizons"))
  expect_true(all(file.exists(files)))
  expect_true(file.exists(file.path(dir, "meta", "ssurgo_survey_areas_999999999999.csv")))
  expect_true(file.exists(file.path(dir, "meta", "ssurgo_mapunits_999999999999.csv")))
  expect_match(read.csv(log)$version, "MT999, version date 09/01/2026")

  # Second call reuses the files without asking the service
  local_mocked_bindings(SDA_spatialQuery = function(...) stop("should not be called"),
                        .package = "soilDB")
  expect_message(get_soils(ws_file, out_dir = file.path(dir, "soils"),
                           meta_dir = file.path(dir, "meta"), log_path = log),
                 "Using existing soils download")
})

test_that("get_soils stops clearly when no map units come back", {
  dir <- withr::local_tempdir()
  ws <- sf::st_sf(huc12 = "999999999999", geometry = square(-111, 46.9, 0.1, 4269))
  ws_file <- file.path(dir, "ws.gpkg"); sf::st_write(ws, ws_file, quiet = TRUE)
  local_mocked_bindings(SDA_spatialQuery = function(...) NULL, .package = "soilDB")
  expect_error(get_soils(ws_file, out_dir = file.path(dir, "s"), meta_dir = file.path(dir, "m"),
                         log_path = file.path(dir, "log.csv")),
               "No SSURGO map units")
})

test_that("harmonize_soils makes three rasters on the common grid and a map unit table", {
  dir <- withr::local_tempdir()
  ws <- sf::st_sf(huc12 = "999999999999", geometry = square(0, 0, 100, 5070))
  ws_file <- file.path(dir, "ws.gpkg"); sf::st_write(ws, ws_file, quiet = TRUE)
  # Map unit 1 covers the west half, 2 the east half
  polys <- sf::st_sf(mukey = c("1", "2"), geometry = c(
    sf::st_sfc(sf::st_polygon(list(rbind(c(-20, -20), c(50, -20), c(50, 120), c(-20, 120), c(-20, -20)))), crs = 5070),
    sf::st_sfc(sf::st_polygon(list(rbind(c(50, -20), c(120, -20), c(120, 120), c(50, 120), c(50, -20)))), crs = 5070)))
  p_file <- file.path(dir, "polys.gpkg"); sf::st_write(polys, p_file, quiet = TRUE)
  h_file <- file.path(dir, "hz.csv"); write.csv(fake_horizons(), h_file, row.names = FALSE)

  out <- harmonize_soils(c(polygons = p_file, horizons = h_file), ws_file,
                         crs = 5070, resolution_m = 10, out_dir = file.path(dir, "out"))
  expect_named(out, c("soil_kw", "soil_kf", "soil_pct_no_k", "mapunits"))
  expect_equal(basename(out[["soil_kw"]]), "soil_kw_999999999999_10m.tif")

  kw <- terra::rast(out[["soil_kw"]])
  expect_equal(terra::res(kw), c(10, 10))
  expect_equal(as.vector(terra::ext(kw)), c(xmin = 0, xmax = 100, ymin = 0, ymax = 100))
  expect_equal(terra::extract(kw, cbind(25, 50))[[1]], 0.28, tolerance = 1e-6)
  expect_equal(terra::extract(kw, cbind(75, 50))[[1]], 0.268, tolerance = 1e-6) # 0.6*0.20 + 0.4*0.37
  expect_equal(terra::extract(terra::rast(out[["soil_pct_no_k"]]), cbind(25, 50))[[1]], 30)
  expect_equal(nrow(read.csv(out[["mapunits"]])), 2)
})
