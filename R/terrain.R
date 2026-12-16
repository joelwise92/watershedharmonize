#' Terrain and flow-routing layers from the DEM
#'
#' Derives four layers from a harmonized DEM (see [harmonize_dem()]), on the
#' same grid:
#'
#' * `dem_filled`: elevation with closed depressions filled, so every cell
#'   drains to the watershed edge. Filling follows Planchon and Darboux
#'   (2002), raising each depression to its spill point plus a tiny gradient
#'   (`eps`, 1 mm per cell by default) so water can cross the filled area.
#' * `slope`: slope of the filled surface, in m/m (rise over run, not
#'   degrees), from the eight surrounding cells.
#' * `flow_dir`: D8 flow direction, the steepest downhill neighbor, coded as
#'   in ArcGIS and terra: 1 east, 2 southeast, 4 south, 8 southwest, 16 west,
#'   32 northwest, 64 north, 128 northeast, and 0 where flow leaves the
#'   watershed.
#' * `flow_acc`: contributing area, in km2: the area of every cell that
#'   drains through the cell, including itself.
#'
#' The harmonized DEM itself is not changed; it keeps its pits, as the
#' processing notes say. Filling is a modeling choice for flow routing, so
#' it happens only here. Because the DEM is masked to the watershed, every
#' cell on the boundary can be an outlet; where the boundary follows a
#' ridge, little or no flow leaves there.
#'
#' Everything runs in R without extra software. A 100 km2 watershed at 10 m
#' (about a million cells) takes roughly 10 to 30 seconds.
#'
#' @param dem_file Path to the harmonized DEM.
#' @param eps Elevation added per cell across filled depressions, in meters.
#' @param out_dir Folder for the rasters.
#'
#' @return A named vector of four paths, `<layer>_<HUC12>_<resolution>m.tif`,
#'   named `dem_filled`, `slope`, `flow_dir`, and `flow_acc`.
#'
#' @references
#' Planchon, O., and Darboux, F. (2002). A fast, simple and versatile
#' algorithm to fill the depressions of digital elevation models. Catena
#' 46, 159-176. \doi{10.1016/S0341-8162(01)00164-3}
#'
#' @export
#' @examples
#' \dontrun{
#' terrain <- terrain_layers(dem_final)
#' }
terrain_layers <- function(dem_file, eps = 0.001, out_dir = "4_product/data") {
  dem <- terra::rast(dem_file)
  res <- terra::res(dem)
  if (abs(res[1] - res[2]) > 1e-6) {
    stop("terrain_layers() needs square cells; this DEM's are ", res[1], " x ", res[2],
         call. = FALSE)
  }
  # File names follow the DEM's: dem_<HUC12>_<res>m.tif -> slope_<HUC12>_<res>m.tif
  stem <- sub("^dem", "", tools::file_path_sans_ext(basename(dem_file)))

  z <- terra::as.matrix(dem, wide = TRUE)
  filled <- fill_depressions(z, eps)
  route  <- d8_routing(filled, res[1])
  acc    <- flow_accumulation(route) * res[1]^2 / 1e6

  to_raster <- function(m, name) {
    r <- terra::rast(dem)
    terra::values(r) <- as.vector(t(m))
    names(r) <- name
    r
  }
  filled_r <- to_raster(filled, "dem_filled")
  slope_r  <- tan(terra::terrain(filled_r, "slope", unit = "radians"))
  slope_r  <- terra::mask(slope_r, dem)
  layers <- list(
    dem_filled = filled_r,
    slope      = slope_r,
    flow_dir   = to_raster(route$code, "flow_dir"),
    flow_acc   = to_raster(acc, "flow_acc")
  )
  types <- c(dem_filled = "FLT4S", slope = "FLT4S", flow_dir = "INT2S", flow_acc = "FLT4S")

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  files <- vapply(names(layers), function(nm) {
    r <- layers[[nm]]; names(r) <- nm
    f <- file.path(out_dir, paste0(nm, stem, ".tif"))
    terra::writeRaster(r, f, filetype = "COG", datatype = types[[nm]], NAflag = -9999,
                       overwrite = TRUE)
    f
  }, character(1))
  files
}

