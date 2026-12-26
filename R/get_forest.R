#' Download LANDFIRE forest structure for a watershed
#'
#' Requests LANDFIRE products, by default 2024 canopy cover (`LF2024_CC`) and
#' canopy height (`LF2024_CH`), from the LANDFIRE Product Service using the
#' rlandfire package. The area requested is the watershed plus a buffer, in
#' the output coordinate system. The zip that LANDFIRE returns is saved
#' unchanged, with a short record of the request as source metadata.
#'
#' LANDFIRE asks for an email address with each request. Pass it as `email`,
#' or save it once as `LANDFIRE_EMAIL` in your `.Renviron` file (see
#' `usethis::edit_r_environ()`), which keeps it out of your scripts. No
#' LANDFIRE account is needed.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column,
#'   such as the file from [get_watershed()].
#' @param products LANDFIRE product names, as listed in LANDFIRE's product
#'   table.
#' @param email Your email address, sent with the request as LANDFIRE requires.
#' @param crs EPSG code of the coordinate system LANDFIRE should return.
#' @param buffer_m Meters added around the watershed, so the edge is covered
#'   after resampling.
#' @param out_dir Folder for the downloaded zip.
#' @param meta_dir Folder for the request record.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Request again even if the file exists.
#'
#' @return The path of the saved zip,
#'   `landfire_<products>_huc12_<HUC12>.zip`.
#'
#' @seealso [harmonize_forest()] to put the products on the common grid.
#' @export
#' @examples
#' \dontrun{
#' forest_file <- get_forest(ws_file)
#' }
get_forest <- function(watershed_file, products = c("LF2024_CC", "LF2024_CH"),
                       email = Sys.getenv("LANDFIRE_EMAIL"), crs = 5070, buffer_m = 1000,
                       out_dir = "1_input/forest",
                       meta_dir = "1_input/source_metadata/forest",
                       log_path = "1_input/retrieval_log.csv",
                       refresh = FALSE) {
  ws  <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- ws$huc12[1]
  out_file <- file.path(out_dir, paste0("landfire_", paste(products, collapse = "_"),
                                        "_huc12_", huc, ".zip"))
  if (file.exists(out_file) && !refresh) {
    message("Using existing LANDFIRE download: ", out_file)
    return(out_file)
  }
  email <- check_landfire_email(email)

  aoi  <- rlandfire::getAOI(sf::st_transform(ws, crs), extend = buffer_m)
  path <- landfire_request(products, aoi, email, crs,
                           paste0(paste(products, collapse = ", "), " at ", huc_label(huc), " ", huc))
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  file.copy(path, out_file, overwrite = TRUE)

  # Record of the request (LANDFIRE's own product metadata is online).
  # The email is deliberately left out.
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  writeLines(c(
    paste("Products:", paste(products, collapse = ", ")),
    paste("AOI (lon/lat):", paste(aoi, collapse = ", ")),
    paste("Projection requested: EPSG", crs),
    paste("Requested:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
    paste("Files in zip:", paste(utils::unzip(out_file, list = TRUE)$Name, collapse = ", "))
  ), file.path(meta_dir, paste0("landfire_request_", huc, ".txt")))

  log_retrieval(
    layer   = "forest",
    source  = "LANDFIRE Product Service v2 via rlandfire::landfireAPIv2()",
    url     = "https://lfps.usgs.gov",
    version = paste0(paste(products, collapse = ", "), "; rlandfire ",
                     utils::packageVersion("rlandfire")),
    file    = out_file,
    log_path = log_path
  )
  out_file
}

#' Put LANDFIRE forest structure on the common grid
#'
#' For each kept crosswalk row with layer `forest_cc` or `forest_ch`, finds the
#' matching band in the LANDFIRE zip (the row's `source_attribute`, such as
#' `CC`, matches band `LF2024_CC_CONUS`), applies the row's `multiply_by`
#' (canopy height is stored in decimeters, so 0.1 gives meters), resamples
#' to the common grid (see [make_template()]) with nearest neighbor, and
#' masks to the watershed.
#'
#' Nearest neighbor is used because LANDFIRE stores both products as classes
#' (canopy cover 15, 25, ... 75 percent; height 3, 7, 11, ... m); bilinear
#' resampling would invent values between classes.
#'
#' @param forest_file Path to the zip from [get_forest()].
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param crosswalk_file Crosswalk table; see [crosswalk_path()].
#' @param crs EPSG code of the output coordinate system.
#' @param resolution_m Cell size in meters.
#' @param out_dir Folder for the rasters.
#'
#' @return A named vector of raster paths, `<layer>_<HUC12>_<resolution>m.tif`,
#'   named by layer (`forest_cc`, `forest_ch`).
#'
#' @export
#' @examples
#' \dontrun{
#' forest_rasters <- harmonize_forest(get_forest(ws_file), ws_file)
#' }
harmonize_forest <- function(forest_file, watershed_file, crosswalk_file = crosswalk_path(),
                             crs = 5070, resolution_m = 10, out_dir = "4_product/data") {
  ws       <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), crs)
  huc      <- ws$huc12[1]
  template <- make_template(ws, crs, resolution_m)
  cw       <- utils::read.csv(crosswalk_file, colClasses = "character", na.strings = "")
  rows     <- cw[cw$layer %in% c("forest_cc", "forest_ch") & toupper(cw$keep) == "TRUE", ]
  if (nrow(rows) == 0) stop("No kept forest_cc or forest_ch rows in ", crosswalk_file, call. = FALSE)

  r <- read_landfire_zip(forest_file)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  files <- vapply(seq_len(nrow(rows)), function(i) {
    row  <- rows[i, ]
    band <- grep(paste0("_", row$source_attribute, "_"), names(r), value = TRUE)
    if (length(band) != 1) {
      stop("Expected one LANDFIRE band matching '", row$source_attribute, "', found: ",
           paste(names(r), collapse = ", "), call. = FALSE)
    }
    x <- r[[band]]
    if (!is.na(row$multiply_by)) x <- x * as.numeric(row$multiply_by)
    x <- terra::project(x, template, method = "near")
    x <- terra::mask(x, terra::vect(ws))
    names(x) <- row$layer
    out <- file.path(out_dir, paste0(row$layer, "_", huc, "_", resolution_m, "m.tif"))
    terra::writeRaster(x, out, filetype = "COG", datatype = "FLT4S",
                       NAflag = -9999, overwrite = TRUE)
    out
  }, character(1))
  names(files) <- rows$layer
  files
}
