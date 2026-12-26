#' Download Annual NLCD land cover for a watershed
#'
#' Downloads Annual National Land Cover Database (NLCD) rasters for a
#' watershed, one GeoTIFF per year, and saves them unchanged (30 m, in the
#' source's own coordinate system). Annual NLCD covers the conterminous United
#' States for every year from 1985 on.
#'
#' There are two sources:
#'
#' * `"mrlc"`: the USGS/MRLC Web Coverage Service. It holds the newest
#'   release (Collection 1.2, 1985-2025). The service is asked to describe
#'   itself first; its coverage name, coordinate system, and years are read
#'   from that description, which is saved as source metadata. In December
#'   2026 the service rejected every request for a single year (a server
#'   error about a missing start time).
#' * `"mirror"`: a window read directly from the Cloud-Optimized GeoTIFF
#'   mosaics in the Source Cooperative public copy of USGS's Annual NLCD
#'   bucket (USGS's own bucket, `s3://usgs-landcover`, charges the person
#'   downloading). The copy is of Collection 1.1 (1985-2024) and is kept by an
#'   individual (Kyle Barron), not USGS; the files are USGS's, unchanged. Only
#'   the watershed's window is transferred, not the national file.
#'
#' `"auto"` (the default) tries MRLC for the first year and, if that fails,
#' uses the mirror for every year, so all years come from the same release.
#' The retrieval log records the source and collection used.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param years Years to download. `NULL` (the default) means the latest year
#'   the source used holds.
#' @param product `"land_cover"` (16 classes; see [nlcd_classes_path()]) or
#'   `"impervious"` (fractional impervious surface, percent).
#' @param source `"auto"`, `"mrlc"`, or `"mirror"`; see Details.
#' @param buffer_m Meters added around the watershed so its edge is covered
#'   after resampling.
#' @param attempts Tries per request before giving up.
#' @param out_dir Folder for the rasters.
#' @param meta_dir Folder for the source description.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the files exist.
#'
#' @return A named vector of paths, one per year, named like
#'   `land_cover_2024`, with the source used as attribute `"source"`.
#'
#' @seealso [harmonize_landcover()].
#' @export
#' @examples
#' \dontrun{
#' lc <- get_landcover(ws_file, years = c(1985, 2005, 2024))
#' }
get_landcover <- function(watershed_file, years = NULL, product = c("land_cover", "impervious"),
                          source = c("auto", "mrlc", "mirror"),
                          buffer_m = 300, attempts = 3,
                          out_dir = "1_input/landcover",
                          meta_dir = "1_input/source_metadata/landcover",
                          log_path = "1_input/retrieval_log.csv",
                          refresh = FALSE) {
  product <- match.arg(product)
  source  <- match.arg(source)
  ws  <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- ws$huc12[1]
  if (!is.null(years)) {
    years <- as.integer(years)
    files <- nlcd_files(out_dir, product, years, huc)
    if (all(file.exists(files)) && !refresh) {
      message("Using existing Annual NLCD downloads for ", huc_label(huc), " ", huc)
      return(files)
    }
  }
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

  if (source != "mirror") {
    got <- tryCatch(
      nlcd_from_mrlc(ws, years, product, buffer_m,
                     if (source == "auto") 1 else attempts, out_dir, meta_dir, refresh),
      error = function(e) e)
    if (!inherits(got, "error")) {
      log_nlcd(got, product, log_path)
      return(got)
    }
    # A year the service doesn't hold is a request problem, not a service failure
    if (source == "mrlc" || inherits(got, "nlcd_year_error")) stop(got)
    message("The MRLC land cover service failed (", conditionMessage(got),
            "). Using the Source Cooperative copy of Annual NLCD Collection 1.1 instead.")
  }
  got <- nlcd_from_mirror(ws, years, product, buffer_m, attempts, out_dir, meta_dir, refresh)
  log_nlcd(got, product, log_path)
  got
}

# Output paths for each year, named like land_cover_2024.
nlcd_files <- function(out_dir, product, years, huc) {
  stats::setNames(
    file.path(out_dir, sprintf("annual_nlcd_%s_%d_huc12_%s.tif", product, years, huc)),
    paste0(product, "_", years))
}

