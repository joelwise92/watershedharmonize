#' The HUC12 watersheds inside a larger hydrologic unit
#'
#' Lists every HUC12 inside a HUC8 (subbasin) or HUC10 (watershed), from the
#' USGS Watershed Boundary Dataset, for use with [build_watersheds()].
#'
#' @param huc An 8- or 10-digit hydrologic unit code, as text.
#'
#' @return A data frame with one row per HUC12: `huc12`, `name`, `states`,
#'   and `areasqkm`, sorted by code.
#'
#' @export
#' @examples
#' \dontrun{
#' huc12s_in("10030103")          # every HUC12 in the Smith River subbasin
#' huc12s_in("1003010308")
#' }
huc12s_in <- function(huc) {
  huc <- as.character(huc)
  if (length(huc) != 1 || !grepl("^([0-9]{8}|[0-9]{10})$", huc)) {
    stop("Give one 8-digit (HUC8) or 10-digit (HUC10) code as text, such as \"10030103\". ",
         "Codes can start with 0, so quote them.", call. = FALSE)
  }
  type <- if (nchar(huc) == 8) "huc08" else "huc10"
  outer <- tryCatch(suppressWarnings(nhdplusTools::get_huc(id = huc, type = type)),
                    error = function(e) e)
  if (inherits(outer, "error") || is.null(outer) || nrow(outer) == 0) {
    stop("Could not get ", toupper(sub("huc0", "huc", type)), " ", huc,
         " from the USGS Watershed Boundary Dataset. Check the code; if it is right, ",
         "the service may be down, so wait and try again.", call. = FALSE)
  }
  inner <- tryCatch(suppressWarnings(nhdplusTools::get_huc(AOI = sf::st_geometry(outer),
                                                           type = "huc12")),
                    error = function(e) e)
  if (inherits(inner, "error") || is.null(inner) || nrow(inner) == 0) {
    stop("Could not list the HUC12s in ", huc, "; the USGS service may be down. ",
         "Wait and try again.", call. = FALSE)
  }
  # The area query also returns neighbors that touch the edge; keep only
  # HUC12s whose code starts with the larger unit's code
  hu <- sf::st_drop_geometry(inner)
  hu <- hu[startsWith(as.character(hu$huc12), huc), c("huc12", "name", "states", "areasqkm")]
  hu <- hu[!duplicated(hu$huc12), ]
  hu <- hu[order(hu$huc12), ]
  rownames(hu) <- NULL
  as.data.frame(hu)
}

