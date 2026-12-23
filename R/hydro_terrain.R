#' Aspect and curvature from a DEM
#'
#' Computes slope aspect and three curvatures from a DEM: total, profile
#' (along the slope, which speeds or slows flow), and plan (across the slope,
#' which spreads or gathers flow). Curvatures use the Zevenbergen and Thorne
#' (1987) fit of each cell's 3 x 3 neighborhood.
#'
#' Signs: every curvature is positive on convex ground (ridges, noses,
#' hilltops, slopes that steepen downhill) and negative on concave ground
#' (hollows, valleys, slopes that flatten downhill). Units are 1/m. Aspect
#' is in degrees clockwise from north (0 north, 90 east), `NA` on flat cells.
#'
#' @param dem_file Path to the DEM, projected in meters with square cells
#'   (the harmonized DEM).
#' @param out_dir Folder for the rasters.
#'
#' @return A named vector of paths: `aspect`, `curvature`,
#'   `profile_curvature`, and `plan_curvature`, named after the DEM (for
#'   `dem_<HUC12>_10m.tif`, `aspect_<HUC12>_10m.tif` and so on).
#'
#' @references Zevenbergen, L. W., and Thorne, C. R. (1987). Quantitative
#'   analysis of land surface topography. Earth Surface Processes and
#'   Landforms, 12, 47-56.
#' @seealso [terrain_layers()] for slope and flow routing.
#' @export
surface_layers <- function(dem_file, out_dir = "4_product/data") {
  dem <- square_dem(dem_file, "surface_layers()")
  L <- terra::res(dem)[1]
  w <- function(m) terra::focal(dem, w = matrix(m, 3, 3, byrow = TRUE), fun = "sum",
                                na.policy = "omit", fillvalue = NA)
  # Zevenbergen-Thorne terms; z1..z9 run row by row from the northwest
  D <- w(c(0, 0, 0, 1, -2, 1, 0, 0, 0)) / (2 * L^2)        # ((z4 + z6) / 2 - z5) / L^2
  E <- w(c(0, 1, 0, 0, -2, 0, 0, 1, 0)) / (2 * L^2)        # ((z2 + z8) / 2 - z5) / L^2
  F <- w(c(-1, 0, 1, 0, 0, 0, 1, 0, -1)) / (4 * L^2)       # (-z1 + z3 + z7 - z9) / 4L^2
  G <- w(c(0, 0, 0, -1, 0, 1, 0, 0, 0)) / (2 * L)          # dz/dx (east)
  H <- w(c(0, 1, 0, 0, 0, 0, 0, -1, 0)) / (2 * L)          # dz/dy (north)
  g2 <- G^2 + H^2
  flat <- g2 < 1e-12
  total   <- -2 * (D + E)
  profile <- terra::ifel(flat, 0, -2 * (D * G^2 + E * H^2 + F * G * H) / g2)
  plan    <- terra::ifel(flat, 0, -2 * (D * H^2 + E * G^2 - F * G * H) / g2)
  aspect  <- terra::terrain(dem, "aspect", unit = "degrees")
  slope   <- terra::terrain(dem, "slope", unit = "radians")
  aspect  <- terra::ifel(slope < 1e-6, NA, aspect)
  layers <- list(aspect = aspect, curvature = total, profile_curvature = profile,
                 plan_curvature = plan)
  write_terrain(lapply(layers, terra::mask, mask = dem), dem_file, out_dir)
}

#' Topographic wetness index
#'
#' Computes the topographic wetness index, TWI = ln(a / tan b) (Beven and
#' Kirkby 1979), where a is the specific catchment area (upslope area per
#' unit contour width, taken as the cell width) and b is the local slope.
#' Flow is routed on the depression-filled DEM, by D-infinity (Tarboton 1997;
#' the default, which spreads flow over hillslopes) or D8. Slopes below 0.001
#' m/m are raised to 0.001 so flats do not give infinite values.
#'
#' @param dem_file Path to the DEM, projected in meters with square cells.
#' @param routing `"dinf"` or `"d8"`.
#' @param eps Height step used when filling depressions; see [terrain_layers()].
#' @param out_dir Folder for the raster.
#'
#' @return The path of `twi_<...>.tif`, named after the DEM.
#' @references Beven, K. J., and Kirkby, M. J. (1979). A physically based,
#'   variable contributing area model of basin hydrology. Hydrological
#'   Sciences Bulletin, 24, 43-69.
#' @export
wetness_index <- function(dem_file, routing = c("dinf", "d8"), eps = 0.001,
                          out_dir = "4_product/data") {
  routing <- match.arg(routing)
  dem <- square_dem(dem_file, "wetness_index()")
  fa <- area_and_slope(dem, routing, eps)
  tanb <- max(tan(fa$slope), 0.001)
  twi <- terra::mask(log(fa$sca / tanb), dem)
  write_terrain(list(twi = twi), dem_file, out_dir)[["twi"]]
}