# Download from the MRLC Web Coverage Service.
nlcd_from_mrlc <- function(ws, years, product, buffer_m, attempts, out_dir, meta_dir, refresh) {
  service <- nlcd_service(product)
  desc_file <- file.path(meta_dir, paste0("annual_nlcd_", product, "_describe_coverage.xml"))
  info <- wcs_describe(service, desc_file, attempts)
  if (is.null(years)) {
    years <- max(info$years)
    message("Using the latest Annual NLCD year: ", years)
  }
  check_nlcd_years(years, info$years, product, "the MRLC service")
  files <- nlcd_files(out_dir, product, years, ws$huc12[1])
  bb <- sf::st_bbox(sf::st_buffer(sf::st_transform(ws, info$epsg), buffer_m))
  for (i in seq_along(years)) {
    if (file.exists(files[i]) && !refresh) next
    url <- wcs_getcoverage_url(service, info$id, bb, info$time_values[match(years[i], info$years)])
    fetch_file(url, files[i], attempts, what = paste("Annual NLCD", product, years[i]))
    check_tiff(files[i], paste("Annual NLCD", product, years[i]))
  }
  structure(files, source = "mrlc", url = service,
            version = paste0("Annual NLCD Collection 1 (service holds ", min(info$years), "-",
                             max(info$years), ")"))
}

# Read the watershed's window from the public copy of the USGS mosaics.
nlcd_from_mirror <- function(ws, years, product, buffer_m, attempts, out_dir, meta_dir, refresh) {
  held <- nlcd_mirror_years()
  if (is.null(years)) {
    years <- max(held)
    message("Using the latest Annual NLCD year: ", years)
  }
  check_nlcd_years(years, held, product, "the Source Cooperative copy (Collection 1.1)")
  files <- nlcd_files(out_dir, product, years, ws$huc12[1])
  for (i in seq_along(years)) {
    if (file.exists(files[i]) && !refresh) next
    url <- nlcd_mirror_url(product, years[i])
    read_cog_window(url, ws, buffer_m, files[i], attempts,
                    what = paste("Annual NLCD", product, years[i]),
                    info_file = file.path(meta_dir, sub("\\.tif$", "_source_info.txt", basename(url))))
  }
  structure(files, source = "mirror", url = dirname(nlcd_mirror_url(product, years[1])),
            version = paste0("Annual NLCD Collection 1.1 (C1V1), unchanged copy of ",
                             "s3://usgs-landcover/annual-nlcd/c1/v1/cu/mosaic/ kept at ",
                             "Source Cooperative (source.coop/kylebarron/usgs-landcover)"))
}

check_nlcd_years <- function(years, held, product, where) {
  missing <- setdiff(years, held)
  if (length(missing) > 0) {
    stop(structure(class = c("nlcd_year_error", "error", "condition"), list(
      message = paste0("Annual NLCD ", product, " has no year ", paste(missing, collapse = ", "),
                       " in ", where, ". Available: ", min(held), "-", max(held), "."),
      call = NULL)))
  }
}

log_nlcd <- function(files, product, log_path) {
  years <- sub(".*_", "", names(files))
  log_retrieval(
    layer   = if (product == "land_cover") "landcover" else "impervious",
    source  = paste("USGS Annual National Land Cover Database (Annual NLCD),",
                    if (attr(files, "source") == "mrlc") "MRLC Web Coverage Service"
                    else "Source Cooperative public copy of the USGS Cloud-Optimized GeoTIFF mosaics"),
    url     = attr(files, "url"),
    version = paste0(attr(files, "version"), "; years ", paste(years, collapse = ", "),
                     "; data release doi:10.5066/P94UXNTS"),
    file    = paste(files, collapse = "; "),
    log_path = log_path
  )
}

# Years in the Source Cooperative copy (Collection 1.1).
nlcd_mirror_years <- function() 1985:2024

# Address of one year's national mosaic in the Source Cooperative copy.
nlcd_mirror_url <- function(product, year) {
  code <- switch(product, land_cover = "LndCov", impervious = "FctImp")
  sprintf(paste0("https://data.source.coop/kylebarron/usgs-landcover/annual-nlcd/c1/v1/cu/mosaic/",
                 "Annual_NLCD_%s_%d_CU_C1V1.tif"), code, year)
}

