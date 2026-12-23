#' Soil loss with the Revised Universal Soil Loss Equation (RUSLE)
#'
#' Estimates average annual soil loss from sheet and rill erosion,
#' A = R x K x LS x C x P (Renard et al. 1997), on the common grid, in metric
#' units: A in t/ha/yr. Every factor is written as its own raster, so each can
#' be checked, mapped, or swapped.
#'
#' * **R**, rainfall erosivity (MJ mm / ha / h / yr): a number for the whole
#'   watershed, or a raster such as [rusle_r_from_precip()] makes from annual
#'   precipitation.
#' * **K**, soil erodibility: the `soil_kw` raster from [harmonize_soils()],
#'   converted from US customary units (times 0.1317) to t ha h / (ha MJ mm).
#'   Cells with no K (rock outcrop, water) get no soil loss estimate.
#' * **LS**, slope length and steepness, from the DEM by the unit contributing
#'   area method (Moore and Burch 1986): (As / 22.13)^0.4 x (sin b / 0.0896)^1.3,
#'   with As the specific catchment area from D-infinity (or D8) flow on the
#'   depression-filled DEM, capped at `max_slope_length_m`. RUSLE describes
#'   hillslopes, not channels, and the cap keeps flow accumulating down a
#'   valley from being treated as one very long slope.
#' * **C**, cover-management: a number, a C raster (such as one from
#'   [disturbance_weight()]), or land cover classes looked up in a table (see
#'   [rusle_c_template()]).
#' * **P**, support practice: 1 (none) by default.
#'
#' RUSLE gives long-term averages for hillslopes; it does not route sediment
#' to streams (see [connectivity_index()] for that), does not estimate gully,
#' channel, or mass-wasting erosion, and was built from rainfall on
#' agricultural plots. In snow-dominated mountains much of the runoff comes
#' from snowmelt, which R from rainfall leaves out. The default C values are
#' rough and uncalibrated. Treat the results as relative: which slopes are
#' likely to lose more soil than others.
#'
#' @param dem_file Path to the harmonized DEM.
#' @param k_file Path to the K-factor raster on the same grid.
#' @param r_factor R as a number or a raster path.
#' @param c_factor C as a number or a raster path; leave `NULL` to use
#'   `landcover_file`.
#' @param landcover_file Path to a land cover raster (NLCD classes) for C,
#'   looked up in `c_table`.
#' @param c_table Table with columns `code` and `c`, by default
#'   [rusle_c_template()].
#' @param p_factor P as a number or a raster path.
#' @param k_units `"us"` if K is in US customary units (as SSURGO gives it),
#'   `"si"` if already metric.
#' @param routing `"dinf"` or `"d8"` flow for the contributing area.
#' @param max_slope_length_m Largest contributing area per unit width (about
#'   the slope length) used in LS.
#' @param eps Height step used when filling depressions; see [terrain_layers()].
#' @param out_dir Folder for the rasters.
#'
#' @return A named vector of raster paths, named after the DEM: `rusle_r`,
#'   `rusle_k`, `rusle_ls`, `rusle_c`, `rusle_p`, and `rusle_a` (soil loss,
#'   t/ha/yr).
#' @references Renard, K. G., et al. (1997). Predicting soil erosion by water:
#'   a guide to conservation planning with the Revised Universal Soil Loss
#'   Equation (RUSLE). USDA Agriculture Handbook 703.
#'
#'   Moore, I. D., and Burch, G. J. (1986). Physical basis of the
#'   length-slope factor in the Universal Soil Loss Equation. Soil Science
#'   Society of America Journal, 50, 1294-1298.
#' @export
#' @examples
#' \dontrun{
#' r <- rusle_r_from_precip(precip_normal_file, out_file = "4_product/data/rusle_r_source.tif")
#' rusle(dem_final, soils_final[["soil_kw"]], r_factor = r,
#'       landcover_file = landcover_final[["land_cover_2024"]])
#' }
rusle <- function(dem_file, k_file, r_factor, c_factor = NULL, landcover_file = NULL,
                  c_table = rusle_c_template(), p_factor = 1, k_units = c("us", "si"),
                  routing = c("dinf", "d8"), max_slope_length_m = 300, eps = 0.001,
                  out_dir = "4_product/data") {
  k_units <- match.arg(k_units)
  routing <- match.arg(routing)
  if (is.null(c_factor) == is.null(landcover_file)) {
    stop("Give C as either `c_factor` (a number or raster) or `landcover_file`, not both.",
         call. = FALSE)
  }
  dem <- square_dem(dem_file, "rusle()")
  layer <- function(x, what) {
    if (is.numeric(x) && length(x) == 1) {
      r <- terra::rast(dem); terra::values(r) <- x; return(r)
    }
    r <- terra::rast(x)[[1]]
    if (!terra::compareGeom(r, dem, stopOnError = FALSE)) {
      stop("The ", what, " raster ", basename(x), " is not on the DEM's grid; ",
           "harmonize it to the common grid first.", call. = FALSE)
    }
    r
  }
  k <- layer(k_file, "K") * (if (k_units == "us") 0.1317 else 1)
  rr <- layer(r_factor, "R")
  cc <- if (!is.null(c_factor)) layer(c_factor, "C") else
    c_from_landcover(layer(landcover_file, "land cover"), c_table)
  pp <- layer(p_factor, "P")

  fa <- area_and_slope(dem, routing, eps)
  as <- min(fa$sca, max_slope_length_m)
  ls <- (as / 22.13)^0.4 * (sin(fa$slope) / 0.0896)^1.3
  a <- rr * k * ls * cc * pp
  layers <- lapply(list(rusle_r = rr, rusle_k = k, rusle_ls = ls, rusle_c = cc,
                        rusle_p = pp, rusle_a = a), terra::mask, mask = dem)
  out <- write_terrain(layers, dem_file, out_dir)
  m <- terra::global(layers$rusle_a, "mean", na.rm = TRUE)[1, 1]
  message("Mean soil loss ", signif(m, 3), " t/ha/yr over cells with all factors")
  out
}

