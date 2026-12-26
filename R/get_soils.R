#' Download SSURGO soils for a watershed
#'
#' Downloads soil survey (SSURGO) data for a watershed from the NRCS Soil
#' Data Access service, using the soilDB package, and saves it unchanged:
#'
#' * the soil map unit polygons that touch the watershed, kept whole (not
#'   clipped), as a GeoPackage;
#' * the component and horizon records for those map units, including the
#'   K-factors `kwfact` (whole soil) and `kffact` (fine earth), as a CSV
#'   table.
#'
#' The survey areas with their version dates, and the map unit names, are
#' saved as source metadata (`ssurgo_survey_areas_<HUC12>.csv` and
#' `ssurgo_mapunits_<HUC12>.csv`), and the survey version dates are written to
#' the retrieval log. SSURGO is updated once a year, so the version date
#' tells you which edition you have.
#'
#' Soil Data Access sometimes returns an error object instead of a table
#' during outages; that stops with a message saying so, rather than failing
#' later with a confusing error.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column,
#'   such as the file from [get_watershed()].
#' @param out_dir Folder for the downloaded soils.
#' @param meta_dir Folder for the survey and map unit tables.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the files exist.
#'
#' @return A named vector of two paths: `polygons`
#'   (`ssurgo_mupolygons_huc12_<HUC12>.gpkg`) and `horizons`
#'   (`ssurgo_horizons_huc12_<HUC12>.csv`).
#'
#' @seealso [harmonize_soils()] to turn them into K-factor rasters.
#' @export
#' @examples
#' \dontrun{
#' soils_files <- get_soils(ws_file)
#' }
get_soils <- function(watershed_file,
                      out_dir = "1_input/soils",
                      meta_dir = "1_input/source_metadata/soils",
                      log_path = "1_input/retrieval_log.csv",
                      refresh = FALSE) {
  ws  <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), 4326)
  huc <- ws$huc12[1]
  files <- c(
    polygons = file.path(out_dir, paste0("ssurgo_mupolygons_huc12_", huc, ".gpkg")),
    horizons = file.path(out_dir, paste0("ssurgo_horizons_huc12_", huc, ".csv"))
  )
  if (all(file.exists(files)) && !refresh) {
    message("Using existing soils download: ", paste(files, collapse = ", "))
    return(files)
  }

  polys <- tryCatch(
    soilDB::SDA_spatialQuery(ws, what = "mupolygon", geomIntersection = FALSE),
    error = function(e) e)
  if (is.null(polys) || (is.data.frame(polys) && nrow(polys) == 0)) {
    stop("No SSURGO map units returned for ", huc_label(huc), " ", huc, ". Either SSURGO has no ",
         "coverage here or Soil Data Access returned nothing; if this watershed ",
         "worked before, wait and try again.", call. = FALSE)
  }
  polys <- check_sda(polys, "soil map unit polygons", huc)
  keys  <- sda_key_list(polys$mukey)

  horizons <- check_sda(soilDB::SDA_query(soil_sql("horizons", keys)),
                        "component and horizon records", huc)
  surveys  <- check_sda(soilDB::SDA_query(soil_sql("surveys", keys)),
                        "survey area records", huc)
  mapunits <- check_sda(soilDB::SDA_query(soil_sql("mapunits", keys)),
                        "map unit records", huc)

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  sf::st_write(polys, files[["polygons"]], delete_dsn = TRUE, quiet = TRUE)
  utils::write.csv(horizons, files[["horizons"]], row.names = FALSE)

  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(surveys, file.path(meta_dir, paste0("ssurgo_survey_areas_", huc, ".csv")), row.names = FALSE)
  utils::write.csv(mapunits, file.path(meta_dir, paste0("ssurgo_mapunits_", huc, ".csv")), row.names = FALSE)

  log_retrieval(
    layer   = "soils",
    source  = "NRCS SSURGO via Soil Data Access (soilDB::SDA_spatialQuery, SDA_query)",
    url     = "https://sdmdataaccess.nrcs.usda.gov",
    version = paste0("Survey ", paste(surveys$areasymbol, collapse = ", "),
                     ", version date ", paste(surveys$saverest, collapse = ", "),
                     "; soilDB ", utils::packageVersion("soilDB")),
    file    = paste(files, collapse = "; "),
    log_path = log_path
  )
  files
}

# Stop with a clear message when Soil Data Access returns something other
# than a table (an error object or NA), which happens during outages.
check_sda <- function(x, what, huc) {
  if (!is.data.frame(x)) {
    msg <- if (inherits(x, "error")) conditionMessage(x) else
      paste("returned", paste(class(x), collapse = "/"))
    stop("NRCS Soil Data Access did not return ", what, " for ", huc_label(huc), " ", huc, " (", msg,
         "). This is most likely a service outage, not a problem with the watershed. ",
         "Wait and try again.", call. = FALSE)
  }
  x
}

# Map unit keys as a comma-separated list for a SQL IN (...) clause. Keys are
# whole numbers; anything else is refused rather than pasted into a query.
sda_key_list <- function(mukey) {
  keys <- unique(trimws(as.character(mukey)))
  keys <- keys[!is.na(keys) & keys != ""]
  if (length(keys) == 0) stop("No map unit keys to query.", call. = FALSE)
  if (!all(grepl("^[0-9]+$", keys))) {
    stop("Unexpected map unit key from Soil Data Access: ",
         paste(utils::head(keys[!grepl("^[0-9]+$", keys)], 3), collapse = ", "), call. = FALSE)
  }
  paste(keys, collapse = ",")
}

# The Soil Data Access queries, by name.
soil_sql <- function(which, keys) {
  switch(which,
    horizons = paste0(
      "SELECT c.mukey, c.cokey, c.compname, c.compkind, c.comppct_r, c.majcompflag,
              h.hzname, h.hzdept_r, h.hzdepb_r, h.kwfact, h.kffact
       FROM component c LEFT JOIN chorizon h ON c.cokey = h.cokey
       WHERE c.mukey IN (", keys, ")
       ORDER BY c.mukey, c.comppct_r DESC, h.hzdept_r"),
    surveys = paste0(
      "SELECT DISTINCT l.areasymbol, l.areaname, s.saverest
       FROM mapunit m
       INNER JOIN legend l ON m.lkey = l.lkey
       INNER JOIN sacatalog s ON l.areasymbol = s.areasymbol
       WHERE m.mukey IN (", keys, ")"),
    mapunits = paste0(
      "SELECT mukey, musym, muname, mukind FROM mapunit WHERE mukey IN (", keys, ")"),
    stop("Unknown soil query: ", which)
  )
}