# Crop a (remote) GeoTIFF to the watershed plus a buffer and save it with the
# source's cell values, coordinate system, and data type. Web addresses are
# read through GDAL's /vsicurl/, which transfers only the needed blocks.
read_cog_window <- function(url, ws, buffer_m, dest, attempts, what, info_file = NULL) {
  src <- if (grepl("^https?://", url)) paste0("/vsicurl/", url) else url
  old <- terra::getGDALconfig(c("GDAL_HTTP_TIMEOUT", "GDAL_DISABLE_READDIR_ON_OPEN"))
  terra::setGDALconfig("GDAL_HTTP_TIMEOUT", "60")
  terra::setGDALconfig("GDAL_DISABLE_READDIR_ON_OPEN", "EMPTY_DIR")
  on.exit({
    terra::setGDALconfig("GDAL_HTTP_TIMEOUT", old[[1]])
    terra::setGDALconfig("GDAL_DISABLE_READDIR_ON_OPEN", old[[2]])
  }, add = TRUE)
  for (i in seq_len(attempts)) {
    res <- tryCatch({
      r <- terra::rast(src)
      area <- sf::st_buffer(sf::st_transform(ws, sf::st_crs(terra::crs(r))), buffer_m)
      w <- terra::crop(r, terra::ext(as.numeric(sf::st_bbox(area))[c(1, 3, 2, 4)]), snap = "out")
      dtype <- terra::datatype(r)[1]
      levels(w) <- NULL          # the national table's pixel counts don't apply to a window
      terra::coltab(w) <- NULL
      terra::writeRaster(w, dest, datatype = dtype, overwrite = TRUE)
      if (!is.null(info_file)) writeLines(terra::describe(src), info_file)
      TRUE
    }, error = function(e) e)
    if (isTRUE(res)) return(invisible(dest))
    if (i < attempts) Sys.sleep(2 * i)
  }
  stop("Could not read ", what, " from ", url, " after ", attempts, " tries: ",
       conditionMessage(res), call. = FALSE)
}

#' Put Annual NLCD on the common grid and tabulate land cover
#'
#' Resamples each year from [get_landcover()] onto the common grid (see
#' [make_template()]) and masks it to the watershed: nearest neighbor for land
#' cover classes, bilinear for impervious percent. For land cover, it also
#' writes a table of each class's area and percent of the watershed for every
#' year, with class names from [nlcd_classes_path()].
#'
#' The 30 m source is resampled to the grid's cell size; at 10 m each source
#' cell becomes nine cells with the same class, so no detail is added. Land
#' cover rasters carry the class names (in a companion `.tif.aux.xml` file),
#' so maps label classes by name; keep that file with the GeoTIFF.
#'
#' @param landcover_files Paths from [get_landcover()], named by product and
#'   year (as returned).
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param crs EPSG code of the output coordinate system.
#' @param resolution_m Cell size in meters.
#' @param out_dir Folder for the rasters and table.
#'
#' @return A named vector of raster paths (`<product>_<year>_<HUC12>_<resolution>m.tif`),
#'   plus, for land cover, `land_cover_summary` (`land_cover_summary_<HUC12>.csv`).
#' @export
harmonize_landcover <- function(landcover_files, watershed_file, crs = 5070, resolution_m = 10,
                                out_dir = "4_product/data") {
  ws       <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), crs)
  huc      <- ws$huc12[1]
  template <- make_template(ws, crs, resolution_m)
  layers   <- names(landcover_files)
  if (is.null(layers) || any(!grepl("^(land_cover|impervious)_[0-9]{4}$", layers))) {
    stop("Pass the named result of get_landcover().", call. = FALSE)
  }
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out <- vapply(layers, function(nm) {
    r <- terra::rast(landcover_files[[nm]])
    method <- if (startsWith(nm, "impervious")) "bilinear" else "near"
    r <- terra::project(r, template, method = method)
    r <- terra::mask(r, terra::vect(ws))
    names(r) <- nm
    if (method == "near") {
      # Class names travel with the codes (in a .tif.aux.xml companion file),
      # so maps and GIS programs show names
      cl <- utils::read.csv(nlcd_classes_path())
      levels(r) <- data.frame(value = cl$code, land_cover = cl$class)
    }
    f <- file.path(out_dir, paste0(nm, "_", huc, "_", resolution_m, "m.tif"))
    terra::writeRaster(r, f, filetype = "COG",
                       datatype = if (method == "near") "INT2S" else "FLT4S",
                       NAflag = -9999, overwrite = TRUE)
    f
  }, character(1))

  lc <- out[startsWith(names(out), "land_cover")]
  if (length(lc) > 0) {
    classes <- utils::read.csv(nlcd_classes_path())
    tab <- do.call(rbind, lapply(names(lc), function(nm) {
      x <- terra::rast(lc[[nm]])
      levels(x) <- NULL   # count by code, not by label
      fr <- terra::freq(x)
      fr <- fr[fr$value %in% classes$code, ]
      data.frame(year = as.integer(sub("^land_cover_", "", nm)),
                 class_code = fr$value,
                 class_name = classes$class[match(fr$value, classes$code)],
                 class_group = classes$group[match(fr$value, classes$code)],
                 area_km2 = round(fr$count * resolution_m^2 / 1e6, 4),
                 percent_of_watershed = round(100 * fr$count / sum(fr$count), 2))
    }))
    sf_out <- file.path(out_dir, paste0("land_cover_summary_", huc, ".csv"))
    utils::write.csv(tab, sf_out, row.names = FALSE)
    out <- c(out, land_cover_summary = sf_out)
  }
  out
}

