#' Download MTBS fire perimeters and burn severity for a watershed
#'
#' Downloads Monitoring Trends in Burn Severity (MTBS) burned area
#' boundaries for every fire that touches a watershed, and, for each year
#' with a fire, the MTBS thematic burn severity mosaic for the watershed.
#' MTBS maps large fires (generally 1,000 acres or more in the West, 500 in
#' the East) from 1984 on, about two years behind the present.
#'
#' * Perimeters come from the Forest Service's MTBS map service (all years
#'   in one layer). Whole fires are kept, with MTBS's dNBR thresholds and the
#'   Landsat scenes used.
#' * Severity comes from the Forest Service's MTBS CONUS image service on
#'   GeoPlatform, which holds one 30 m mosaic per year. Each year is
#'   requested by itself, in EPSG:5070 at 30 m with nearest neighbor, so the
#'   class codes are kept. Codes are listed in [mtbs_severity_classes_path()].
#'
#' The services' descriptions are saved as source metadata. A fire whose year
#' the image service does not hold yet gets a message and no severity file.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param start_year,end_year First and last fire year to keep; `NULL` for
#'   no limit.
#' @param severity Also download burn severity.
#' @param buffer_m Meters added around the watershed for the severity
#'   rasters, so their edge is covered after resampling.
#' @param attempts Tries per request before giving up.
#' @param out_dir Folder for the downloads.
#' @param meta_dir Folder for the service descriptions.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the files exist.
#'
#' @return A named vector of paths: `perimeters`
#'   (`mtbs_perimeters_huc12_<HUC12>.gpkg`), and with `severity`, one
#'   `severity_<year>` raster per fire year.
#'
#' @references Eidenshink, J., Schwind, B., Brewer, K., Zhu, Z., Quayle, B.,
#'   and Howard, S. (2007). A project for monitoring trends in burn severity.
#'   Fire Ecology, 3(1), 3-21. doi:10.4996/fireecology.0301003
#'
#' @seealso [harmonize_fires()].
#' @export
#' @examples
#' \dontrun{
#' fire_raw <- get_fires(ws_file, start_year = 2000)
#' }
get_fires <- function(watershed_file, start_year = NULL, end_year = NULL, severity = TRUE,
                      buffer_m = 300, attempts = 3, out_dir = "1_input/fire",
                      meta_dir = "1_input/source_metadata/fire",
                      log_path = "1_input/retrieval_log.csv", refresh = FALSE) {
  ws  <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- ws$huc12[1]
  perim_file <- file.path(out_dir, paste0("mtbs_perimeters_huc12_", huc, ".gpkg"))
  sev_file <- function(y) file.path(out_dir, sprintf("mtbs_severity_%d_huc12_%s.tif", y, huc))

  if (file.exists(perim_file) && !refresh) {
    years <- sort(unique(sf::st_read(perim_file, quiet = TRUE)$year))
    held  <- if (severity) years[file.exists(sev_file(years))] else integer(0)
    if (!severity || length(held) == length(years)) {
      message("Using existing MTBS downloads for ", huc_label(huc), " ", huc)
      return(fire_result(perim_file, held, sev_file))
    }
  }

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  fetch_file(paste0(mtbs_perimeter_url(), "?f=json"),
             file.path(meta_dir, "mtbs_perimeters_layer.json"), attempts,
             what = "the MTBS perimeter layer description")
  fires <- arcgis_features(mtbs_perimeter_url(), ws, mtbs_fields, order_field = "objectid",
                           attempts = attempts, what = "MTBS burned area boundaries")
  if (!is.null(start_year)) fires <- fires[fires$year >= start_year, ]
  if (!is.null(end_year))   fires <- fires[fires$year <= end_year, ]
  sf::st_write(fires, perim_file, delete_dsn = TRUE, quiet = TRUE)
  years <- sort(unique(fires$year))
  message(nrow(fires), " MTBS fire(s) touch ", huc_label(huc), " ", huc,
          if (length(years) > 0) paste0(" (", paste(years, collapse = ", "), ")"))

  held <- integer(0)
  service_years <- NULL
  if (severity && length(years) > 0) {
    info_file <- file.path(meta_dir, "mtbs_severity_service.json")
    fetch_file(paste0(mtbs_severity_url(), "?f=json"), info_file, attempts,
               what = "the MTBS severity service description")
    cat_file <- file.path(meta_dir, "mtbs_severity_mosaics.json")
    fetch_file(paste0(mtbs_severity_url(), "/query?where=1%3D1&outFields=name%2Cyear",
                      "&returnGeometry=false&f=json"), cat_file, attempts,
               what = "the list of MTBS severity mosaics")
    service_years <- json_numbers(paste(readLines(cat_file, warn = FALSE), collapse = ""), "year")
    max_px <- mtbs_max_image_size(paste(readLines(info_file, warn = FALSE), collapse = ""))

    box <- sf::st_bbox(sf::st_buffer(sf::st_transform(ws, 5070), buffer_m))
    box <- c(floor(box[["xmin"]] / 30) * 30, floor(box[["ymin"]] / 30) * 30,
             ceiling(box[["xmax"]] / 30) * 30, ceiling(box[["ymax"]] / 30) * 30)
    size <- c((box[3] - box[1]) / 30, (box[4] - box[2]) / 30)
    if (any(size > max_px)) {
      stop("The watershed needs a ", size[1], " x ", size[2], " cell severity image; the ",
           "service returns at most ", max_px, " cells on a side.", call. = FALSE)
    }
    for (y in years) {
      if (!y %in% service_years) {
        message("The MTBS severity service has no ", y, " mosaic yet; no severity for that year.")
        next
      }
      f <- sev_file(y)
      if (!file.exists(f) || refresh) {
        rule <- sprintf('{"mosaicMethod":"esriMosaicNone","where":"year=%d"}', y)
        url <- paste0(mtbs_severity_url(), "/exportImage?bbox=", paste(box, collapse = ","),
                      "&bboxSR=5070&imageSR=5070&size=", size[1], ",", size[2],
                      "&format=tiff&pixelType=U8&interpolation=RSP_NearestNeighbor",
                      "&mosaicRule=", utils::URLencode(rule, reserved = TRUE), "&f=image")
        fetch_file(url, f, attempts, what = paste("MTBS burn severity", y))
        check_tiff(f, paste("MTBS burn severity", y))
        r <- terra::rast(f)
        if (!isTRUE(all.equal(terra::res(r), c(30, 30)))) {
          unlink(f)
          stop("The MTBS severity image for ", y, " came back at ",
               paste(signif(terra::res(r), 4), collapse = " x "), " m, not 30 m.", call. = FALSE)
        }
      }
      held <- c(held, y)
    }
  }

  out <- fire_result(perim_file, held, sev_file)
  log_retrieval(
    layer   = "fire",
    source  = paste("Monitoring Trends in Burn Severity (MTBS): burned area boundaries from",
                    "the USDA Forest Service EDW_MTBS_01 map service;",
                    "thematic burn severity mosaics from the Forest Service MTBS CONUS image",
                    "service on GeoPlatform"),
    url     = paste(mtbs_perimeter_url(), mtbs_severity_url(), sep = "; "),
    version = paste0(nrow(fires), " fire(s)",
                     if (length(years) > 0) paste0(", years ", paste(years, collapse = ", ")),
                     if (!is.null(service_years)) paste0("; severity mosaics held ",
                                                         min(service_years), "-",
                                                         max(service_years)),
                     if (length(held) > 0) "; severity requested in EPSG:5070 at 30 m, nearest neighbor"),
    file    = paste(out, collapse = "; "),
    log_path = log_path
  )
  out
}

