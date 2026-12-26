#' Post-fire debris-flow likelihood (USGS M1 model)
#'
#' Estimates the likelihood of a debris flow from each stream segment's
#' catchment in a design storm, with the M1 model of Staley et al. (2017)
#' that the USGS uses for post-fire hazard assessments in the western
#' United States:
#'
#' p = e^X / (1 + e^X), with X = B + Ct T R + Cf F R + Cs S R
#'
#' where R is the peak rainfall accumulation (mm) over 15, 30, or 60 minutes,
#' and for the catchment draining to each segment:
#'
#' * T, the proportion with both moderate or high burn severity and slope of
#'   at least 23 degrees;
#' * F, the mean dNBR / 1000;
#' * S, the mean KF-factor (fine-earth soil erodibility).
#'
#' B, Ct, Cf, and Cs are the published coefficients for the chosen duration.
#' For each segment the function also gives the rainfall at which the
#' likelihood reaches 50 % (`r50_mm`), solved from the same equation, and the
#' USGS likelihood class (0-20, 20-40, 40-60, 60-80, 80-100 %).
#'
#' **dNBR.** MTBS burn severity comes as classes. Give `dnbr_file` (the
#' differenced Normalized Burn Ratio, such as from an MTBS fire bundle or a
#' BAER assessment) for the real values; otherwise each class gets a typical
#' dNBR from `dnbr_by_class` (by default the middle of the usual dNBR range
#' for the class), and `dnbr_source` in the output says the values are
#' estimated. Moderate and high severity for T come from the severity classes
#' either way.
#'
#' **Limits.** The model was fitted to debris flows in the first year or two
#' after fire, mostly in southern California, and is applied across the
#' western United States. Catchments are routed by D8 flow on the
#' depression-filled DEM, so they stop at the DEM's edge. Segments fed from
#' upstream watersheds have only part of their catchment, and are flagged in
#' `edge_catchment` (routed area under 90 % of NHD's drainage area, when the
#' streams have `drainage_area_km2`); build the larger watershed (a HUC10)
#' to assess them.
#' Results for large catchments (more than about 8 km2) or barely burned ones
#' are less meaningful; `area_km2` and `pct_mod_high` let you leave them out.
#'
#' @param dem_file Path to the harmonized DEM.
#' @param streams_file Path to the stream segments (one line per segment).
#' @param severity_file Path to an MTBS burn severity raster (classes 0-6, as
#'   [harmonize_fires()] writes) on the DEM's grid.
#' @param kf_file Path to the KF-factor raster (`soil_kf` from
#'   [harmonize_soils()]) on the DEM's grid.
#' @param rainfall_mm Design storm peak rainfall accumulations in mm over
#'   `duration` minutes, one likelihood column each. The defaults, 6 and
#'   10 mm in 15 minutes, are 24 and 40 mm/h, intensities often used in USGS
#'   assessments.
#' @param duration Rainfall duration in minutes: 15, 30, or 60.
#' @param dnbr_file Optional dNBR raster on the DEM's grid (raw dNBR, not
#'   divided by 1000).
#' @param dnbr_by_class dNBR assumed for each MTBS severity code when
#'   `dnbr_file` is not given.
#' @param eps Height step used when filling depressions; see [terrain_layers()].
#' @param out_file Path of the GeoPackage to write.
#'
#' @return The path of `out_file`: the stream segments with their attributes
#'   and `area_km2`, `pct_mod_high` (percent of the catchment burned at
#'   moderate or high severity), `T`, `F`, `S`, `dnbr_source`,
#'   `edge_catchment`, then for each design storm `p_<R>mm` and
#'   `class_<R>mm`, and `r50_mm`.
#' @references Staley, D. M., et al. (2017). Prediction of spatially explicit
#'   rainfall intensity-duration thresholds for post-fire debris-flow
#'   generation in the western United States. Geomorphology, 278, 149-162.
#' @export
#' @examples
#' \dontrun{
#' debris_flow_likelihood(dem_final, streams_final,
#'                        severity_file = fire_final[["fire_severity_2021"]],
#'                        kf_file = soils_final[["soil_kf"]],
#'                        out_file = "4_product/data/debris_flow_100301030801.gpkg")
#' }
debris_flow_likelihood <- function(dem_file, streams_file, severity_file, kf_file,
                                   rainfall_mm = c(6, 10), duration = 15, dnbr_file = NULL,
                                   dnbr_by_class = c(`0` = 0, `1` = 50, `2` = 185, `3` = 465,
                                                     `4` = 800, `5` = 0),
                                   eps = 0.001,
                                   out_file = "4_product/data/debris_flow.gpkg") {
  co <- m1_coefficients(duration)
  dem <- square_dem(dem_file, "debris_flow_likelihood()")
  on_grid <- function(f, what) {
    r <- terra::rast(f)[[1]]
    if (!terra::compareGeom(r, dem, stopOnError = FALSE)) {
      stop("The ", what, " raster ", basename(f), " is not on the DEM's grid; ",
           "harmonize it to the common grid first.", call. = FALSE)
    }
    r
  }
  sev <- on_grid(severity_file, "burn severity") * 1      # * 1 drops class labels
  kf  <- on_grid(kf_file, "KF") * 1
  dnbr <- if (!is.null(dnbr_file)) on_grid(dnbr_file, "dNBR") else
    terra::classify(sev, cbind(as.numeric(names(dnbr_by_class)), dnbr_by_class), others = NA)

  # Routing on the filled DEM; weights accumulated downslope give catchment sums
  L <- terra::res(dem)[1]
  filled <- fill_depressions(terra::as.matrix(dem, wide = TRUE), eps)
  d8 <- d8_routing(filled, L)
  slope_deg <- terra::terrain(matrix_to_raster(filled, dem), "slope", unit = "degrees")
  grid_vals <- function(r) as.vector(pad(terra::as.matrix(r, wide = TRUE)))[d8$cells]
  sv <- grid_vals(sev); sl <- grid_vals(slope_deg); dn <- grid_vals(dnbr); k <- grid_vals(kf)
  inside <- !is.na(grid_vals(dem))
  acc <- function(w) flow_accumulation(d8, weight = w)
  n_all  <- acc(as.numeric(inside))
  burned <- acc(as.numeric(inside & sv %in% c(3, 4)))
  t_cnt  <- acc(as.numeric(inside & sv %in% c(3, 4) & !is.na(sl) & sl >= 23))
  f_sum  <- acc(ifelse(inside & !is.na(dn), dn / 1000, 0)); f_n <- acc(as.numeric(inside & !is.na(dn)))
  s_sum  <- acc(ifelse(inside & !is.na(k), k, 0));          s_n <- acc(as.numeric(inside & !is.na(k)))
  as_r <- function(m) matrix_to_raster(m, dem)
  n_r <- as_r(n_all)

  st <- sf::st_read(streams_file, quiet = TRUE)
  st <- sf::st_transform(st, sf::st_crs(terra::crs(dem)))
  # Each segment's outlet: of the cells it touches, the one with the largest
  # catchment. Cells shared with another segment (junctions) are left out
  # where possible, since a junction cell already drains the other branch.
  touched <- lapply(seq_len(nrow(st)), function(i)
    terra::cells(n_r, terra::vect(st[i, ]), touches = TRUE)[, "cell"])
  shared <- as.numeric(names(which(table(unlist(touched)) > 1)))
  vals <- terra::values(n_r, mat = FALSE)
  outlet <- vapply(touched, function(cl) {
    own <- setdiff(cl, shared)
    if (length(own) > 0 && any(!is.na(vals[own]))) cl <- own
    a <- vals[cl]
    if (length(cl) == 0 || all(is.na(a))) NA_real_ else cl[which.max(a)]
  }, numeric(1))
  at <- function(m) as.vector(t(m))[outlet]
  n <- at(n_all)
  out <- st
  out$area_km2 <- round(n * L^2 / 1e6, 4)
  out$pct_mod_high <- round(100 * at(burned) / n, 2)
  out$T <- round(at(t_cnt) / n, 4)
  out$F <- round(at(f_sum) / at(f_n), 4)
  out$S <- round(at(s_sum) / at(s_n), 4)
  out$dnbr_source <- if (is.null(dnbr_file)) "estimated from severity class" else basename(dnbr_file)
  # A catchment larger than the DEM (inflow from upstream watersheds) shows up
  # as a routed area well below NHD's drainage area for the segment
  out$edge_catchment <- if ("drainage_area_km2" %in% names(st)) {
    !is.na(st$drainage_area_km2) & out$area_km2 < 0.9 * st$drainage_area_km2
  } else NA
  slope_term <- with(out, co[["Ct"]] * T + co[["Cf"]] * F + co[["Cs"]] * S)
  for (R in rainfall_mm) {
    X <- co[["B"]] + slope_term * R
    p <- exp(X) / (1 + exp(X))
    tag <- paste0(format(R, trim = TRUE), "mm")
    out[[paste0("p_", tag)]] <- round(p, 4)
    out[[paste0("class_", tag)]] <- as.character(cut(100 * p, c(0, 20, 40, 60, 80, 100),
                                                     labels = c("0-20%", "20-40%", "40-60%",
                                                                "60-80%", "80-100%"),
                                                     include.lowest = TRUE))
  }
  # Rainfall for a 50 % likelihood: ln(1) = 0, so R = -B / (Ct T + Cf F + Cs S)
  out$r50_mm <- round(ifelse(slope_term > 0, -co[["B"]] / slope_term, NA_real_), 2)
  out$duration_min <- duration
  dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
  sf::st_write(out, out_file, delete_dsn = TRUE, quiet = TRUE)
  hi <- out[[paste0("p_", format(max(rainfall_mm), trim = TRUE), "mm")]]
  message(nrow(out), " segment(s); ", sum(hi >= 0.4, na.rm = TRUE),
          " at 40 % likelihood or more in the ", max(rainfall_mm), " mm / ", duration,
          "-minute storm")
  out_file
}

# Staley et al. (2017) M1 coefficients for a rainfall duration in minutes.
m1_coefficients <- function(duration) {
  tab <- list(`15` = c(B = -3.63, Ct = 0.41, Cf = 0.67, Cs = 0.70),
              `30` = c(B = -3.61, Ct = 0.26, Cf = 0.39, Cs = 0.50),
              `60` = c(B = -3.21, Ct = 0.17, Cf = 0.20, Cs = 0.22))
  co <- tab[[as.character(duration)]]
  if (is.null(co)) stop("`duration` must be 15, 30, or 60 minutes.", call. = FALSE)
  co
}