# Specific catchment area (upslope area per unit contour width, m) and slope
# (radians) from the depression-filled DEM, by D-infinity or D8 routing.
area_and_slope <- function(dem, routing, eps) {
  L <- terra::res(dem)[1]
  filled <- fill_depressions(terra::as.matrix(dem, wide = TRUE), eps)
  d8 <- d8_routing(filled, L)
  cells <- if (routing == "d8") {
    flow_accumulation(d8)
  } else {
    r <- dinf_routing(filled, L, d8)
    cells_to_matrix(r, dinf_accumulate(r)[, 1])
  }
  fr <- matrix_to_raster(filled, dem)
  list(sca = matrix_to_raster(cells, dem) * L,     # cells * L^2 / L
       slope = terra::terrain(fr, "slope", unit = "radians"))
}

#' Height above nearest drainage and flow distance to stream
#'
#' Follows each cell's D8 flow path on the depression-filled DEM down to the
#' first stream cell it reaches, and records how far above that stream cell
#' it is (height above nearest drainage, HAND; Renno et al. 2008) and how far
#' it travels to get there along the flow path. Streams are burned into the
#' DEM's grid (every cell a stream line touches).
#'
#' Cells whose flow path leaves the DEM without reaching a stream get `NA`.
#' On a watershed's own DEM that happens only where the mapped streams stop
#' short of the outlet.
#'
#' @param dem_file Path to the DEM, projected in meters with square cells.
#' @param streams_file Path to the stream lines.
#' @param eps Height step used when filling depressions; see [terrain_layers()].
#' @param out_dir Folder for the rasters.
#'
#' @return A named vector of paths: `hand` (meters above the drainage cell)
#'   and `stream_distance` (meters along the flow path), named after the DEM.
#' @references Renno, C. D., et al. (2008). HAND, a new terrain descriptor
#'   using SRTM-DEM: Mapping terra-firme rainforest environments in Amazonia.
#'   Remote Sensing of Environment, 112, 3469-3481.
#' @export
stream_distance_layers <- function(dem_file, streams_file, eps = 0.001,
                                   out_dir = "4_product/data") {
  dem <- square_dem(dem_file, "stream_distance_layers()")
  L <- terra::res(dem)[1]
  filled <- fill_depressions(terra::as.matrix(dem, wide = TRUE), eps)
  d8 <- d8_routing(filled, L)
  st <- sf::st_read(streams_file, quiet = TRUE)
  if (!sf::st_crs(st) == sf::st_crs(terra::crs(dem))) {
    st <- sf::st_transform(st, sf::st_crs(terra::crs(dem)))
  }
  sr <- terra::rasterize(terra::vect(st), dem, field = 1, touches = TRUE, background = 0)
  is_stream <- as.vector(pad(terra::as.matrix(sr, wide = TRUE)))[d8$cells] == 1
  if (!any(is_stream, na.rm = TRUE)) stop("No stream crosses the DEM.", call. = FALSE)
  is_stream[is.na(is_stream)] <- FALSE

  step <- L * ifelse(d8_code_vec(d8) %in% c(2L, 8L, 32L, 128L), sqrt(2), 1)
  n <- length(d8$cells)
  drain_z <- rep(NA_real_, n); dist <- rep(NA_real_, n)
  ds <- d8$ds; z <- d8$elev
  # Lowest first: a cell's downstream neighbor is always done before it
  for (i in order(z)) {
    if (is_stream[i]) {
      drain_z[i] <- z[i]; dist[i] <- 0
    } else {
      j <- ds[i]
      if (!is.na(j) && !is.na(drain_z[j])) {
        drain_z[i] <- drain_z[j]; dist[i] <- dist[j] + step[i]
      }
    }
  }
  hand <- matrix_to_raster(cells_to_matrix(d8, z - drain_z), dem)
  sdist <- matrix_to_raster(cells_to_matrix(d8, dist), dem)
  write_terrain(list(hand = terra::mask(hand, dem), stream_distance = terra::mask(sdist, dem)),
                dem_file, out_dir)
}