#' Build the full dataset for one watershed
#'
#' Runs every step for one HUC12: downloads each layer, harmonizes it,
#' builds the layer catalog and data dictionary, writes each layer's
#' description and source into its GeoTIFF or GeoPackage (see
#' [embed_metadata()]), and optionally builds EML metadata and a map. All files go under `project_dir` in the usual folders
#' (`1_input/`, `3_incremental/`, `4_product/`), with the HUC12 in every
#' file name, so many watersheds can share one project.
#'
#' If a layer fails (a service is down, or the watershed is outside a
#' source's coverage, such as NOAA Atlas 14 in Oregon), the error is recorded
#' and the other layers continue; the metadata then describes the layers
#' that worked. Downloads already on disk are reused, so running again after
#' a failure only repeats what is missing.
#'
#' @param huc12 A 12-digit HUC12 code, as text, or a 10- or 8-digit code to
#'   build a whole HUC10 or HUC8 as one watershed (flow routing and
#'   connectivity then run through the whole unit). A HUC10 at 10 m is a few
#'   million cells and needs a few GB of memory; a HUC8 is about ten times
#'   that, so consider `resolution_m = 30` for one.
#' @param project_dir Folder holding `1_input/`, `3_incremental/`, and
#'   `4_product/`.
#' @param layers Layers to build, from `"dem"`, `"streams"`, `"roads"` (Forest
#'   Service), `"roads_tiger"` (Census), `"roads_blm"` (BLM), `"ownership"`
#'   (PAD-US), `"landcover"` (Annual NLCD), `"soils"`, `"precip"`, `"forest"`,
#'   `"disturbance"`, and, if
#'   asked for, `"gauges"` (USGS gauges and their daily discharge; needs the
#'   dataRetrieval package), `"fire"` (MTBS perimeters and burn severity),
#'   `"snotel"` (NRCS SNOTEL stations within 30 km and their daily records),
#'   `"waterbodies"` (NHDPlus HR lakes, ponds, reservoirs, and wetlands),
#'   `"wetlands"` (National Wetlands Inventory), `"dams"` (National Inventory
#'   of Dams, inside the watershed), `"geology"` (USGS State Geologic Map
#'   Compilation), `"water_quality"` (Water Quality Portal sites and results
#'   inside the watershed; needs dataRetrieval),
#'   `"climate_gridmet"` (daily gridMET), and
#'   `"climate_terraclimate"` (monthly TerraClimate); climate uses each
#'   source's default variables (see [get_climate()]). The watershed boundary
#'   is always built.
#' @param crs EPSG code of the output coordinate system.
#' @param resolution_m Cell size of the common grid in meters.
#' @param gauge_buffer_m With `"gauges"`, distance around the watershed to
#'   search for gauges, in meters.
#' @param landcover_years With `"landcover"`, years of Annual NLCD land cover;
#'   `NULL` for the latest year available.
#' @param climate_start,climate_end With climate layers, first and last date
#'   or year; `NULL` for the whole record. See [get_climate()].
#' @param climate_period With climate layers, two years for period-mean maps,
#'   such as `c(1991, 2020)`; `NULL` for no maps. See [harmonize_climate()].
#' @param email Your email address for LANDFIRE requests (forest and
#'   disturbance); see [get_forest()].
#' @param eml_settings Optional settings for [build_eml()]. Without them, no
#'   EML is written.
#' @param code_version Optional text recorded in the layer catalog, such as a
#'   git commit.
#' @param map Save a map of the watershed with [plot_watershed()].
#'
#' @param log_path Retrieval log to record downloads in; by default
#'   `1_input/retrieval_log.csv` in the project. [build_watersheds()] with
#'   `workers > 1` gives each watershed its own copy and merges them after.
#' @return A list with `huc12`, `files` (the final files, named as in the data
#'   dictionary), `metadata` (paths of the catalog, dictionary, EML, and map
#'   that were written), and `failed` (an error message for each layer that
#'   failed, named by layer).
#'
#' @seealso [build_watersheds()] to run many watersheds.
#' @export
#' @examples
#' \dontrun{
#' result <- build_watershed("100301030801", eml_settings = "eml_settings.yml")
#' result$failed     # empty if every layer worked
#' }
build_watershed <- function(huc12, project_dir = ".",
                            layers = c("dem", "streams", "roads", "roads_tiger", "roads_blm",
                                       "ownership", "landcover", "soils", "precip", "forest",
                                       "disturbance"),
                            crs = 5070, resolution_m = 10, gauge_buffer_m = 0,
                            landcover_years = NULL, climate_start = NULL,
                            climate_end = NULL, climate_period = NULL,
                            email = Sys.getenv("LANDFIRE_EMAIL"),
                            eml_settings = NULL, code_version = NA_character_, map = TRUE,
                            log_path = NULL) {
  all_layers <- c("dem", "streams", "roads", "roads_tiger", "roads_blm", "ownership",
                  "landcover", "soils", "precip", "forest", "disturbance", "gauges",
                  "fire", "snotel", "waterbodies", "wetlands", "dams", "geology",
                  "water_quality",
                  "climate_gridmet",
                  "climate_terraclimate")
  unknown <- setdiff(layers, all_layers)
  if (length(unknown) > 0) {
    stop("Unknown layer(s): ", paste(unknown, collapse = ", "), ". Choose from ",
         paste(all_layers, collapse = ", "), ".", call. = FALSE)
  }
  p <- project_paths(project_dir)
  if (!is.null(log_path)) p$log <- log_path
  meta <- function(layer) file.path(p$input, "source_metadata", layer)

  # The boundary is needed by everything else, so a failure here stops
  if (nchar(huc12) == 8 && resolution_m < 30) {
    warning("HUC8 ", huc12, " at ", resolution_m, " m is tens of millions of cells; terrain and ",
            "connectivity may need 20 GB or more of memory and many hours. Consider ",
            "resolution_m = 30.", call. = FALSE, immediate. = TRUE)
  }
  ws_raw   <- get_watershed(huc12, out_dir = file.path(p$input, "watershed"), log_path = p$log)
  ws_final <- harmonize_attributes(
    harmonize_watershed(ws_raw, crs = crs, out_dir = p$clipped),
    "watershed_boundary", out_dir = p$data)

  raw   <- list(watershed_boundary = ws_raw)
  final <- list(watershed_boundary = ws_final)
  failed <- character(0)

  step <- function(layer, get, harmonize) {
    if (!layer %in% layers) return(invisible())
    result <- tryCatch({
      r <- get()
      list(raw = r, final = harmonize(r))
    }, error = function(e) e)
    if (inherits(result, "error")) {
      failed[[layer]] <<- conditionMessage(result)
      message(huc_label(huc12), " ", huc12, ": ", layer, " failed: ", conditionMessage(result))
    } else {
      raw[[layer]]   <<- if (layer == "precip") {
        # The point table pins the log entry to this watershed; the grids are shared
        c(result$raw, file.path(meta("precip"), paste0("pfds_point_intensity_", huc12, ".txt")))
      } else result$raw
      final[[layer]] <<- result$final
    }
  }

  step("dem",
       function() get_dem(ws_raw, out_dir = file.path(p$input, "dem"), meta_dir = meta("dem"),
                          log_path = p$log),
       function(r) harmonize_dem(r, ws_raw, crs = crs, resolution_m = resolution_m,
                                 out_dir = p$data, inc_dir = file.path(p$incremental, "reprojected")))
  step("streams",
       function() get_streams(ws_raw, out_dir = file.path(p$input, "streams"),
                              meta_dir = meta("streams"), log_path = p$log),
       function(r) harmonize_attributes(harmonize_streams(r, ws_raw, crs = crs, out_dir = p$clipped),
                                        "streams", out_dir = p$data))
  step("roads",
       function() get_roads(ws_raw, out_dir = file.path(p$input, "roads"),
                            meta_dir = meta("roads"), log_path = p$log),
       function(r) harmonize_attributes(harmonize_roads(r, ws_raw, crs = crs, out_dir = p$clipped),
                                        "roads", out_dir = p$data))
  step("roads_tiger",
       function() get_roads_tiger(ws_raw, out_dir = file.path(p$input, "roads_tiger"),
                                  meta_dir = meta("roads_tiger"), log_path = p$log),
       function(r) harmonize_attributes(harmonize_roads(r, ws_raw, crs = crs, out_dir = p$clipped,
                                                        prefix = "roads_tiger"),
                                        "roads_tiger", out_dir = p$data))
  step("roads_blm",
       function() get_roads_blm(ws_raw, out_dir = file.path(p$input, "roads_blm"),
                                meta_dir = meta("roads_blm"), log_path = p$log),
       function(r) harmonize_attributes(harmonize_roads(r, ws_raw, crs = crs, out_dir = p$clipped,
                                                        prefix = "roads_blm"),
                                        "roads_blm", out_dir = p$data))
  step("ownership",
       function() get_ownership(ws_raw, out_dir = file.path(p$input, "ownership"),
                                meta_dir = meta("ownership"), log_path = p$log),
       function(r) harmonize_ownership(r, ws_raw, crs = crs, resolution_m = resolution_m,
                                       clip_dir = p$clipped, out_dir = p$data))
  step("landcover",
       function() get_landcover(ws_raw, years = landcover_years,
                                out_dir = file.path(p$input, "landcover"),
                                meta_dir = meta("landcover"), log_path = p$log),
       function(r) harmonize_landcover(r, ws_raw, crs = crs, resolution_m = resolution_m,
                                       out_dir = p$data))
  step("soils",
       function() get_soils(ws_raw, out_dir = file.path(p$input, "soils"),
                            meta_dir = meta("soils"), log_path = p$log),
       function(r) harmonize_soils(r, ws_raw, crs = crs, resolution_m = resolution_m,
                                   out_dir = p$data)[c("soil_kw", "soil_kf", "soil_pct_no_k")])
  step("precip",
       function() get_precip(ws_raw, out_dir = file.path(p$input, "precip"),
                             meta_dir = meta("precip"), log_path = p$log),
       function(r) harmonize_precip(r, ws_raw, crs = crs, resolution_m = resolution_m,
                                    out_dir = p$data))
  step("forest",
       function() get_forest(ws_raw, email = email, crs = crs,
                             out_dir = file.path(p$input, "forest"),
                             meta_dir = meta("forest"), log_path = p$log),
       function(r) harmonize_forest(r, ws_raw, crs = crs, resolution_m = resolution_m,
                                    out_dir = p$data))
  step("disturbance",
       function() get_disturbance(ws_raw, email = email, crs = crs,
                                  out_dir = file.path(p$input, "disturbance"),
                                  meta_dir = meta("disturbance"), log_path = p$log),
       function(r) harmonize_disturbance(r, ws_raw, crs = crs, resolution_m = resolution_m,
                                         out_dir = p$data)[1:5])

  step("fire",
       function() get_fires(ws_raw, out_dir = file.path(p$input, "fire"),
                            meta_dir = meta("fire"), log_path = p$log),
       function(r) harmonize_fires(r, ws_raw, crs = crs, resolution_m = resolution_m,
                                   clip_dir = p$clipped, out_dir = p$data))

  step("waterbodies",
       function() get_waterbodies(ws_raw, out_dir = file.path(p$input, "waterbodies"),
                                  meta_dir = meta("waterbodies"), log_path = p$log),
       function(r) harmonize_waterbodies(r, ws_raw, crs = crs, clip_dir = p$clipped,
                                         out_dir = p$data))
  step("wetlands",
       function() get_wetlands(ws_raw, out_dir = file.path(p$input, "wetlands"),
                               meta_dir = meta("wetlands"), log_path = p$log),
       function(r) harmonize_wetlands(r, ws_raw, crs = crs, clip_dir = p$clipped,
                                      out_dir = p$data))
  step("dams",
       function() get_dams(ws_raw, out_dir = file.path(p$input, "dams"),
                           meta_dir = meta("dams"), log_path = p$log),
       function(r) harmonize_dams(r, crs = crs, clip_dir = p$clipped, out_dir = p$data))
  step("geology",
       function() get_geology(ws_raw, out_dir = file.path(p$input, "geology"),
                              meta_dir = meta("geology"), log_path = p$log),
       function(r) harmonize_geology(r, ws_raw, crs = crs, clip_dir = p$clipped,
                                     out_dir = p$data))
  step("water_quality",
       function() get_water_quality(ws_raw, out_dir = file.path(p$input, "water_quality"),
                                    log_path = p$log),
       function(r) harmonize_water_quality(r, crs = crs, clip_dir = p$clipped,
                                           out_dir = p$data))
  step("snotel",
       function() get_snotel(ws_raw, out_dir = file.path(p$input, "snotel"),
                             meta_dir = meta("snotel"), log_path = p$log),
       function(r) harmonize_snotel(r, crs = crs, clip_dir = p$clipped, out_dir = p$data))

  for (src in c("gridmet", "terraclimate")) {
    local({
      s <- src
      step(paste0("climate_", s),
           function() get_climate(ws_raw, source = s, start = climate_start, end = climate_end,
                                  out_dir = file.path(p$input, "climate"),
                                  meta_dir = meta("climate"), log_path = p$log),
           function(r) harmonize_climate(r, ws_raw, period = climate_period, crs = crs,
                                         resolution_m = resolution_m, out_dir = p$data))
    })
  }

  if ("gauges" %in% layers) {
    step("gauges",
         function() get_gauges(ws_raw, buffer_m = gauge_buffer_m,
                               out_dir = file.path(p$input, "streamflow"), log_path = p$log),
         function(r) harmonize_gauges(r, crs = crs, clip_dir = p$clipped, out_dir = p$data))
    if (!is.null(raw$gauges) && nrow(sf::st_read(raw$gauges, quiet = TRUE)) > 0) {
      layers <- c(layers, "streamflow")
      step("streamflow",
           function() get_streamflow(raw$gauges, out_dir = file.path(p$input, "streamflow"),
                                     log_path = p$log),
           function(r) harmonize_streamflow(r, out_dir = p$data))
    }
  }

  files <- dictionary_files(final)
  out <- function(name, ext) file.path(p$product, paste0(name, "_", huc12, ext))
  metadata <- list()
  metadata$catalog <- build_layer_catalog(raw, final, log_path = p$log,
                                          code_version = code_version,
                                          out_file = out("layer_catalog", ".csv"))
  metadata$dictionary <- build_data_dictionary(files, out_file = out("data_dictionary", ".csv"))
  # Embedded metadata is a convenience: if it fails, warn and keep the dataset
  tryCatch(embed_metadata(files, catalog_file = metadata$catalog, code_version = code_version),
           error = function(e) warning(huc_label(huc12), " ", huc12,
                                       ": metadata could not be written into the files (",
                                       conditionMessage(e), ").", call. = FALSE))
  if (!is.null(eml_settings)) {
    metadata$eml <- build_eml(metadata$dictionary, metadata$catalog, ws_final, files,
                              settings = eml_settings, crs = crs, resolution_m = resolution_m,
                              out_file = out("eml", ".xml"))
  }
  if (map) {
    # A map is a convenience: if it fails, warn and keep the dataset
    metadata$map <- tryCatch(
      plot_watershed(ws_final, dem_file = final$dem, streams_file = final$streams,
                     roads_file = unlist(final[intersect(c("roads", "roads_tiger", "roads_blm"),
                                                         names(final))]),
                     gauges_file = final$gauges,
                     crs = crs, out_file = out("map", ".png")),
      error = function(e) {
        warning(huc_label(huc12), " ", huc12, ": the map could not be drawn (", conditionMessage(e), ").",
                call. = FALSE)
        NULL
      })
  }
  list(huc12 = huc12, files = files, metadata = metadata, failed = failed)
}

