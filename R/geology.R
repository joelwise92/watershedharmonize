#' Download USGS State Geologic Map Compilation units for a watershed
#'
#' Downloads the geologic map units of the USGS State Geologic Map
#' Compilation (SGMC; Horton and others, 2017) that touch a watershed and
#' saves them unchanged. SGMC joins the 48 conterminous state geologic maps
#' (1:50,000 to 1:1,000,000 scale) with standardized lithology and age; units
#' are not reconciled across state lines.
#'
#' The units come from the ScienceBase copy of the SGMC feature service, with
#' its field names changed to lower case. If it fails, the USGS energy
#' program's copy is tried (in December 2026 that copy began refusing public
#' requests); the log records which was used.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param attempts Tries per page before giving up.
#' @param out_dir Folder for the download.
#' @param meta_dir Folder for the layer description.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the file exists.
#'
#' @return The path of the saved units, `sgmc_geology_huc12_<HUC12>.gpkg`.
#'
#' @references Horton, J.D., San Juan, C.A., and Stoeser, D.B. (2017). The
#'   State Geologic Map Compilation (SGMC) geodatabase of the conterminous
#'   United States (ver. 1.1, August 2017). U.S. Geological Survey Data
#'   Series 1052. doi:10.3133/ds1052
#'
#' @seealso [harmonize_geology()].
#' @export
#' @examples
#' \dontrun{
#' geo_file <- get_geology(ws_file)
#' }
get_geology <- function(watershed_file, attempts = 3, out_dir = "1_input/geology",
                        meta_dir = "1_input/source_metadata/geology",
                        log_path = "1_input/retrieval_log.csv", refresh = FALSE) {
  ws  <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- ws$huc12[1]
  out_file <- file.path(out_dir, paste0("sgmc_geology_huc12_", huc, ".gpkg"))
  if (file.exists(out_file) && !refresh) {
    message("Using existing geology download: ", out_file)
    return(out_file)
  }
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  src <- sgmc_sources()
  geo <- NULL
  for (i in seq_along(src)) {
    geo <- tryCatch(
      arcgis_features(src[[i]]$url, ws, src[[i]]$fields, order_field = src[[i]]$oid,
                      attempts = attempts, what = "SGMC geologic units"),
      error = function(e) {
        if (i < length(src)) message("The ", names(src)[i], " SGMC service failed (",
                                     conditionMessage(e), "); trying the ", names(src)[i + 1],
                                     " copy.")
        else stop(e)
        NULL
      })
    if (!is.null(geo)) { used <- i; break }
  }
  names(geo)[names(geo) != attr(geo, "sf_column")] <-
    sgmc_rename(names(geo)[names(geo) != attr(geo, "sf_column")])
  # The ScienceBase copy lacks ref_id; every output has the same columns
  # (the lower-case names, as sgmc_rename() gives for either copy)
  lower_names <- src$`USGS energy program`$fields$character
  for (a in setdiff(lower_names, names(geo))) geo[[a]] <- NA_character_
  download_metadata(stats::setNames(paste0(src[[used]]$url, "?f=pjson"),
                                    paste0("sgmc_", names(src)[used], "_layer.json")), meta_dir)
  sf::st_write(geo, out_file, delete_dsn = TRUE, quiet = TRUE)
  message(nrow(geo), " SGMC polygon(s), ", length(unique(geo$unit_link)), " unit(s), touch ", huc_label(huc), " ", huc)
  log_retrieval(
    layer   = "geology",
    source  = paste("USGS State Geologic Map Compilation (SGMC), ver. 1.1, from the",
                    names(src)[used], "feature service"),
    url     = src[[used]]$url,
    version = paste0(nrow(geo), " polygons, ", length(unique(geo$unit_link)), " units"),
    file    = out_file,
    log_path = log_path
  )
  out_file
}

