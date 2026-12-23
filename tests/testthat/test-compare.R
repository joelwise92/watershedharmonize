write_tables <- function(dir) {
  w <- function(x, f) utils::write.csv(x, file.path(dir, f), row.names = FALSE, na = "")
  w(data.frame(huc12 = c("011111111111"), area_km2 = 10, relief_m = 500,
               hypsometric_integral = 0.4), "watershed_metrics_011111111111.csv")
  w(data.frame(huc12 = "022222222222", area_km2 = 20, relief_m = 300,
               hypsometric_integral = 0.6), "watershed_metrics_022222222222.csv")
  w(data.frame(huc12 = "033333333333", area_km2 = 5, relief_m = 100,
               hypsometric_integral = 0.5), "watershed_metrics_033333333333.csv")
  w(data.frame(huc12 = "011111111111", road_source = c("roads_tiger", "roads_tiger"),
               zone = c("watershed", "stream buffer"), buffer_m = c(NA, 30),
               zone_area_km2 = c(10, 1), road_length_km = c(20, 1),
               road_density_km_km2 = c(2, 1), stream_length_km = c(15, NA),
               n_crossings = c(6, NA), crossings_per_stream_km = c(0.4, NA)),
    "road_density_011111111111.csv")
  w(data.frame(huc12 = "022222222222", road_source = "roads", zone = "watershed",
               buffer_m = NA, zone_area_km2 = 20, road_length_km = 10,
               road_density_km_km2 = 0.5, stream_length_km = 30, n_crossings = 3,
               crossings_per_stream_km = 0.1), "road_density_022222222222.csv")
  z <- function(h, zone_type, zone, buffer_m, area, variable, mean, cls, lab, pct) {
    data.frame(huc12 = h, variable = variable, zone_type = zone_type, zone = zone,
               buffer_m = buffer_m, zone_area_km2 = area, pct_with_data = 100, mean = mean,
               sd = NA, min = NA, p25 = NA, median = NA, p75 = NA, max = NA,
               class = cls, class_label = lab, class_area_km2 = NA, class_percent = pct)
  }
  w(rbind(z("011111111111", "watershed", "watershed", NA, 10, "elevation_m", 1500, NA, NA, NA),
          z("011111111111", "stream buffer", "within 30 m of a stream", 30, 1, "elevation_m", 1400, NA, NA, NA),
          z("011111111111", "manager_type", "FED", NA, 4, "elevation_m", 1600, NA, NA, NA),
          z("011111111111", "manager_type", "Private or unknown", NA, 6, "elevation_m", 1450, NA, NA, NA),
          z("011111111111", "watershed", "watershed", NA, 10, "land_cover_2024", NA, "42", "Evergreen Forest", 70),
          z("011111111111", "watershed", "watershed", NA, 10, "land_cover_2024", NA, "52", "Shrub/Scrub", 30),
          z("011111111111", "stream buffer", "within 30 m of a stream", 30, 1, "land_cover_2024", NA, "42", "Evergreen Forest", 90),
          z("011111111111", "stream buffer", "within 30 m of a stream", 30, 1, "land_cover_2024", NA, "52", "Shrub/Scrub", 10)),
    "zonal_summary_011111111111.csv")
  w(rbind(z("022222222222", "watershed", "watershed", NA, 20, "elevation_m", 1300, NA, NA, NA),
          z("022222222222", "manager_type", "Private or unknown", NA, 20, "elevation_m", 1300, NA, NA, NA),
          z("022222222222", "watershed", "watershed", NA, 20, "land_cover_2024", NA, "52", "Shrub/Scrub", 80),
          z("022222222222", "watershed", "watershed", NA, 20, "land_cover_2024", NA, "71", "Grassland/Herbaceous", 20)),
    "zonal_summary_022222222222.csv")
  sf::st_write(sf::st_sf(huc12 = "011111111111", name = "Upper Creek",
                         geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 5070)),
               file.path(dir, "watershed_011111111111.gpkg"), quiet = TRUE)
}