#' Clip fire perimeters, grid burn severity, and tabulate it
#'
#' Clips the perimeters from [get_fires()] to the watershed, adding each
#' fire's area inside the watershed (the whole fire's area is kept too), and
#' renames their attributes with the crosswalk. Each year's severity is put
#' on the common grid (see [make_template()]) by nearest neighbor, masked to
#' the watershed, and labeled with the class names of
#' [mtbs_severity_classes_path()] (in a companion `.tif.aux.xml` file). A
#' table gives each class's area and percent of the watershed by year.
#'
#' @param fire_files Paths from [get_fires()], as returned.
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param crs EPSG code of the output coordinate system.
#' @param resolution_m Cell size in meters.
#' @param clip_dir Folder for the clipped perimeters before renaming.
#' @param out_dir Folder for the final files.
#'
#' @return A named vector of paths: `fires` (`mtbs_perimeters_huc12_<HUC12>.gpkg`),
#'   one `fire_severity_<year>` raster per year, and, if there is any,
#'   `fire_severity_summary` (`fire_severity_summary_<HUC12>.csv`).
#' @export
harmonize_fires <- function(fire_files, watershed_file, crs = 5070, resolution_m = 10,
                            clip_dir = "3_incremental/clipped", out_dir = "4_product/data") {
  if (is.null(names(fire_files)) || !"perimeters" %in% names(fire_files)) {
    stop("Pass the result of get_fires(), as returned.", call. = FALSE)
  }
  ws   <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), crs)
  huc  <- ws$huc12[1]
  ws_g <- sf::st_union(sf::st_make_valid(sf::st_geometry(ws)))

  fires <- sf::st_transform(sf::st_read(fire_files[["perimeters"]], quiet = TRUE), crs)
  if (nrow(fires) > 0) {
    fires <- suppressWarnings(sf::st_intersection(sf::st_make_valid(fires), ws_g))
    fires <- suppressWarnings(sf::st_collection_extract(fires, "POLYGON"))
  }
  fires$area_in_watershed_km2 <- round(as.numeric(sf::st_area(fires)) / 1e6, 4)
  dir.create(clip_dir, recursive = TRUE, showWarnings = FALSE)
  clipped <- file.path(clip_dir, basename(fire_files[["perimeters"]]))
  sf::st_write(fires, clipped, delete_dsn = TRUE, quiet = TRUE)
  out <- c(fires = harmonize_attributes(clipped, "fires", out_dir = out_dir))

  sev <- fire_files[startsWith(names(fire_files), "severity_")]
  if (length(sev) == 0) return(out)
  template <- make_template(ws, crs, resolution_m)
  classes  <- utils::read.csv(mtbs_severity_classes_path())
  maps <- vapply(names(sev), function(nm) {
    year <- sub("severity_", "", nm)
    r <- terra::project(terra::rast(sev[[nm]]), template, method = "near")
    r <- terra::mask(r, terra::vect(ws))
    names(r) <- paste0("fire_severity_", year)
    levels(r) <- data.frame(value = classes$code, severity = classes$class)
    f <- file.path(out_dir, paste0("fire_severity_", year, "_", huc, "_", resolution_m, "m.tif"))
    terra::writeRaster(r, f, filetype = "COG", datatype = "INT2S", NAflag = -9999,
                       overwrite = TRUE)
    f
  }, character(1))
  names(maps) <- paste0("fire_severity_", sub("severity_", "", names(sev)))

  tab <- do.call(rbind, lapply(names(maps), function(nm) {
    x <- terra::rast(maps[[nm]])
    levels(x) <- NULL   # count by code, not by label
    fr <- terra::freq(x)
    data.frame(year = as.integer(sub("fire_severity_", "", nm)),
               class_code = fr$value,
               class_name = classes$class[match(fr$value, classes$code)],
               area_km2 = round(fr$count * resolution_m^2 / 1e6, 4),
               percent_of_watershed = round(100 * fr$count / sum(fr$count), 2))
  }))
  summary_file <- file.path(out_dir, paste0("fire_severity_summary_", huc, ".csv"))
  utils::write.csv(tab, summary_file, row.names = FALSE)
  c(out, maps, fire_severity_summary = summary_file)
}

