#' Index of sediment connectivity
#'
#' Computes the index of connectivity (IC) of Borselli et al. (2008) as
#' adapted by Cavalli et al. (2013) for steep mountain catchments with
#' high-resolution DEMs. IC compares the potential for sediment from upslope
#' to reach a cell with the impedance of the path from the cell down to a
#' target (here, the stream network):
#'
#' \deqn{IC = \log_{10}(D_{up} / D_{dn})}
#' \deqn{D_{up} = \bar{W} \bar{S} \sqrt{A}, \quad D_{dn} = \sum_i d_i / (W_i S_i)}
#'
#' where \eqn{A} is the upslope contributing area (m2), \eqn{\bar{W}} and
#' \eqn{\bar{S}} are the mean weighting factor and slope over it, and the sum
#' runs along the downslope path from the cell to the target, with
#' \eqn{d_i} the path length through each cell. Higher (less negative) IC
#' means better connected.
#'
#' Following Cavalli et al. (2013):
#'
#' * The DEM is filled (as in [terrain_layers()]); upslope area and means use
#'   D-infinity routing (Tarboton 1997), and the downslope path uses D8.
#' * Slope (m/m) is bounded to 0.005-1, so flat and near-vertical cells do not
#'   produce infinite or misleading values.
#' * The default weighting factor is surface roughness: the standard
#'   deviation, in a 5 x 5 window, of the DEM minus its 5 x 5 mean, scaled
#'   as \eqn{W = 1 - RI / RI_{max}} and bounded below at 0.001.
#'
#' **Targets.** Paths end at stream cells: the NHD streams rasterized onto
#' the grid and widened by `stream_buffer_m`, so a DEM flow path running
#' beside a mapped stream still reaches it. Stream cells themselves get no IC
#' (NA). Paths that never reach a stream end where they leave the watershed;
#' the share of the watershed in that situation is reported. Without
#' `streams_file`, the targets are the watershed's outlets.
#'
#' IC is relative: compare values within a watershed, or across watersheds
#' computed the same way, not to absolute thresholds.
#'
#' @param dem_file Path to the harmonized DEM (see [harmonize_dem()]).
#' @param streams_file Optional path to stream lines, such as the result of
#'   [harmonize_streams()].
#' @param weight `"roughness"` (Cavalli et al. 2013), `"none"` (W = 1
#'   everywhere), or a path to a raster on the same grid with values in
#'   (0, 1], such as one from [cover_weight()] or [disturbance_weight()].
#'   Higher values mean less impedance (better connected).
#' @param stream_buffer_m Distance from a mapped stream within which cells
#'   count as stream cells. Defaults to one cell.
#' @param window Size of the roughness window, in cells.
#' @param eps Elevation added per cell across filled depressions, in meters.
#' @param out_dir Folder for the rasters.
#'
#' @return A named vector of three paths, `<layer>_<HUC12>_<resolution>m.tif`:
#'   `ic` (the index), `ic_weight` (the weighting factor used), and
#'   `flow_acc_dinf` (D-infinity contributing area, km2).
#'
#' @references
#' Borselli, L., Cassi, P., and Torri, D. (2008). Prolegomena to sediment
#' and flow connectivity in the landscape: a GIS and field numerical
#' assessment. Catena 75, 268-277. \doi{10.1016/j.catena.2008.07.006}
#'
#' Cavalli, M., Trevisani, S., Comiti, F., and Marchi, L. (2013). Geomorphometric
#' assessment of spatial sediment connectivity in small Alpine catchments.
#' Geomorphology 188, 31-41. \doi{10.1016/j.geomorph.2012.05.007}
#'
#' Tarboton, D. G. (1997). A new method for the determination of flow
#' directions and upslope areas in grid digital elevation models. Water
#' Resources Research 33, 309-319. \doi{10.1029/96WR03137}
#'
#' @export
#' @examples
#' \dontrun{
#' ic <- connectivity_index(dem_final, streams_file = streams_final)
#' terra::plot(terra::rast(ic[["ic"]]))
#' }
connectivity_index <- function(dem_file, streams_file = NULL, weight = "roughness",
                               stream_buffer_m = NULL, window = 5, eps = 0.001,
                               out_dir = "4_product/data") {
  dem <- terra::rast(dem_file)
  res <- terra::res(dem)[1]
  if (abs(terra::res(dem)[2] - res) > 1e-6) stop("connectivity_index() needs square cells.", call. = FALSE)
  if (is.null(stream_buffer_m)) stream_buffer_m <- res
  stem <- sub("^dem", "", tools::file_path_sans_ext(basename(dem_file)))

  z      <- terra::as.matrix(dem, wide = TRUE)
  filled <- fill_depressions(z, eps)
  d8     <- d8_routing(filled, res)
  di     <- dinf_routing(filled, res, d8)
  cells  <- d8$cells
  grid_values <- function(r) as.vector(pad(terra::as.matrix(r, wide = TRUE)))[cells]

  # Slope of the filled surface, bounded as in Cavalli et al. (2013)
  filled_r <- terra::rast(dem); terra::values(filled_r) <- as.vector(t(filled))
  slope <- grid_values(tan(terra::terrain(filled_r, "slope", unit = "radians", neighbors = 8)))
  # terrain() leaves edge cells NA; give them their D8 drop
  drop8 <- (d8$elev - d8$elev[d8$ds]) / (res * ifelse(d8_code_vec(d8) %in% c(2L, 8L, 32L, 128L), sqrt(2), 1))
  slope[is.na(slope)] <- drop8[is.na(slope)]
  slope <- pmin(pmax(slope, 0.005, na.rm = TRUE), 1)
  slope[is.na(slope)] <- 0.005

  # Weighting factor
  W_r <- ic_weight(dem, weight, window)
  W <- grid_values(W_r)
  W[is.na(W)] <- 1
  W <- pmin(pmax(W, 0.001), 1)

  # Upslope component (D-infinity)
  up <- dinf_accumulate(di, cbind(1, W, slope))
  n_up <- up[, 1]
  d_up <- (up[, 2] / n_up) * (up[, 3] / n_up) * sqrt(n_up * res^2)

  # Targets: stream cells (or none, so paths end at the outlets)
  target <- rep(FALSE, length(cells))
  if (!is.null(streams_file)) {
    s <- sf::st_transform(sf::st_read(streams_file, quiet = TRUE), terra::crs(dem))
    if (nrow(s) > 0) {
      sr <- terra::rasterize(terra::vect(s), dem, touches = TRUE)
      if (stream_buffer_m > 0) {
        n <- max(1, round(stream_buffer_m / res))
        sr <- terra::focal(sr, w = 2 * n + 1, fun = "max", na.rm = TRUE)
      }
      target <- !is.na(grid_values(sr)) & grid_values(sr) > 0
    }
  }

  # Downslope component (D8), from the lowest cells up so each cell's
  # downstream value is known when it is reached
  step_len <- res * ifelse(d8_code_vec(d8) %in% c(2L, 8L, 32L, 128L), sqrt(2), 1)
  cost <- step_len / (W * slope)
  d_dn <- rep(NA_real_, length(cells))
  reached <- rep(FALSE, length(cells))
  ds <- d8$ds
  for (i in order(d8$elev)) {
    if (target[i]) { d_dn[i] <- 0; reached[i] <- TRUE; next }
    j <- ds[i]
    if (is.na(j)) {
      d_dn[i] <- cost[i]                       # leaves the watershed here
    } else {
      d_dn[i] <- cost[i] + d_dn[j]
      reached[i] <- reached[j]
    }
  }
  ic <- log10(d_up / d_dn)
  ic[target] <- NA

  if (!is.null(streams_file)) {
    off <- mean(!reached[!target])
    if (off > 0.05) {
      warning(sprintf(paste("%.0f%% of the watershed drains out of it without reaching a stream;",
                            "its IC is measured to the watershed edge. A larger",
                            "stream_buffer_m may help if streams and the DEM are offset."),
                      100 * off), call. = FALSE)
    }
  }

  to_raster <- function(x, name) {
    r <- terra::rast(dem)
    terra::values(r) <- as.vector(t(cells_to_matrix(d8, x)))
    names(r) <- name
    terra::mask(r, dem)
  }
  layers <- list(ic = to_raster(ic, "ic"),
                 ic_weight = to_raster(W, "ic_weight"),
                 flow_acc_dinf = to_raster(n_up * res^2 / 1e6, "flow_acc_dinf"))
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  vapply(names(layers), function(nm) {
    f <- file.path(out_dir, paste0(nm, stem, ".tif"))
    terra::writeRaster(layers[[nm]], f, filetype = "COG", datatype = "FLT4S",
                       NAflag = -9999, overwrite = TRUE)
    f
  }, character(1))
}

