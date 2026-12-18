#' Watershed morphometrics
#'
#' Computes standard shape, relief, slope, and drainage metrics for a
#' watershed from its boundary, DEM, and (optionally) streams, and writes them
#' as a one-row table, plus the hypsometric curve as a second table. Run it on
#' the harmonized files (all in the same projected coordinate system, in
#' meters).
#'
#' * Shape: area, perimeter, basin length (the longest straight line between
#'   two points of the boundary), elongation ratio (diameter of a circle of
#'   the same area divided by basin length; Schumm 1956), circularity ratio
#'   (area divided by the area of a circle with the same perimeter; Miller
#'   1953), and form factor (area divided by basin length squared; Horton
#'   1932).
#' * Relief: minimum, maximum, mean, and median elevation; relief (maximum
#'   minus minimum); relief ratio (relief divided by basin length; Schumm
#'   1956); and the hypsometric integral, (mean - minimum) / (maximum -
#'   minimum) (Pike and Wilson 1971).
#' * Slope: mean slope of the DEM cells inside the watershed, in degrees and
#'   m/m.
#' * Drainage (with `streams_file`): total stream length, drainage density
#'   (stream length divided by area; Horton 1945), and the highest stream
#'   order if the streams have one.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param dem_file Path to the DEM, in the same coordinate system.
#' @param streams_file Optional path to the streams, in the same coordinate
#'   system.
#' @param out_dir Folder for the tables.
#'
#' @return A named vector of paths: `watershed_metrics`
#'   (`watershed_metrics_<HUC12>.csv`) and `hypsometric_curve`
#'   (`hypsometric_curve_<HUC12>.csv`, relative area above each relative
#'   elevation from 0 to 1 by 0.05).
#'
#' @references
#' Horton, R. E. (1932). Drainage-basin characteristics. Transactions of the
#' American Geophysical Union, 13, 350-361.
#'
#' Pike, R. J., and Wilson, S. E. (1971). Elevation-relief ratio,
#' hypsometric integral, and geomorphic area-altitude analysis. Geological
#' Society of America Bulletin, 82, 1079-1084.
#'
#' Schumm, S. A. (1956). Evolution of drainage systems and slopes in
#' badlands at Perth Amboy, New Jersey. Geological Society of America
#' Bulletin, 67, 597-646.
#' @export
#' @examples
#' \dontrun{
#' m <- watershed_metrics(ws_final, dem_final, streams_final)
#' read.csv(m[["watershed_metrics"]])
#' }
watershed_metrics <- function(watershed_file, dem_file, streams_file = NULL,
                              out_dir = "4_product/data") {
  ws  <- sf::st_read(watershed_file, quiet = TRUE)
  dem <- terra::rast(dem_file)
  if (sf::st_is_longlat(ws) || terra::is.lonlat(dem)) {
    stop("watershed_metrics() needs projected files in meters; use the harmonized files.",
         call. = FALSE)
  }
  if (!terra::same.crs(dem, terra::vect(ws))) {
    stop("The watershed and DEM are in different coordinate systems.", call. = FALSE)
  }
  huc  <- ws$huc12[1]
  geom <- sf::st_union(sf::st_make_valid(sf::st_geometry(ws)))

  # Shape
  area_m2  <- as.numeric(sf::st_area(geom))
  perim_m  <- as.numeric(sf::st_length(sf::st_cast(sf::st_boundary(geom), "MULTILINESTRING")))
  basin_len <- basin_length(geom)
  # Relief and slope, from the DEM cells inside the watershed
  dem <- terra::mask(terra::crop(dem, terra::vect(geom)), terra::vect(geom))
  z <- terra::values(dem, mat = FALSE)
  z <- z[!is.na(z)]
  if (length(z) == 0) stop("The DEM has no cells inside the watershed.", call. = FALSE)
  zmin <- min(z); zmax <- max(z); zmean <- mean(z)
  slope_rad <- terra::values(terra::terrain(dem, "slope", unit = "radians"), mat = FALSE)
  slope_rad <- slope_rad[!is.na(slope_rad)]

  m <- data.frame(
    huc12 = huc,
    area_km2 = area_m2 / 1e6,
    perimeter_km = perim_m / 1000,
    basin_length_km = basin_len / 1000,
    elongation_ratio = 2 * sqrt(area_m2 / pi) / basin_len,
    circularity_ratio = 4 * pi * area_m2 / perim_m^2,
    form_factor = area_m2 / basin_len^2,
    elev_min_m = zmin, elev_max_m = zmax, elev_mean_m = zmean,
    elev_median_m = stats::median(z),
    relief_m = zmax - zmin,
    relief_ratio = (zmax - zmin) / basin_len,
    hypsometric_integral = if (zmax > zmin) (zmean - zmin) / (zmax - zmin) else NA_real_,
    mean_slope_deg = mean(slope_rad) * 180 / pi,
    mean_slope_mm = mean(tan(slope_rad)),
    stream_length_km = NA_real_, drainage_density_km_km2 = NA_real_, max_stream_order = NA_real_
  )
  if (!is.null(streams_file)) {
    st <- sf::st_read(streams_file, quiet = TRUE)
    if (!sf::st_crs(st) == sf::st_crs(ws)) st <- sf::st_transform(st, sf::st_crs(ws))
    st <- suppressWarnings(sf::st_intersection(st, geom))
    len_km <- sum(as.numeric(sf::st_length(st))) / 1000
    m$stream_length_km <- len_km
    m$drainage_density_km_km2 <- len_km / (area_m2 / 1e6)
    ord <- intersect(c("stream_order", "streamorde", "stream_order_strahler"), names(st))
    if (length(ord) > 0 && nrow(st) > 0) m$max_stream_order <- max(st[[ord[1]]], na.rm = TRUE)
  }
  num <- vapply(m, is.numeric, logical(1))
  m[num] <- lapply(m[num], function(x) signif(x, 6))

  # Hypsometric curve: share of the area above each relative elevation
  h <- seq(0, 1, by = 0.05)
  rel <- if (zmax > zmin) (z - zmin) / (zmax - zmin) else rep(0, length(z))
  curve <- data.frame(huc12 = huc, relative_elevation = h,
                      elevation_m = signif(zmin + h * (zmax - zmin), 6),
                      relative_area_above = signif(vapply(h, function(v) mean(rel >= v), 1), 6))

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  f1 <- file.path(out_dir, paste0("watershed_metrics_", huc, ".csv"))
  f2 <- file.path(out_dir, paste0("hypsometric_curve_", huc, ".csv"))
  utils::write.csv(m, f1, row.names = FALSE)
  utils::write.csv(curve, f2, row.names = FALSE)
  c(watershed_metrics = f1, hypsometric_curve = f2)
}

# The longest straight line between two points of a polygon's outline, from
# its convex hull (the farthest pair of points always lies on the hull).
basin_length <- function(geom) {
  hull <- sf::st_coordinates(sf::st_convex_hull(geom))[, 1:2, drop = FALSE]
  hull <- unique(hull)
  if (nrow(hull) < 2) return(NA_real_)
  max(stats::dist(hull))
}