#' Path to the MTBS burn severity class table
#'
#' The codes of the MTBS thematic burn severity mosaics: 0 outside a mapped
#' fire, 1 unburned to low, 2 low, 3 moderate, 4 high, 5 increased
#' greenness, 6 non-processing area (clouds, shadows, scan-line gaps).
#'
#' @return The path of `mtbs_severity_classes.csv` in the installed package.
#' @export
#' @examples
#' read.csv(mtbs_severity_classes_path())
mtbs_severity_classes_path <- function() {
  system.file("extdata", "mtbs_severity_classes.csv", package = "watershedharmonize",
              mustWork = TRUE)
}

mtbs_perimeter_url <- function() {
  "https://apps.fs.usda.gov/arcx/rest/services/EDW/EDW_MTBS_01/MapServer/63"
}

mtbs_severity_url <- function() {
  "https://imagery.geoplatform.gov/iipp/rest/services/Fire_Aviation/USFS_EDW_MTBS_CONUS/ImageServer"
}

# Fields requested from the perimeter layer. Asking for all fields (*) makes
# the service fail, so they are listed.
mtbs_fields <- list(
  character = c("fire_id", "fire_name", "fire_type", "irwinid", "map_prog", "asmnt_type",
                "pre_id", "post_id", "perim_id", "comments"),
  numeric   = c("year", "startmonth", "startday", "acres", "map_id", "ig_date",
                "dnbr_offst", "dnbr_stddv", "nodata_threshold", "greenness_threshold",
                "low_threshold", "moderate_threshold", "high_threshold")
)

# The largest image the service returns, from its description (4000 if not given).
mtbs_max_image_size <- function(json) {
  w <- json_numbers(json, "maxImageWidth")
  h <- json_numbers(json, "maxImageHeight")
  if (length(w) == 0 || length(h) == 0) return(4000)
  min(w[1], h[1])
}

# Every whole number stored under a key in a JSON text.
json_numbers <- function(json, key) {
  m <- regmatches(json, gregexpr(paste0("\"", key, "\"\\s*:\\s*-?[0-9]+"), json))[[1]]
  as.integer(sub(".*:\\s*", "", m))
}

fire_result <- function(perim_file, years, sev_file) {
  if (length(years) == 0) return(c(perimeters = perim_file))
  c(perimeters = perim_file,
    stats::setNames(vapply(years, sev_file, character(1)), paste0("severity_", years)))
}
