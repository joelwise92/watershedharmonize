#' Download LANDFIRE annual disturbance history for a watershed
#'
#' Gets LANDFIRE Annual Disturbance (final) rasters for a range of years, in
#' two parts:
#'
#' 1. LANDFIRE's attribute tables for every disturbance year, as one zip of
#'    CSV files. Each year's table says what that year's raster codes mean
#'    (type and severity), and the meanings change between years. The zip is
#'    shared by every watershed, so it is downloaded once per `out_dir`.
#' 2. The rasters themselves, requested from the LANDFIRE Product Service
#'    with rlandfire in batches of years, for the watershed plus a buffer, in
#'    the output coordinate system. Each batch's zip is saved unchanged.
#'
#' LANDFIRE product names follow no fixed pattern (2008 is `LF2008_Dist08`
#' but 2009 is `LF2010_Dist09`), so they come from the table at
#' [landfire_dist_products_path()]. When LANDFIRE releases a new year, add a
#' row to a copy of that table and pass it as `products_file`.
#'
#' LANDFIRE asks for an email address with each request; see [get_forest()].
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column,
#'   such as the file from [get_watershed()].
#' @param start_year,end_year First and last disturbance years.
#' @param email Your email address, sent with the request as LANDFIRE requires.
#' @param crs EPSG code of the coordinate system LANDFIRE should return.
#' @param buffer_m Meters added around the watershed.
#' @param batch_size Years per LANDFIRE request.
#' @param tables_url Address of LANDFIRE's zip of attribute tables for all
#'   years. `NULL` (the default) uses
#'   `https://landfire.gov/sites/default/files/CSV/AllYears/DistCSV_AllYears.zip?release=R5`;
#'   pass another address if LANDFIRE moves the file.
#' @param products_file Table of years and LANDFIRE product names.
#' @param out_dir Folder for the downloaded zips.
#' @param meta_dir Folder for the table of products used.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the files exist.
#'
#' @return A vector of zip paths: one per batch of years
#'   (`landfire_dist_<first>_<last>_huc12_<HUC12>.zip`), then the attribute
#'   tables (`landfire_DistCSV_AllYears.zip`) last.
#'
#' @seealso [harmonize_disturbance()] to summarize the history per cell.
#' @export
#' @examples
#' \dontrun{
#' dist_files <- get_disturbance(ws_file)                       # 1999-2025
#' recent     <- get_disturbance(ws_file, start_year = 2015)
#' }
get_disturbance <- function(watershed_file, start_year = 1999, end_year = 2025,
                            email = Sys.getenv("LANDFIRE_EMAIL"), crs = 5070,
                            buffer_m = 1000, batch_size = 10,
                            tables_url = NULL,
                            products_file = landfire_dist_products_path(),
                            out_dir = "1_input/disturbance",
                            meta_dir = "1_input/source_metadata/disturbance",
                            log_path = "1_input/retrieval_log.csv",
                            refresh = FALSE) {
  if (start_year > end_year) stop("`start_year` is after `end_year`.", call. = FALSE)
  if (is.null(tables_url)) {
    tables_url <- paste0("https://landfire.gov/sites/default/files/CSV/AllYears/",
                         "DistCSV_AllYears.zip?release=R5")
  }
  ws    <- sf::st_read(watershed_file, quiet = TRUE)
  huc   <- ws$huc12[1]
  years <- seq(start_year, end_year)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

  # Attribute tables (all years); shared by every watershed
  tables_zip <- file.path(out_dir, "landfire_DistCSV_AllYears.zip")
  tables_new <- FALSE
  if (!file.exists(tables_zip) || refresh) {
    old <- options(timeout = max(600, getOption("timeout")))
    on.exit(options(old), add = TRUE)
    ok <- tryCatch({
      utils::download.file(tables_url, tables_zip, mode = "wb", quiet = TRUE)
      TRUE
    }, error = function(e) FALSE, warning = function(w) FALSE)
    if (!ok) {
      if (file.exists(tables_zip)) unlink(tables_zip)
      stop("Could not download LANDFIRE's disturbance attribute tables from ", tables_url,
           ". The site may be down, or LANDFIRE may have moved the file; check ",
           "landfire.gov and pass the new address as `tables_url`.", call. = FALSE)
    }
    tables_new <- TRUE
  }
  prods <- dist_products(tables_zip, products_file)
  missing <- setdiff(years, prods$year[!is.na(prods$csv) & !is.na(prods$product)])
  if (length(missing) > 0) {
    stop("No LANDFIRE Annual Disturbance product or attribute table for year(s) ",
         paste(missing, collapse = ", "), ". Add the year to a copy of ", products_file,
         " (after checking the product name in LANDFIRE's product table) and pass it as ",
         "`products_file`, or change `start_year` or `end_year`.", call. = FALSE)
  }
  prods <- prods[prods$year %in% years, ]

  # Request in batches; existing batch zips are reused
  batches <- split(prods, ceiling(seq_len(nrow(prods)) / batch_size))
  batch_files <- vapply(batches, function(b) {
    file.path(out_dir, sprintf("landfire_dist_%d_%d_huc12_%s.zip", min(b$year), max(b$year), huc))
  }, character(1))
  todo <- refresh | !file.exists(batch_files)
  if (any(todo)) {
    email <- check_landfire_email(email)
    aoi <- rlandfire::getAOI(sf::st_transform(ws, crs), extend = buffer_m)
    for (i in which(todo)) {
      b <- batches[[i]]
      path <- landfire_request(b$product, aoi, email, crs,
                               paste0("disturbance ", min(b$year), "-", max(b$year),
                                      " at HUC12 ", huc))
      file.copy(path, batch_files[i], overwrite = TRUE)
    }
  }
  batch_files <- unname(batch_files)

  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(prods, file.path(meta_dir, paste0("dist_products_", huc, ".csv")),
                   row.names = FALSE)

  if (any(todo) || tables_new) {
    log_retrieval(
      layer   = "disturbance",
      source  = "LANDFIRE Annual Disturbance (final) via rlandfire::landfireAPIv2(); attribute tables from landfire.gov",
      url     = paste("https://lfps.usgs.gov;", tables_url),
      version = paste0(min(years), "-", max(years), "; products ",
                       paste(prods$product, collapse = ", "), "; attribute tables dated ",
                       paste(unique(prods$table_date), collapse = ", "),
                       "; rlandfire ", utils::packageVersion("rlandfire")),
      file    = paste(c(batch_files, tables_zip), collapse = "; "),
      log_path = log_path
    )
  } else {
    message("Using existing LANDFIRE disturbance downloads for HUC12 ", huc)
  }
  # Disturbance zips first, attribute tables last
  c(batch_files, tables_zip)
}

