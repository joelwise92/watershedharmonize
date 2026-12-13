#' Soil erodibility (K-factor) for each map unit
#'
#' Reduces SSURGO component and horizon records to one row per map unit:
#'
#' 1. **Component K**: the K value of the first horizon from the top that has
#'    one. This skips organic (O) horizons, which have no K-factor.
#' 2. **Map unit K**: the mean of component K values weighted by component
#'    percent (`comppct_r`), using only components that have K.
#' 3. **Percent without K**: the share of the map unit made up of components
#'    with no K (rock outcrop, rubble land, pits, water).
#'
#' Steps 1 and 2 are done separately for `kwfact` (whole soil, including rock
#' fragments) and `kffact` (fine earth only). Step 3 is based on `kwfact`.
#'
#' @param horizons A data frame of horizon records with columns `mukey`,
#'   `cokey`, `comppct_r`, `hzdept_r`, `kwfact`, and `kffact`, such as the
#'   horizons file from [get_soils()] read with [utils::read.csv()].
#'
#' @return A data frame with one row per map unit: `mukey`, `k_whole`,
#'   `k_fine`, and `pct_no_k`.
#'
#' @export
#' @examples
#' hz <- data.frame(
#'   mukey = "1", cokey = c("a", "a", "b"), comppct_r = c(70, 70, 30),
#'   hzdept_r = c(0, 5, 0), kwfact = c(NA, 0.28, NA), kffact = c(NA, 0.32, NA))
#' soil_k_by_mapunit(hz)   # k_whole 0.28, pct_no_k 30
soil_k_by_mapunit <- function(horizons) {
  hz <- horizons
  hz$mukey  <- as.character(hz$mukey)
  hz$cokey  <- as.character(hz$cokey)
  hz$kwfact <- suppressWarnings(as.numeric(hz$kwfact))
  hz$kffact <- suppressWarnings(as.numeric(hz$kffact))

  # Step 1: one K value per component
  comp <- do.call(rbind, lapply(split(hz, hz$cokey), function(d) {
    data.frame(mukey     = d$mukey[1],
               comppct_r = d$comppct_r[1],
               kw        = first_k(d$kwfact, d$hzdept_r),
               kf        = first_k(d$kffact, d$hzdept_r))
  }))

  # Steps 2 and 3: one row per map unit
  mu <- do.call(rbind, lapply(split(comp, comp$mukey), function(d) {
    data.frame(mukey    = d$mukey[1],
               k_whole  = weighted_k(d$kw, d$comppct_r),
               k_fine   = weighted_k(d$kf, d$comppct_r),
               pct_no_k = 100 * sum(d$comppct_r[is.na(d$kw)]) / sum(d$comppct_r))
  }))
  rownames(mu) <- NULL
  mu
}

#' Put soil K-factors on the common grid
#'
#' Computes K-factors for each map unit with [soil_k_by_mapunit()], joins them
#' to the map unit polygons, and rasterizes three layers onto the watershed's
#' common grid (see [make_template()]), masked to the watershed:
#'
#' * `soil_kw`: whole-soil K-factor;
#' * `soil_kf`: fine-earth K-factor;
#' * `soil_pct_no_k`: percent of the map unit with no K-factor.
#'
#' Each cell takes the value of the polygon under its center. Rasters are
#' cloud-optimized GeoTIFFs with -9999 as the NoData value. The map unit
#' table is saved alongside them.
#'
#' @param soils_files The two paths from [get_soils()]: polygons, then
#'   horizons.
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param crs EPSG code of the output coordinate system.
#' @param resolution_m Cell size in meters.
#' @param out_dir Folder for the rasters and the map unit table.
#'
#' @return A named vector of four paths: `soil_kw`, `soil_kf`,
#'   `soil_pct_no_k` (`<name>_<HUC12>_<resolution>m.tif`), and `mapunits`
#'   (`soil_mapunits_<HUC12>.csv`).
#'
#' @export
#' @examples
#' \dontrun{
#' soil_rasters <- harmonize_soils(get_soils(ws_file), ws_file)
#' }
harmonize_soils <- function(soils_files, watershed_file, crs = 5070, resolution_m = 10,
                            out_dir = "4_product/data") {
  soils_files <- unname(soils_files)
  polys <- sf::st_read(soils_files[1], quiet = TRUE)
  hz    <- utils::read.csv(soils_files[2],
                           colClasses = c(mukey = "character", cokey = "character"))
  mu <- soil_k_by_mapunit(hz)

  polys$mukey <- as.character(polys$mukey)
  polys <- merge(polys, mu, by = "mukey", all.x = TRUE)

  ws       <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), crs)
  huc      <- ws$huc12[1]
  template <- make_template(ws, crs, resolution_m)
  pv       <- terra::vect(sf::st_transform(polys, crs))

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  layers <- c(soil_kw = "k_whole", soil_kf = "k_fine", soil_pct_no_k = "pct_no_k")
  files <- vapply(names(layers), function(nm) {
    r <- terra::rasterize(pv, template, field = layers[[nm]])
    r <- terra::mask(r, terra::vect(ws))
    names(r) <- nm
    f <- file.path(out_dir, paste0(nm, "_", huc, "_", resolution_m, "m.tif"))
    terra::writeRaster(r, f, filetype = "COG", datatype = "FLT4S",
                       NAflag = -9999, overwrite = TRUE)
    f
  }, character(1))

  mu_file <- file.path(out_dir, paste0("soil_mapunits_", huc, ".csv"))
  utils::write.csv(mu, mu_file, row.names = FALSE)
  c(files, mapunits = mu_file)
}

# K value of the first horizon (by depth) that has one.
first_k <- function(k, depth) {
  v <- k[order(depth)]
  v <- v[!is.na(v)]
  if (length(v) > 0) v[1] else NA_real_
}

# Weighted mean of x by w, using only non-missing x.
weighted_k <- function(x, w) {
  has <- !is.na(x)
  if (any(has)) sum(x[has] * w[has]) / sum(w[has]) else NA_real_
}