#' Clip geologic units to the watershed and merge their pieces
#'
#' Reprojects the units from [get_geology()], clips them to the watershed,
#' merges the pieces of each map unit into one feature, adds each unit's area
#' and percent of the watershed, turns blank text into `NA`, and renames the
#' attributes with the crosswalk (`age_min` and `age_max` become
#' `age_youngest` and `age_oldest`).
#'
#' @param geology_file Path from [get_geology()].
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param crs EPSG code of the output coordinate system.
#' @param clip_dir Folder for the clipped units before renaming.
#' @param out_dir Folder for the final file.
#'
#' @return The path of the final units, `geology_<HUC12>.gpkg`, largest first.
#' @export
harmonize_geology <- function(geology_file, watershed_file, crs = 5070,
                              clip_dir = "3_incremental/clipped", out_dir = "4_product/data") {
  ws   <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), crs)
  huc  <- ws$huc12[1]
  ws_g <- sf::st_union(sf::st_make_valid(sf::st_geometry(ws)))
  geo  <- sf::st_transform(sf::st_read(geology_file, quiet = TRUE), crs)
  attrs <- setdiff(names(geo), attr(geo, "sf_column"))
  if (nrow(geo) > 0) {
    geo <- suppressWarnings(sf::st_intersection(sf::st_make_valid(geo), ws_g))
    geo <- suppressWarnings(sf::st_collection_extract(geo, "POLYGON"))
    # One feature per map unit
    parts <- split(seq_len(nrow(geo)), geo$unit_link)
    geo <- do.call(rbind, lapply(parts, function(i) {
      sf::st_sf(sf::st_drop_geometry(geo)[i[1], attrs, drop = FALSE],
                geometry = sf::st_union(sf::st_geometry(geo)[i]))
    }))
    for (a in attrs) if (is.character(geo[[a]])) geo[[a]][trimws(geo[[a]]) == ""] <- NA
  }
  area <- as.numeric(sf::st_area(geo)) / 1e6
  geo$area_in_watershed_km2 <- round(area, 4)
  geo$percent_of_watershed  <- round(100 * area / (as.numeric(sf::st_area(ws_g)) / 1e6), 2)
  geo <- geo[order(-geo$area_in_watershed_km2), ]
  dir.create(clip_dir, recursive = TRUE, showWarnings = FALSE)
  clipped <- file.path(clip_dir, paste0("geology_", huc, ".gpkg"))
  sf::st_write(geo, clipped, delete_dsn = TRUE, quiet = TRUE)
  harmonize_attributes(clipped, "geology", out_dir = out_dir)
}

# SGMC services, in the order tried, with the fields each one names.
sgmc_sources <- function() {
  lower <- c("state", "orig_label", "sgmc_label", "unit_link", "unit_name", "age_min", "age_max",
             "major1", "major2", "major3", "minor1", "minor2", "minor3", "minor4", "minor5",
             "incidental", "indetermin", "ref_id", "reference", "generalize", "digital_ur",
             "ngmdb1", "ngmdb2", "ngmdb3")
  upper <- c("STATE", "ORIG_LABEL", "SGMC_LABEL", "UNIT_LINK", "UNIT_NAME", "AGE_MIN", "AGE_MAX",
             "MAJOR1", "MAJOR2", "MAJOR3", "MINOR1", "MINOR2", "MINOR3", "MINOR4", "MINOR5",
             "INCIDENTAL", "INDETERMINATE", "REFERENCE", "GENERALIZED_LITH", "DIGITAL_URL",
             "NGMDB1", "NGMDB2", "NGMDB3")
  list(
    ScienceBase = list(
      url = paste0("https://services.arcgis.com/v01gqwM5QqNysAAi/ArcGIS/rest/services/",
                   "SB_5888bf4fe4b05ccb964bab9d_USGS_SGMC_feature/FeatureServer/3"),
      oid = "OBJECTID", fields = list(character = upper, numeric = character(0))),
    `USGS energy program` = list(
      url = "https://energy.usgs.gov/arcgis/rest/services/Hosted/State_Geological_Map_Compilation/FeatureServer/1",
      oid = "fid", fields = list(character = lower, numeric = character(0))))
}

# Field names of either service, as the energy program service names them.
sgmc_rename <- function(x) {
  map <- c(INDETERMINATE = "indetermin", GENERALIZED_LITH = "generalize",
           DIGITAL_URL = "digital_ur")
  out <- ifelse(x %in% names(map), map[x], tolower(x))
  unname(out)
}