#' Rainfall erosivity (R-factor) from annual precipitation
#'
#' Estimates the RUSLE R-factor from mean annual precipitation P (mm) with
#' the relation Renard and Freimund (1994) fitted across the United States:
#' R = 0.0483 x P^1.61 for P up to 850 mm, and
#' R = 587.8 - 1.219 P + 0.004105 P^2 above, in MJ mm / ha / h / yr.
#' The precipitation raster can be the gridMET 1991-2020 normal from
#' [harmonize_climate()].
#'
#' The relation predicts erosivity from total rainfall, so it is rough,
#' especially in mountains where much precipitation falls as snow (it then
#' overstates R) or in short intense storms. Where a published R map (such as
#' the isoerodent maps in USDA Agriculture Handbook 703) or local storm
#' records are available, use them instead.
#'
#' @param precip_file Path to a raster of mean annual precipitation in mm.
#' @param out_file Where to write the R raster.
#'
#' @return The path of `out_file`.
#' @references Renard, K. G., and Freimund, J. R. (1994). Using monthly
#'   precipitation data to estimate the R-factor in the revised USLE. Journal
#'   of Hydrology, 157, 287-306.
#' @export
rusle_r_from_precip <- function(precip_file, out_file) {
  p <- terra::rast(precip_file)[[1]]
  r <- terra::ifel(p <= 850, 0.0483 * p^1.61, 587.8 - 1.219 * p + 0.004105 * p^2)
  names(r) <- "rusle_r"
  dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
  terra::writeRaster(r, out_file, filetype = "COG", datatype = "FLT4S", NAflag = -9999,
                     overwrite = TRUE)
  out_file
}

#' Starting C-factor values for NLCD land cover classes
#'
#' Returns the path of a table of RUSLE cover-management (C) values for the
#' 16 NLCD land cover classes, with the range of values commonly used for
#' each class. The values are rough midpoints, not calibrated for any place,
#' and undisturbed forest in particular can lose far more soil after fire or
#' logging. Copy the table, change the `c` column for your landscape, and pass
#' your copy to [rusle()] as `c_table`; or build a C raster that accounts for
#' disturbance with [disturbance_weight()].
#'
#' @return Path to the CSV: `code`, `class`, `c`, `typical_range`, `note`.
#' @export
#' @examples
#' read.csv(rusle_c_template())
rusle_c_template <- function() {
  system.file("extdata", "rusle_c_nlcd_template.csv", package = "watershedharmonize",
              mustWork = TRUE)
}

c_from_landcover <- function(lc, c_table) {
  tab <- if (is.data.frame(c_table)) c_table else utils::read.csv(c_table)
  if (!all(c("code", "c") %in% names(tab))) {
    stop("`c_table` needs columns `code` and `c`.", call. = FALSE)
  }
  if (any(is.na(tab$c) | tab$c < 0 | tab$c > 1)) {
    stop("C values must be between 0 and 1.", call. = FALSE)
  }
  codes <- unique(stats::na.omit(terra::values(lc, mat = FALSE)))
  missing <- setdiff(codes, tab$code)
  if (length(missing) > 0) {
    warning("Land cover classes with no C value (left as NA): ",
            paste(sort(missing), collapse = ", "), call. = FALSE)
  }
  terra::classify(lc * 1, cbind(tab$code, tab$c), others = NA)   # * 1 drops class labels
}