# Neighbor offsets in a column-major matrix padded with one row and column of
# NA on every side (NR = padded row count), their distances in cells, and
# their D8 codes. Row 1 is north.
d8_neighbors <- function(NR) {
  data.frame(
    offset = c(-NR - 1, -NR, -NR + 1, -1, 1, NR - 1, NR, NR + 1),
    dist   = c(sqrt(2), 1, sqrt(2), 1, 1, sqrt(2), 1, sqrt(2)),
    code   = c(32L, 16L, 8L, 64L, 4L, 128L, 1L, 2L)   # NW W SW N S NE E SE
  )
}

pad <- function(m) {
  P <- matrix(NA_real_, nrow(m) + 2, ncol(m) + 2)
  P[2:(nrow(m) + 1), 2:(ncol(m) + 1)] <- m
  P
}
unpad <- function(P) P[2:(nrow(P) - 1), 2:(ncol(P) - 1), drop = FALSE]

# Planchon-Darboux depression filling. Cells next to NA or the grid edge are
# outlets and keep their elevation. Every other cell starts infinitely high
# and is lowered, pass by pass, to the lowest level that still drains: its own
# elevation, or a neighbor's water level plus eps. Cells that reach their own
# elevation are final and are not visited again.
fill_depressions <- function(z, eps = 0.001) {
  P   <- pad(z)
  dem <- as.vector(P)
  nb  <- d8_neighbors(nrow(P))
  cells <- which(!is.na(dem))
  if (length(cells) == 0) return(z)
  edge <- Reduce(`|`, lapply(nb$offset, function(o) is.na(dem[cells + o])))
  W <- dem
  act <- cells[!edge]
  W[act] <- Inf
  while (length(act) > 0) {
    m <- W[act + nb$offset[1]]
    for (o in nb$offset[-1]) m <- pmin(m, W[act + o], na.rm = TRUE)
    old <- W[act]
    new <- pmax(dem[act], pmin(old, m + eps))
    if (!any(new != old)) break
    W[act] <- new
    act <- act[new > dem[act]]
  }
  unpad(matrix(W, nrow(P)))
}

# D8 routing on a filled surface: for each cell, the steepest downhill
# neighbor. Returns the padded cell ids, each cell's downstream position (NA
# for outlets), its elevation, and a matrix of D8 codes (0 for outlets).
d8_routing <- function(W, res = 1) {
  P <- pad(W)
  v <- as.vector(P)
  nb <- d8_neighbors(nrow(P))
  cells <- which(!is.na(v))
  best <- rep(0, length(cells))
  to   <- rep(NA_integer_, length(cells))
  code <- rep(0L, length(cells))
  for (k in seq_len(nrow(nb))) {
    drop <- (v[cells] - v[cells + nb$offset[k]]) / (nb$dist[k] * res)
    better <- !is.na(drop) & drop > best
    best[better] <- drop[better]
    to[better]   <- cells[better] + nb$offset[k]
    code[better] <- nb$code[k]
  }
  pos <- integer(length(v)); pos[cells] <- seq_along(cells)
  ds <- ifelse(is.na(to), NA_integer_, pos[to])
  C <- rep(NA_integer_, length(v)); C[cells] <- code
  list(cells = cells, ds = ds, elev = v[cells], dims = dim(P),
       code = unpad(matrix(C, nrow(P))))
}

# Number of cells draining through each cell, itself included (weight = 1),
# or the sum of a per-cell weight over them. Cells are visited from highest to
# lowest, so each passes its total downstream once it is complete.
flow_accumulation <- function(route, weight = NULL) {
  n <- length(route$cells)
  acc <- if (is.null(weight)) rep(1, n) else weight
  ds <- route$ds
  for (i in order(route$elev, decreasing = TRUE)) {
    j <- ds[i]
    if (!is.na(j)) acc[j] <- acc[j] + acc[i]
  }
  out <- rep(NA_real_, prod(route$dims)); out[route$cells] <- acc
  unpad(matrix(out, route$dims[1]))
}