#' Build the full dataset for many watersheds
#'
#' Runs [build_watershed()] for each HUC12 in turn, in one shared project
#' folder. A watershed that fails does not stop the others. Progress is
#' printed as it goes, and a summary table is saved to
#' `4_product/build_summary.csv`.
#'
#' Because downloads already on disk are reused, the simplest way to finish
#' after outages is to run the same call again: only what is missing is
#' downloaded. Shared downloads (NOAA rainfall grids and the LANDFIRE
#' disturbance tables) are downloaded once for all watersheds.
#'
#' @param huc12s HUC12 codes, as text; for example, the `huc12` column of
#'   [huc12s_in()].
#' @inheritParams build_watershed
#' @param workers Number of watersheds to build at once, each in its own R
#'   process. Downloads are mostly waiting on servers, so 2 to 4 workers often
#'   finish a batch several times faster; more can overload a service (several
#'   allow only a few requests at once) or run out of memory, since each worker
#'   holds its own rasters (about 1 GB for a HUC12 at 10 m, more for a HUC10).
#'   With more than one worker, each watershed's progress messages go to
#'   `1_input/logs/build_<code>.txt` instead of the console. Needs the package
#'   installed (not just loaded with `devtools::load_all()`).
#'
#' @return The summary table, invisibly: one row per HUC12 with `status`
#'   (`complete`, `partial`, or `failed`), the layers that failed, the error
#'   message, and the minutes taken.
#'
#' @export
#' @examples
#' \dontrun{
#' basin <- huc12s_in("10030103")
#' summary <- build_watersheds(basin$huc12, project_dir = "smith_river")
#' }
build_watersheds <- function(huc12s, project_dir = ".",
                             layers = c("dem", "streams", "roads", "roads_tiger", "roads_blm",
                                        "ownership", "landcover", "soils", "precip", "forest",
                                        "disturbance"),
                             crs = 5070, resolution_m = 10, gauge_buffer_m = 0,
                             landcover_years = NULL, climate_start = NULL,
                             climate_end = NULL, climate_period = NULL,
                             email = Sys.getenv("LANDFIRE_EMAIL"),
                             eml_settings = NULL, code_version = NA_character_, map = TRUE,
                             workers = 1) {
  huc12s <- unique(as.character(huc12s))
  bad <- huc12s[!grepl("^([0-9]{8}|[0-9]{10}|[0-9]{12})$", huc12s)]
  if (length(bad) > 0) {
    stop("Not 12-, 10-, or 8-digit codes: ", paste(utils::head(bad, 5), collapse = ", "),
         ". Codes can start with 0, so keep them as text.", call. = FALSE)
  }
  # Check once, before hours of work, that LANDFIRE requests can be made
  if (any(c("forest", "disturbance") %in% layers)) check_landfire_email(email)

  args <- list(project_dir = project_dir, layers = layers, crs = crs,
               resolution_m = resolution_m, gauge_buffer_m = gauge_buffer_m,
               landcover_years = landcover_years, climate_start = climate_start,
               climate_end = climate_end, climate_period = climate_period, email = email,
               eml_settings = eml_settings, code_version = code_version, map = map)
  n <- length(huc12s)
  workers <- max(1L, min(as.integer(workers), n))
  if (workers == 1) {
    rows <- lapply(seq_len(n), function(i) build_one(huc12s[i], i, n, args))
  } else {
    rows <- build_parallel(huc12s, args, workers)
  }
  summary <- do.call(rbind, rows)
  out <- file.path(project_paths(project_dir)$product, "build_summary.csv")
  dir.create(dirname(out), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(summary, out, row.names = FALSE)
  message("Summary: ", sum(summary$status == "complete"), " complete, ",
          sum(summary$status == "partial"), " partial, ",
          sum(summary$status == "failed"), " failed. Saved to ", out)
  invisible(summary)
}

# The standard folders under a project folder.
# Build one watershed for build_watersheds() and return its summary row.
build_one <- function(h, i, n, args, log_path = NULL) {
  message(sprintf("[%d/%d] %s %s", i, n, huc_label(h), h))
  start <- Sys.time()
  res <- tryCatch(do.call(build_watershed, c(list(huc12 = h, log_path = log_path), args)),
                  error = function(e) e)
  minutes <- round(as.numeric(difftime(Sys.time(), start, units = "mins")), 1)
  row <- if (inherits(res, "error")) {
    data.frame(huc12 = h, status = "failed", failed_layers = "all",
               message = conditionMessage(res), minutes = minutes, stringsAsFactors = FALSE)
  } else {
    data.frame(huc12 = h,
               status = if (length(res$failed) == 0) "complete" else "partial",
               failed_layers = paste(names(res$failed), collapse = ", "),
               message = paste(res$failed, collapse = " | "),
               minutes = minutes, stringsAsFactors = FALSE)
  }
  message(sprintf("[%d/%d] %s %s: %s (%.1f min)", i, n, huc_label(h), h, row$status, minutes))
  row
}

# Build watersheds in separate R processes. Each watershed records its
# downloads in its own copy of the retrieval log (so processes never write
# one file at once) and its messages in 1_input/logs/build_<code>.txt; the
# new log entries are added to the project log afterwards.
build_parallel <- function(huc12s, args, workers) {
  p <- project_paths(args$project_dir)
  logs <- file.path(p$input, "logs")
  dir.create(logs, recursive = TRUE, showWarnings = FALSE)
  had_log <- file.exists(p$log)
  n_before <- if (had_log) nrow(utils::read.csv(p$log, colClasses = "character")) else 0
  own_log <- file.path(logs, paste0("retrieval_log_", huc12s, ".csv"))
  if (had_log) for (f in own_log) file.copy(p$log, f, overwrite = TRUE)
  msg_file <- file.path(logs, paste0("build_", huc12s, ".txt"))
  message("Building ", length(huc12s), " watersheds with ", workers,
          " workers; progress for each is written to ", logs)
  cl <- parallel::makePSOCKcluster(workers)
  on.exit(parallel::stopCluster(cl), add = TRUE)
  parallel::clusterEvalQ(cl, suppressPackageStartupMessages(library(watershedharmonize)))
  # build_one is passed along; its package namespace is loaded on each worker
  rows <- parallel::clusterApplyLB(cl, seq_along(huc12s), function(i, huc12s, args, own_log,
                                                                   msg_file, one) {
    unlink(msg_file[i])
    withCallingHandlers(
      one(huc12s[i], i, length(huc12s), args, log_path = own_log[i]),
      message = function(m) {
        cat(conditionMessage(m), file = msg_file[i], append = TRUE)
        invokeRestart("muffleMessage")
      })
  }, huc12s = huc12s, args = args, own_log = own_log, msg_file = msg_file, one = build_one)
  for (r in rows) {
    message(sprintf("%s %s: %s (%.1f min)", huc_label(r$huc12), r$huc12, r$status, r$minutes))
  }
  merge_logs(p$log, own_log, n_before)
  rows
}

# Add the entries each watershed's log gained during the build to the
# project log, then remove the per-watershed copies.
merge_logs <- function(log_path, own_log, n_before) {
  new <- lapply(own_log[file.exists(own_log)], function(f) {
    d <- utils::read.csv(f, colClasses = "character")
    if (nrow(d) > n_before) d[(n_before + 1):nrow(d), , drop = FALSE] else NULL
  })
  new <- do.call(rbind, new[!vapply(new, is.null, logical(1))])
  if (!is.null(new) && nrow(new) > 0) {
    first <- !file.exists(log_path)
    if (!first) upgrade_log(log_path)
    utils::write.table(new, log_path, sep = ",", row.names = FALSE, col.names = first,
                       append = !first)
  }
  unlink(own_log)
  invisible(if (is.null(new)) 0L else nrow(new))
}

project_paths <- function(project_dir) {
  list(input       = file.path(project_dir, "1_input"),
       log         = file.path(project_dir, "1_input", "retrieval_log.csv"),
       incremental = file.path(project_dir, "3_incremental"),
       clipped     = file.path(project_dir, "3_incremental", "clipped"),
       product     = file.path(project_dir, "4_product"),
       data        = file.path(project_dir, "4_product", "data"))
}

# Final files named as the data dictionary expects: vector layers by layer,
# rasters by variable.
dictionary_files <- function(final) {
  files <- list()
  for (layer in names(final)) {
    f <- final[[layer]]
    if (layer == "ownership") {
      files$ownership <- unname(f[["ownership"]])
      files$ownership_manager <- unname(f[["ownership_manager"]])
    } else if (layer %in% c("watershed_boundary", "streams", "roads", "roads_tiger", "roads_blm",
                            "dem", "gauges", "streamflow", "waterbodies", "wetlands", "dams", "geology")) {
      files[[layer]] <- unname(unlist(f))[1]
    } else {
      files <- c(files, as.list(f))
    }
  }
  files
}
