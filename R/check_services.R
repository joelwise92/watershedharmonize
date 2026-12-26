#' Check that the data services are up
#'
#' Sends one small request to each service the package downloads from and
#' reports which answer, how fast, and what went wrong for those that do not.
#' Run it before a long build: a service that is down will fail its layer, and
#' [build_watershed()] will carry on without it, so knowing beforehand saves a
#' rerun. Nothing large is downloaded: map services are asked for their
#' description, cloud-optimized GeoTIFFs are opened for their header only, and
#' other services get a request for a short page.
#'
#' A service that answers here can still fail for a particular request (a
#' large area, a busy moment), and some fall back to a second source when the
#' first fails (land cover, geology), so one being down does not always mean
#' its layer will fail.
#'
#' @param layers Optional layer names, as in [build_watershed()]'s `layers`,
#'   to check only the services those need (plus the watershed boundary
#'   service, which every build uses). By default every service is checked.
#' @param timeout_s Seconds to wait for each service.
#' @param quiet If `FALSE`, print one line per service as it is checked.
#'
#' @return A data frame, one row per service: `layer`, `service`, `status`
#'   (`"up"` or `"down"`), `seconds`, `detail` (the error for a service that is
#'   down), and `url` (what was checked).
#' @export
#' @examples
#' \dontrun{
#' check_services()
#' s <- check_services(c("dem", "soils", "fire"))
#' s[s$status == "down", ]
#' }
check_services <- function(layers = NULL, timeout_s = 30, quiet = FALSE) {
  sv <- service_list()
  if (!is.null(layers)) {
    unknown <- setdiff(layers, sv$layer)
    if (length(unknown) > 0) {
      stop("No service is listed for layer(s): ", paste(unknown, collapse = ", "),
           ". Layers: ", paste(unique(sv$layer), collapse = ", "), call. = FALSE)
    }
    # The boundary is always downloaded, so its service is always checked
    sv <- sv[sv$layer %in% c("watershed", layers), , drop = FALSE]
  }
  res <- lapply(seq_len(nrow(sv)), function(i) {
    t0 <- Sys.time()
    detail <- tryCatch(probe_service(sv$kind[i], sv$url[i], timeout_s),
                       error = function(e) conditionMessage(e))
    secs <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
    up <- is.null(detail)
    if (!quiet) {
      message(sprintf("%-5s %-21s %-44s %5.1f s%s", if (up) "up" else "DOWN", sv$layer[i],
                      sv$service[i], secs, if (up) "" else paste0("  ", detail)))
    }
    data.frame(layer = sv$layer[i], service = sv$service[i],
               status = if (up) "up" else "down", seconds = secs,
               detail = if (up) NA_character_ else detail, url = sv$url[i],
               stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, res)
  if (!quiet) {
    down <- sum(out$status == "down")
    message(nrow(out) - down, " of ", nrow(out), " service(s) up",
            if (down > 0) paste0("; down: ", paste(unique(out$layer[out$status == "down"]),
                                                   collapse = ", ")))
  }
  invisible(out)
}

# Every service, with a light request that shows whether it is answering.
# kind: "json" (expects JSON without an "error" member, as ArcGIS services
# give when something is wrong), "page" (any reply), "cog" (a GeoTIFF header).
service_list <- function() {
  arc <- function(u) paste0(u, "?f=json")
  rows <- list(
    c("watershed", "USGS Watershed Boundary Dataset", "json",
      arc("https://hydro.nationalmap.gov/arcgis/rest/services/wbd/MapServer")),
    c("dem", "USGS 3DEP 1/3 arc-second tiles", "cog",
      "https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/13/TIFF/current/n47w112/USGS_13_n47w112.tif"),
    c("streams", "USGS NHDPlus HR", "json",
      arc("https://hydro.nationalmap.gov/arcgis/rest/services/NHDPlus_HR/MapServer")),
    c("waterbodies", "USGS NHDPlus HR waterbodies", "json",
      arc("https://hydro.nationalmap.gov/arcgis/rest/services/NHDPlus_HR/MapServer/9")),
    c("roads", "USFS National Forest System roads", "json",
      arc("https://apps.fs.usda.gov/arcx/rest/services/EDW/EDW_RoadBasic_01/MapServer/0")),
    c("roads_tiger", "Census TIGER/Line", "page", "https://www2.census.gov/geo/tiger/"),
    c("roads_blm", "BLM Ground Transportation (GTLF)", "json",
      arc("https://gis.blm.gov/arcgis/rest/services/transportation/BLM_Natl_GTLF_Public_Display/MapServer")),
    c("ownership", "USGS PAD-US fee managers", "json",
      arc("https://services.arcgis.com/v01gqwM5QqNysAAi/ArcGIS/rest/services/Fee_Managers_PADUS/FeatureServer/0")),
    c("landcover", "MRLC Annual NLCD (WCS)", "page", "https://www.mrlc.gov/geoserver/web/"),
    c("landcover", "Annual NLCD mirror (Source Cooperative)", "cog",
      paste0("https://data.source.coop/kylebarron/usgs-landcover/annual-nlcd/c1/v1/cu/mosaic/",
             "Annual_NLCD_LndCov_2024_CU_C1V1.tif")),
    c("soils", "NRCS Soil Data Access (SSURGO)", "page", "https://sdmdataaccess.nrcs.usda.gov/"),
    c("precip", "NOAA Atlas 14 grids", "page", "https://hdsc.nws.noaa.gov/pub/hdsc/data/"),
    c("forest", "LANDFIRE Product Service", "page", "https://lfps.usgs.gov/"),
    c("disturbance", "LANDFIRE Product Service", "page", "https://lfps.usgs.gov/"),
    c("gauges", "USGS Water Data API", "json",
      "https://api.waterdata.usgs.gov/ogcapi/v1/collections?f=json"),
    c("climate_gridmet", "gridMET (THREDDS, Northwest Knowledge)", "page",
      paste0(climate_server(), "catalog.xml")),
    c("climate_terraclimate", "TerraClimate (THREDDS, Northwest Knowledge)", "page",
      paste0(climate_server(), "catalog.xml")),
    c("fire", "MTBS fire perimeters (USFS)", "json",
      arc("https://apps.fs.usda.gov/arcx/rest/services/EDW/EDW_MTBS_01/MapServer/63")),
    c("fire", "MTBS burn severity (GeoPlatform)", "json",
      arc("https://imagery.geoplatform.gov/iipp/rest/services/Fire_Aviation/USFS_EDW_MTBS_CONUS/ImageServer")),
    c("snotel", "NRCS AWDB (SNOTEL)", "json",
      paste0(awdb_api(), "stations?stationTriplets=1009:MT:SNTL&returnStationElements=false")),
    c("wetlands", "USFWS National Wetlands Inventory", "json",
      arc("https://fwspublicservices.wim.usgs.gov/wetlandsmapservice/rest/services/Wetlands/MapServer/0")),
    c("dams", "USACE National Inventory of Dams", "json",
      arc("https://geospatial.sec.usace.army.mil/dls/rest/services/NID/National_Inventory_of_Dams_Public_Service/MapServer/0")),
    c("geology", "USGS SGMC (ScienceBase copy)", "json", arc(sgmc_sources()$ScienceBase$url)),
    c("geology", "USGS SGMC (energy program)", "json",
      arc(sgmc_sources()$`USGS energy program`$url)),
    c("water_quality", "Water Quality Portal", "page", "https://www.waterqualitydata.us/")
  )
  d <- as.data.frame(do.call(rbind, rows), stringsAsFactors = FALSE)
  names(d) <- c("layer", "service", "kind", "url")
  d
}

# NULL if the service answered as expected, otherwise a short reason.
probe_service <- function(kind, url, timeout_s) {
  if (kind == "cog") {
    old <- Sys.getenv(c("GDAL_HTTP_TIMEOUT", "GDAL_HTTP_CONNECTTIMEOUT"), unset = NA)
    Sys.setenv(GDAL_HTTP_TIMEOUT = timeout_s, GDAL_HTTP_CONNECTTIMEOUT = timeout_s)
    on.exit(for (n in names(old)) {
      if (is.na(old[[n]])) Sys.unsetenv(n) else do.call(Sys.setenv, stats::setNames(list(old[[n]]), n))
    }, add = TRUE)
    src <- if (grepl("^https?://", url)) paste0("/vsicurl/", url) else url
    r <- tryCatch(suppressWarnings(terra::rast(src)), error = function(e) NULL)
    return(if (is.null(r)) "could not open the GeoTIFF" else NULL)
  }
  tmp <- tempfile()
  on.exit(unlink(tmp), add = TRUE)
  old <- options(timeout = timeout_s)
  on.exit(options(old), add = TRUE)
  ok <- tryCatch({
    utils::download.file(url, tmp, mode = "wb", quiet = TRUE)
    TRUE
  }, error = function(e) conditionMessage(e), warning = function(w) conditionMessage(w))
  if (!isTRUE(ok)) return(short_reason(ok))
  if (!file.exists(tmp) || file.size(tmp) == 0) return("empty reply")
  if (kind == "json") {
    txt <- readChar(tmp, min(file.size(tmp), 1e6), useBytes = TRUE)
    js <- tryCatch(jsonlite::fromJSON(txt, simplifyVector = FALSE), error = function(e) NULL)
    if (is.null(js)) return("reply was not JSON (the service may be showing an error page)")
    if (is.list(js) && !is.null(js$error)) {
      msg <- js$error$message
      return(paste("service error:", if (is.null(msg)) "unspecified" else msg))
    }
  }
  NULL
}

short_reason <- function(msg) {
  msg <- gsub("\\s+", " ", msg)
  if (grepl("timed? ?out|Timeout", msg, ignore.case = TRUE)) return("timed out")
  code <- regmatches(msg, regexpr("HTTP status was '[^']+'|[45][0-9][0-9]", msg))
  if (length(code)) return(code)
  substr(msg, 1, 120)
}
