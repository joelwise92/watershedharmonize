#' Download National Wetlands Inventory wetlands for a watershed
#'
#' Downloads the U.S. Fish and Wildlife Service National Wetlands Inventory
#' (NWI) wetland and deepwater habitat polygons that touch a watershed from
#' the NWI wetlands map service, and saves them unchanged. Polygons that
#' cross the boundary are kept whole; [harmonize_wetlands()] clips them.
#'
#' The service returns at most 500 features per request, so the query is
#' paged. NWI is mapped from aerial imagery and misses some wetlands (such as
#' small, forested, or drier ones); its date and quality vary by area.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param attempts Tries per page before giving up.
#' @param wait_s Seconds to wait after the first failed try; the wait grows
#'   with each try.
#' @param out_dir Folder for the download.
#' @param meta_dir Folder for the layer description.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the file exists.
#'
#' @return The path of the saved wetlands, `nwi_wetlands_huc12_<HUC12>.gpkg`.
#'
#' @seealso [harmonize_wetlands()].
#' @export
#' @examples
#' \dontrun{
#' wet_file <- get_wetlands(ws_file)
#' }
get_wetlands <- function(watershed_file, attempts = 4, wait_s = 15,
                         out_dir = "1_input/wetlands",
                         meta_dir = "1_input/source_metadata/wetlands",
                         log_path = "1_input/retrieval_log.csv", refresh = FALSE) {
  ws  <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- ws$huc12[1]
  out_file <- file.path(out_dir, paste0("nwi_wetlands_huc12_", huc, ".gpkg"))
  if (file.exists(out_file) && !refresh) {
    message("Using existing wetland download: ", out_file)
    return(out_file)
  }
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  download_metadata(c("nwi_wetlands_layer.json" = paste0(nwi_url(), "?f=pjson")), meta_dir)
  wet <- arcgis_features(nwi_url(), ws, nwi_fields, page_size = 500, attempts = attempts,
                         wait_s = wait_s, order_field = "OBJECTID", what = "NWI wetlands")
  sf::st_write(wet, out_file, delete_dsn = TRUE, quiet = TRUE)
  message(nrow(wet), " NWI wetland polygon(s) touch ", huc_label(huc), " ", huc)
  log_retrieval(
    layer   = "wetlands",
    source  = "U.S. Fish and Wildlife Service National Wetlands Inventory, Wetlands map service layer 0",
    url     = nwi_url(),
    version = paste0(nrow(wet), " polygons"),
    file    = out_file,
    log_path = log_path
  )
  out_file
}

#' Clip wetlands to the watershed and decode their Cowardin codes
#'
#' Reprojects the wetlands from [get_wetlands()], clips them to the
#' watershed, adds each polygon's area inside the watershed, splits the
#' Cowardin code (`ATTRIBUTE`, such as `PEM1A`) into its system, class, and
#' water regime with their names (see [nwi_codes_path()]), and renames
#' attributes with the crosswalk. `wetland_area_km2` still describes the
#' whole polygon.
#'
#' Only the first class of a mixed code (such as `PSS1/EM1A`) is named; the
#' full code is kept in `cowardin_code`. Codes that do not follow the usual
#' pattern get `NA` for the parts.
#'
#' @param wetlands_file Path from [get_wetlands()].
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param crs EPSG code of the output coordinate system.
#' @param clip_dir Folder for the clipped wetlands before renaming.
#' @param out_dir Folder for the final file.
#'
#' @return The path of the final wetlands, `wetlands_<HUC12>.gpkg`.
#' @export
harmonize_wetlands <- function(wetlands_file, watershed_file, crs = 5070,
                               clip_dir = "3_incremental/clipped", out_dir = "4_product/data") {
  ws   <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), crs)
  huc  <- ws$huc12[1]
  ws_g <- sf::st_union(sf::st_make_valid(sf::st_geometry(ws)))
  wet  <- sf::st_zm(sf::st_transform(sf::st_read(wetlands_file, quiet = TRUE), crs))
  if (nrow(wet) > 0) {
    wet <- suppressWarnings(sf::st_intersection(sf::st_make_valid(wet), ws_g))
    wet <- suppressWarnings(sf::st_collection_extract(wet, "POLYGON"))
  }
  wet$area_in_watershed_km2 <- round(as.numeric(sf::st_area(wet)) / 1e6, 6)
  parts <- cowardin_parts(wet$ATTRIBUTE)
  for (nm in names(parts)) wet[[nm]] <- parts[[nm]]
  dir.create(clip_dir, recursive = TRUE, showWarnings = FALSE)
  clipped <- file.path(clip_dir, paste0("wetlands_", huc, ".gpkg"))
  sf::st_write(wet, clipped, delete_dsn = TRUE, quiet = TRUE)
  harmonize_attributes(clipped, "wetlands", out_dir = out_dir)
}

#' Path to the NWI Cowardin code table
#'
#' Names of the Cowardin systems, classes, and nontidal water regimes used to
#' decode NWI wetland codes in [harmonize_wetlands()].
#'
#' @return The path of `nwi_codes.csv` in the installed package.
#' @export
#' @examples
#' read.csv(nwi_codes_path())
nwi_codes_path <- function() {
  system.file("extdata", "nwi_codes.csv", package = "watershedharmonize", mustWork = TRUE)
}

nwi_url <- function() {
  "https://fwspublicservices.wim.usgs.gov/wetlandsmapservice/rest/services/Wetlands/MapServer/0"
}

nwi_fields <- list(character = c("ATTRIBUTE", "WETLAND_TYPE", "QAQC_CODE"),
                   numeric   = c("ACRES"))

# Split Cowardin codes into system, first class, and water regime, with names.
# Pattern: system letter, optional subsystem digit (not for palustrine),
# two-letter class, optional subclass digits, then optional mixed class
# (/XX9), then the water regime letter, then special modifiers (lowercase).
cowardin_parts <- function(code) {
  tab <- utils::read.csv(nwi_codes_path(), stringsAsFactors = FALSE)
  pat <- "^([MERLP])([0-9]?)([A-Z]{2})[0-9]*(/[A-Z]{0,2}[0-9]*)?([A-Z])?"
  ok  <- !is.na(code) & grepl(pat, code)
  get <- function(i) { out <- rep(NA_character_, length(code)); out[ok] <- sub(paste0(pat, ".*$"), paste0("\\", i), code[ok]); out[out == ""] <- NA; out }
  system <- get(1); class <- get(3); regime <- get(5)
  name <- function(part, x) tab$name[tab$part == part][match(x, tab$code[tab$part == part])]
  data.frame(system_code = system, system_name = name("system", system),
             class_code = class, class_name = name("class", class),
             water_regime_code = regime, water_regime_name = name("water_regime", regime),
             stringsAsFactors = FALSE)
}