#' Path to the NLCD land cover class table
#'
#' The 16 Annual NLCD land cover classes (modified Anderson Level II) for the
#' conterminous United States, with their codes and a broader group.
#'
#' @return The path of `nlcd_classes.csv` in the installed package.
#' @export
#' @examples
#' read.csv(nlcd_classes_path())
nlcd_classes_path <- function() {
  system.file("extdata", "nlcd_classes.csv", package = "watershedharmonize", mustWork = TRUE)
}

# WCS address for each Annual NLCD product.
nlcd_service <- function(product) {
  name <- switch(product,
                 land_cover = "Land-Cover",
                 impervious = "Fractional-Impervious-Surface")
  sprintf("https://www.mrlc.gov/geoserver/mrlc_%s-Native_conus_year_data/wcs", name)
}

# Read a WCS 2.0.1 service's coverage name, coordinate system, and years.
wcs_describe <- function(service, desc_file, attempts = 3) {
  cap_file <- tempfile(fileext = ".xml")
  fetch_file(paste0(service, "?service=WCS&version=2.0.1&request=GetCapabilities"), cap_file,
             attempts, what = "the land cover service's capabilities")
  cap <- paste(readLines(cap_file, warn = FALSE), collapse = "")
  id <- regmatches(cap, regexpr("(?<=<wcs:CoverageId>)[^<]+", cap, perl = TRUE))
  if (length(id) == 0) stop("The service at ", service, " lists no coverage.", call. = FALSE)
  fetch_file(paste0(service, "?service=WCS&version=2.0.1&request=DescribeCoverage&CoverageId=", id),
             desc_file, attempts, what = "the land cover description")
  parse_wcs_description(paste(readLines(desc_file, warn = FALSE), collapse = ""), id)
}

# Coverage name, EPSG code, and available times from a DescribeCoverage reply.
parse_wcs_description <- function(dsc, id) {
  srs <- regmatches(dsc, regexpr("srsName=\"[^\"]*EPSG[^\"]*\"", dsc))
  epsg <- as.integer(sub(".*EPSG/0/([0-9]+).*", "\\1", srs))
  if (length(epsg) == 0 || is.na(epsg)) {
    stop("Could not read the coordinate system from the coverage description.", call. = FALSE)
  }
  times <- regmatches(dsc, gregexpr("(?<=<gml:timePosition>)[^<]+", dsc, perl = TRUE))[[1]]
  if (length(times) == 0) stop("The coverage description lists no years.", call. = FALSE)
  list(id = id, epsg = epsg, time_values = times,
       years = as.integer(substr(times, 1, 4)))
}

# GetCoverage request for a bounding box (in the coverage's own coordinate
# system) and one time.
wcs_getcoverage_url <- function(service, id, bb, time_value) {
  paste0(service, "?service=WCS&version=2.0.1&request=GetCoverage",
         "&CoverageId=", utils::URLencode(id, reserved = TRUE),
         "&subset=", utils::URLencode(sprintf("X(%.3f,%.3f)", bb[["xmin"]], bb[["xmax"]]), reserved = TRUE),
         "&subset=", utils::URLencode(sprintf("Y(%.3f,%.3f)", bb[["ymin"]], bb[["ymax"]]), reserved = TRUE),
         "&subset=", utils::URLencode(sprintf('time("%s")', time_value), reserved = TRUE),
         "&format=", utils::URLencode("image/tiff", reserved = TRUE))
}

# Stop with the server's own message if a "GeoTIFF" is really an error page.
check_tiff <- function(file, what) {
  head <- readBin(file, "raw", 4)
  if (!(identical(head, as.raw(c(0x49, 0x49, 0x2a, 0x00))) ||
        identical(head, as.raw(c(0x4d, 0x4d, 0x00, 0x2a))) ||
        identical(head, as.raw(c(0x49, 0x49, 0x2b, 0x00))))) {
    txt <- paste(readLines(file, warn = FALSE, n = 20), collapse = " ")
    unlink(file)
    txt <- gsub("<[^>]+>", " ", txt)
    for (k in 1:2) {   # entities can be escaped twice (&amp;quot;)
      txt <- gsub("&amp;", "&", txt, fixed = TRUE)
      txt <- gsub("&quot;", "\"", txt, fixed = TRUE)
      txt <- gsub("&lt;", "<", txt, fixed = TRUE)
      txt <- gsub("&gt;", ">", txt, fixed = TRUE)
    }
    txt <- trimws(gsub("\\s+", " ", txt))
    stop("The service did not return a GeoTIFF for ", what, ". It said: ",
         substr(txt, 1, 300), call. = FALSE)
  }
  invisible(file)
}