# D8 codes in route$cells order.
d8_code_vec <- function(d8) as.vector(pad(d8$code))[d8$cells]

# The weighting factor as a raster on the DEM's grid.
ic_weight <- function(dem, weight, window = 5) {
  if (identical(weight, "none")) {
    w <- dem * 0 + 1
  } else if (identical(weight, "roughness")) {
    # Residual topography: the DEM minus its local mean; roughness is the
    # local standard deviation of that residual (Cavalli et al. 2013)
    m   <- terra::focal(dem, w = window, fun = "mean", na.rm = TRUE)
    res <- dem - m
    ri  <- terra::focal(res, w = window, fun = "sd", na.rm = TRUE)
    ri_max <- terra::global(ri, "max", na.rm = TRUE)[[1]]
    w <- if (is.finite(ri_max) && ri_max > 0) 1 - ri / ri_max else dem * 0 + 1
  } else if (is.character(weight) && length(weight) == 1 && file.exists(weight)) {
    w <- terra::rast(weight)
    if (!terra::compareGeom(w, dem, stopOnError = FALSE)) {
      w <- terra::project(w, dem, method = "bilinear")
    }
  } else {
    stop("`weight` must be \"roughness\", \"none\", or the path of a raster.", call. = FALSE)
  }
  terra::mask(terra::clamp(w, lower = 0.001, upper = 1), dem)
}