test_that("tables from several watersheds become one row each", {
  dir <- withr::local_tempdir()
  write_tables(dir)
  expect_message(f <- compare_watersheds(dir, out_file = file.path(dir, "cmp.csv")),
                 "3 watershed\\(s\\)")
  x <- utils::read.csv(f, colClasses = c(huc12 = "character"), na.strings = c("", "NA"))
  expect_equal(x$huc12, c("011111111111", "022222222222", "033333333333"))
  expect_equal(x$name, c("Upper Creek", NA, NA))
  expect_equal(x$area_km2, c(10, 20, 5))
  expect_equal(x$hypsometric_integral, c(0.4, 0.6, 0.5))
  # Roads: each layer in its own columns; a layer not run is NA
  expect_equal(x$road_density_km_km2_roads_tiger, c(2, NA, NA))
  expect_equal(x$road_density_km_km2_roads, c(NA, 0.5, NA))
  expect_equal(x$road_density_km_km2_roads_tiger_within_30m, c(1, NA, NA))
  expect_equal(x$crossings_per_stream_km_roads_tiger, c(0.4, NA, NA))
  expect_equal(x$n_crossings_roads, c(NA, 3, NA))
  # Zonal: means, class percents (0 where absent), and zone shares
  expect_equal(x$elevation_m_mean, c(1500, 1300, NA))
  expect_equal(x$land_cover_2024_pct_evergreen_forest, c(70, 0, NA))
  expect_equal(x$land_cover_2024_pct_shrub_scrub, c(30, 80, NA))
  expect_equal(x$land_cover_2024_pct_grassland_herbaceous, c(0, 20, NA))
  expect_equal(x$pct_area_manager_type_fed, c(40, 0, NA))
  expect_equal(x$pct_area_manager_type_private_or_unknown, c(60, 100, NA))
  expect_false(any(grepl("within_30m", names(x)[grepl("elevation|land_cover", names(x))])))
  # Columns grouped by table: metrics, then roads, then zonal
  pos <- function(p) range(grep(p, names(x)))
  expect_lt(pos("hypsometric")[2], pos("^road_density|crossings")[1])
  expect_lt(pos("^road_density|crossings")[2], pos("_mean$|_pct_|^pct_area")[1])
})

test_that("buffers and a chosen set of codes can be asked for", {
  dir <- withr::local_tempdir()
  write_tables(dir)
  f <- suppressMessages(compare_watersheds(dir, huc12 = "011111111111", buffers = TRUE,
                                           out_file = file.path(dir, "cmp.csv")))
  x <- utils::read.csv(f, colClasses = c(huc12 = "character"))
  expect_equal(nrow(x), 1)
  expect_equal(x$elevation_m_mean_within_30m, 1400)
  expect_equal(x$land_cover_2024_pct_evergreen_forest_within_30m, 90)
})

test_that("an empty folder gets a clear error", {
  dir <- withr::local_tempdir()
  expect_error(compare_watersheds(dir), "Run watershed_metrics\\(\\), road_density\\(\\)")
})

test_that("road density and zonal summaries are named after the HUC by default", {
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  sq <- sf::st_polygon(list(rbind(c(0, 0), c(100, 0), c(100, 100), c(0, 100), c(0, 0))))
  sf::st_write(sf::st_sf(huc12 = "044444444444", geometry = sf::st_sfc(sq, crs = 5070)),
               "ws.gpkg", quiet = TRUE)
  sf::st_write(sf::st_sf(road_id = "1", geometry = sf::st_sfc(
    sf::st_linestring(rbind(c(0, 50), c(100, 50))), crs = 5070)), "roads.gpkg", quiet = TRUE)
  r <- terra::rast(xmin = 0, xmax = 100, ymin = 0, ymax = 100, resolution = 10, crs = "EPSG:5070")
  terra::values(r) <- 1; terra::writeRaster(r, "r.tif")
  expect_equal(road_density("roads.gpkg", "ws.gpkg"), "4_product/data/road_density_044444444444.csv")
  expect_equal(zonal_summary("r.tif", "ws.gpkg"), "4_product/data/zonal_summary_044444444444.csv")
  x <- utils::read.csv(suppressMessages(compare_watersheds()), colClasses = c(huc12 = "character"))
  expect_equal(x$road_density_km_km2_roads, 10)
})