#' Delineate the catchment upstream of any point
#'
#' Delineates the area draining to each of one or more points, from D8 flow
#' routing on the depression-filled DEM. Each point is first moved to the
#' cell with the most upstream area within `snap_m`, so points placed beside
#' a stream land on it. Every catchment is the full area upstream of its
#' point, so catchments of points on the same stream overlap.
#'
#' The catchments cannot reach beyond the DEM. With a watershed's own DEM,
#' that is the watershed; for a point near the outlet of a larger basin,
#' build that basin (a HUC10 code in [build_watershed()]) and use its DEM.
#'
#' @param dem_file Path to the DEM, projected in meters with square cells.
#' @param points Points as an sf object or a path to a vector file; their
#'   attributes are kept.
#' @param snap_m Distance to search for the cell with the most upstream area.
#'   0 uses each point's own cell.
#' @param eps Height step used when filling depressions; see [terrain_layers()].
#' @param out_file Path of the GeoPackage to write.
#'
#' @return The path of `out_file`: one polygon per point with the point's
#'   attributes, `outlet_x` and `outlet_y` (the snapped outlet), `snap_m`
#'   (how far it moved), and `area_km2`.
#' @export
#' @examples
#' \dontrun{
#' delineate_catchments(dem_final, gauges_final, snap_m = 100,
#'                      out_file = "4_product/data/gauge_catchments.gpkg")
#' }
delineate_catchments <- function(dem_file, points, snap_m = 50, eps = 0.001,
                                 out_file = "4_product/data/catchments.gpkg") {
  dem <- square_dem(dem_file, "delineate_catchments()")
  L <- terra::res(dem)[1]
  pts <- if (inherits(points, "sf")) points else sf::st_read(points, quiet = TRUE)
  pts <- sf::st_transform(pts, sf::st_crs(terra::crs(dem)))
  if (nrow(pts) == 0) stop("No points given.", call. = FALSE)

  filled <- fill_depressions(terra::as.matrix(dem, wide = TRUE), eps)
  d8 <- d8_routing(filled, L)
  acc <- matrix_to_raster(flow_accumulation(d8), dem)
  # Position of each grid cell in d8$cells (padded column-major, row 1 north)
  nr <- terra::nrow(dem)
  pos_of <- function(cell) {
    rc <- terra::rowColFromCell(dem, cell)
    p <- (rc[, 2]) * (nr + 2) + rc[, 1] + 1
    match(p, d8$cells)
  }
  xy <- sf::st_coordinates(pts)[, 1:2, drop = FALSE]
  order_up <- order(d8$elev)
  polys <- vector("list", nrow(pts))
  out <- sf::st_drop_geometry(pts)
  out$outlet_x <- NA_real_; out$outlet_y <- NA_real_; out$snap_m <- NA_real_
  out$area_km2 <- NA_real_
  for (k in seq_len(nrow(pts))) {
    cell <- terra::cellFromXY(dem, xy[k, , drop = FALSE])
    if (is.na(cell) || is.na(terra::values(acc)[cell])) {
      warning("Point ", k, " is outside the DEM; no catchment.", call. = FALSE)
      next
    }
    if (snap_m > 0) {
      near <- terra::cells(acc, terra::vect(sf::st_buffer(pts[k, ], snap_m)))[, "cell"]
      a <- terra::values(acc)[near]
      if (any(!is.na(a))) cell <- near[which.max(a)]
    }
    outlet <- pos_of(cell)
    inside <- rep(FALSE, length(d8$cells)); inside[outlet] <- TRUE
    ds <- d8$ds
    for (i in order_up) {
      j <- ds[i]
      if (!is.na(j) && inside[j]) inside[i] <- TRUE
    }
    m <- matrix_to_raster(cells_to_matrix(d8, ifelse(inside, 1, NA)), dem)
    p <- sf::st_as_sf(terra::as.polygons(m, dissolve = TRUE))
    polys[[k]] <- sf::st_union(sf::st_geometry(p))
    oxy <- terra::xyFromCell(dem, cell)
    out$outlet_x[k] <- oxy[1]; out$outlet_y[k] <- oxy[2]
    out$snap_m[k] <- round(sqrt(sum((oxy - xy[k, ])^2)), 1)
    out$area_km2[k] <- sum(inside) * L^2 / 1e6
  }
  keep <- !vapply(polys, is.null, logical(1))
  geom <- do.call(c, polys[keep])
  res <- sf::st_sf(out[keep, , drop = FALSE], geometry = sf::st_set_crs(geom, sf::st_crs(dem)))
  dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
  sf::st_write(res, out_file, delete_dsn = TRUE, quiet = TRUE)
  out_file
}

# A DEM with square cells in a projected coordinate system, or a clear error.
square_dem <- function(dem_file, who) {
  dem <- terra::rast(dem_file)[[1]]
  if (terra::is.lonlat(dem)) {
    stop(who, " needs a projected DEM in meters; use the harmonized DEM.", call. = FALSE)
  }
  res <- terra::res(dem)
  if (abs(res[1] - res[2]) > 1e-6) {
    stop(who, " needs square cells; this DEM's are ", res[1], " x ", res[2], call. = FALSE)
  }
  dem
}

# A grid matrix (row 1 north) as a raster on the DEM's grid.
matrix_to_raster <- function(m, dem) {
  r <- terra::rast(dem)
  terra::values(r) <- as.vector(t(m))
  r
}

# Write named rasters next to each other, named after the DEM:
# dem_<HUC12>_10m.tif -> <name>_<HUC12>_10m.tif.
write_terrain <- function(layers, dem_file, out_dir) {
  stem <- sub("^dem", "", tools::file_path_sans_ext(basename(dem_file)))
  if (identical(stem, tools::file_path_sans_ext(basename(dem_file)))) stem <- paste0("_", stem)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  vapply(names(layers), function(nm) {
    r <- layers[[nm]]; names(r) <- nm
    f <- file.path(out_dir, paste0(nm, stem, ".tif"))
    terra::writeRaster(r, f, filetype = "COG", datatype = "FLT4S", NAflag = -9999,
                       overwrite = TRUE)
    f
  }, character(1))
}