#' Paths to the disturbance lookup tables
#'
#' `landfire_dist_products_path()` lists each disturbance year and its
#' LANDFIRE product name, checked against LANDFIRE's product table.
#' `dist_type_groups_path()` assigns each LANDFIRE disturbance type
#' (`DIST_TYPE`) to a group: harvest, fire, insect, or other. Prescribed fire
#' is grouped with fire, and "Unknown/Possibly Fire" with other, so the fire
#' group counts only attributed fire. To change either, copy the file, edit
#' it, and pass your copy to [get_disturbance()] or [harmonize_disturbance()].
#'
#' @return The path of the table in the installed package.
#' @export
#' @examples
#' tail(read.csv(landfire_dist_products_path()))
#' read.csv(dist_type_groups_path())[, 1:2]
landfire_dist_products_path <- function() {
  system.file("extdata", "landfire_dist_products.csv", package = "watershedharmonize",
              mustWork = TRUE)
}

#' @rdname landfire_dist_products_path
#' @export
dist_type_groups_path <- function() {
  system.file("extdata", "dist_type_groups.csv", package = "watershedharmonize",
              mustWork = TRUE)
}

# Year-to-product table: product names come from the products file, and each
# year's attribute table is matched by year from the attribute-table zip. The
# attribute file names do not always match the product names (2008 is
# LF2010_Dist08 in the tables but LF2008_Dist08 in the product service), so
# they are not used for product names. If a year has more than one table
# version, the newest is kept.
dist_products <- function(tables_zip, products_file) {
  prods <- utils::read.csv(products_file, stringsAsFactors = FALSE)
  names <- basename(utils::unzip(tables_zip, list = TRUE)$Name)
  m <- regmatches(names, regexec("^LF[0-9]{4}_Dist([0-9]{2})_([0-9]{8})\\.csv$", names))
  m <- m[lengths(m) == 3]
  tabs <- data.frame(
    csv        = vapply(m, `[`, "", 1),
    yy         = as.integer(vapply(m, `[`, "", 2)),
    table_date = vapply(m, `[`, "", 3),
    stringsAsFactors = FALSE
  )
  tabs$year <- ifelse(tabs$yy >= 90, 1900 + tabs$yy, 2000 + tabs$yy)
  tabs <- tabs[order(tabs$year, tabs$table_date), ]
  tabs <- tabs[!duplicated(tabs$year, fromLast = TRUE), c("year", "table_date", "csv")]
  merge(prods[, c("year", "product")], tabs, by = "year", all.x = TRUE)
}
