#' Describe a raster or vector file
#'
#' Reports a layer's type, coordinate system, resolution, and size. Grids
#' inside zip files (such as NOAA Atlas 14 or LANDFIRE downloads) are read in
#' place. A raster with no coordinate system is reported as "not defined in
#' source file".
#'
#' @param file Path to a GeoTIFF, ASCII grid, NetCDF file, zip holding a
#'   GeoTIFF or ASCII grid, CSV table, or a vector file that sf can read.
#'   Anything else is reported as a file with its size on disk.
#'
#' @return A list with `type`, `crs`, `resolution` (`NA` for vectors and
#'   tables), and `size`.
#'
#' @export
#' @examples
#' f <- tempfile(fileext = ".tif")
#' terra::writeRaster(terra::rast(nrows = 2, ncols = 3, vals = 1:6), f)
#' describe_layer(f)
describe_layer <- function(file) {
  if (grepl("\\.zip$", file)) {
    inner <- grep("\\.(asc|tif)$", utils::unzip(file, list = TRUE)$Name, value = TRUE)[1]
    if (is.na(inner)) stop("No .asc or .tif grid inside ", file, call. = FALSE)
    file <- paste0("/vsizip/", normalizePath(file, winslash = "/"), "/", inner)
  }
  if (grepl("\\.csv$", file, ignore.case = TRUE)) {
    d <- utils::read.csv(file, nrows = -1, stringsAsFactors = FALSE)
    return(list(type = "table", crs = NA_character_, resolution = NA_character_,
                size = paste(nrow(d), "rows x", ncol(d), "columns")))
  }
  if (grepl("\\.(tif|asc|nc)$", file, ignore.case = TRUE)) {
    r <- tryCatch(suppressWarnings(terra::rast(file)), error = function(e) NULL)
    if (is.null(r)) return(file_only(file))
    crs <- terra::crs(r, describe = TRUE)
    list(
      type       = "raster",
      crs        = if (terra::crs(r) == "") "not defined in source file"
                   else if (is.na(crs$code)) crs$name
                   else paste0(crs$authority, ":", crs$code, " (", crs$name, ")"),
      resolution = paste(signif(terra::res(r), 6), collapse = " x "),
      size       = paste(terra::nrow(r), "rows x", terra::ncol(r), "cols",
                         if (terra::nlyr(r) > 1) paste("x", terra::nlyr(r), "layers"))
    )
  } else {
    v <- tryCatch(suppressWarnings(sf::st_read(file, quiet = TRUE)), error = function(e) NULL)
    if (is.null(v)) return(file_only(file))
    crs <- sf::st_crs(v)
    list(
      type       = paste("vector", as.character(sf::st_geometry_type(v, by_geometry = FALSE))),
      crs        = paste0("EPSG:", crs$epsg, " (", crs$Name, ")"),
      resolution = NA_character_,
      size       = paste(nrow(v), "features")
    )
  }
}

# A file the package cannot open as a raster, vector, or table.
file_only <- function(file) {
  list(type = "file", crs = NA_character_, resolution = NA_character_,
       size = paste(format(file.size(file), big.mark = ","), "bytes"))
}

#' How each layer is processed
#'
#' One sentence or paragraph per layer describing what the package's
#' `harmonize_*()` function does to it. [build_layer_catalog()] copies these
#' into the catalog, and [build_eml()] copies them into the EML methods. If
#' you process a layer differently, change its note:
#' `notes <- processing_notes(); notes["dem"] <- "..."`. The notes go into
#' XML, so avoid the characters `<` and `>`.
#'
#' @return A named character vector, named by layer: `watershed_boundary`,
#'   `dem`, `streams`, `soils`, `precip`, `forest`, `disturbance`, `roads`,
#'   `roads_tiger`, `roads_blm`, `ownership`, `landcover`, `gauges`, `streamflow`,
#'   `fire`, `snotel`, `waterbodies`, `wetlands`,
#'   `dams`, `geology`, `water_quality`, `climate_gridmet`, `climate_terraclimate`, `terrain`,
#'   `connectivity`, `surface`, `wetness`, `stream_distance`, `catchments`,
#'   `road_crossings`, `road_density`, `zonal_summary`, `rusle`, `debris_flow`.
#'
#' @export
#' @examples
#' processing_notes()[["soils"]]
processing_notes <- function() {
  c(
    watershed_boundary = "Reprojected to output CRS; attributes renamed and converted per crosswalk.",
    dem     = paste("Reprojected and resampled (bilinear) to common grid; masked to watershed;",
                    "no pit or flat filling; elevations keep the source vertical datum (see",
                    "version); NoData = -9999."),
    streams = "Reprojected to output CRS; clipped to watershed; attributes renamed and converted per crosswalk.",
    soils   = paste("Component K from first horizon with a value; map unit K as component-percent",
                    "weighted mean of components with K (kwfact and kffact separately); percent of",
                    "map unit without K recorded; polygons rasterized to common grid (cell centers);",
                    "masked to watershed; NoData = -9999."),
    precip  = paste("Grids read from original zips; NAD83 geographic assigned where the grid has",
                    "no CRS; cropped to watershed + 2 km; depth (0.001 in) converted to intensity",
                    "(mm/hr) using crosswalk factors; resampled (bilinear) from ~800 m to common",
                    "grid; masked to watershed; NoData = -9999."),
    forest  = paste("LANDFIRE products requested in output CRS; canopy height converted from",
                    "decimeters to meters; resampled from 30 m to common grid with nearest",
                    "neighbor (classed values); masked to watershed; NoData = -9999."),
    disturbance = paste("Annual codes translated with each year's own LANDFIRE attribute table;",
                        "LANDFIRE DIST_TYPE values grouped into harvest, fire, insect, and other per",
                        "the disturbance groups table; LANDFIRE SEVERITY labels ranked 1 (low or",
                        "unburned), 2 (medium or moderate), 3 (high) by their first word, and 0 when",
                        "the label is not a severity class (e.g. No Severity). Summarized per cell at",
                        "30 m: each group keeps its own most recent year, so a cell with insect",
                        "mortality that later burned has both an insect year and a fire year;",
                        "dist_last_severity is the severity of the most recent disturbance of any",
                        "group; dist_count is the number of years with any disturbance. Every source",
                        "label with its assigned group and rank is listed in the watershed's",
                        "disturbance_codes_[HUC12].csv. Resampled to common grid with",
                        "nearest neighbor; masked to watershed; NoData = -9999."),
    roads_tiger = paste("Census TIGER/Line All Roads for every county touching the watershed,",
                        "vehicle road classes only (MTFCC S1100, S1200, S1400, S1500, S1630, S1640,",
                        "S1730, S1740, S1780); reprojected to output CRS; clipped to watershed;",
                        "attributes renamed per crosswalk. Overlaps Forest Service roads in part;",
                        "kept as a separate layer."),
    roads_blm = paste("BLM Ground Transportation Linear Features Public Display, roads managed",
                      "for public and limited public motorized use (layers 0 and 1), touching",
                      "the watershed; reprojected to output CRS; clipped to",
                      "watershed; attributes renamed and converted per crosswalk (GIS miles to",
                      "km, whole route). Coded attributes keep BLM codes; see the layer",
                      "description in source metadata."),
    ownership = paste("USGS PAD-US fee-manager areas (fee lands plus DOD and tribal areas)",
                      "touching the watershed; made valid; reprojected to output CRS; clipped to",
                      "watershed; ground not covered by PAD-US labeled Private or unknown;",
                      "attributes renamed per crosswalk (PAD-US codes kept). Manager name",
                      "rasterized to the common grid by cell center (fee land over other",
                      "categories where areas overlap), 0 = private or unknown, codes listed in",
                      "ownership_legend_[HUC12].csv; masked to watershed."),
    landcover = paste("USGS Annual NLCD land cover (30 m, 16 classes) for the watershed plus",
                      "300 m, from the MRLC Web Coverage Service or the Source Cooperative copy",
                      "of the USGS mosaics (source and collection in the retrieval log); resampled to the common",
                      "grid by nearest neighbor (each 30 m cell becomes 9 cells of the same",
                      "class); masked to watershed; class names stored with the raster; class",
                      "areas and percents per year in land_cover_summary_[HUC12].csv."),
    climate_gridmet = paste("gridMET daily climate (about 4 km, 1/24 degree) cut to a box",
                            "around the watershed plus 5 km by the THREDDS NetCDF Subset Service;",
                            "watershed average per day of the cells weighted by their area",
                            "inside the watershed (cells without a value that day left out);",
                            "temperatures converted from K to degrees C. Period maps: mean",
                            "annual totals (precipitation, reference ET) or means over whole",
                            "years on the source grid, interpolated bilinearly to the common",
                            "grid and masked to watershed."),
    climate_terraclimate = paste("TerraClimate monthly climate and water balance (about 4 km)",
                                 "cut to a box around the watershed plus 5 km by the THREDDS",
                                 "NetCDF Subset Service; watershed average per month of the",
                                 "cells weighted by their area inside the watershed. Period",
                                 "maps: mean annual totals (precipitation, AET, PET, runoff,",
                                 "climatic water deficit) or means over whole years on the",
                                 "source grid, interpolated bilinearly to the common grid and",
                                 "masked to watershed."),
    fire = paste("MTBS burned area boundaries of fires touching the watershed, reprojected",
                 "to output CRS, clipped to watershed, area inside the watershed added,",
                 "attributes renamed and converted per crosswalk (acres to km2;",
                 "fire_area_km2 is the whole fire). MTBS thematic burn severity for each",
                 "fire year, requested from the image service one year at a time in",
                 "EPSG:5070 at 30 m (nearest neighbor), resampled to the common grid by",
                 "nearest neighbor, masked to watershed, class names stored with the",
                 "raster; class areas per year in fire_severity_summary_[HUC12].csv."),
    water_quality = paste("Water Quality Portal sites inside the watershed or within the search",
                          "distance (WQX 3.0 site search by box, kept by standardized location),",
                          "reprojected, attributes renamed per crosswalk. Results (WQX 3.0",
                          "basicPhysChem profile, requested by site ID) as one row per result,",
                          "values and units as reported (not converted); quality-control samples",
                          "flagged and left out of the summary."),
    geology = paste("USGS SGMC geologic map units touching the watershed, reprojected to",
                    "output CRS, clipped to watershed, pieces of each map unit merged into one",
                    "feature, area and percent of watershed added, blank text set to NA,",
                    "attributes renamed per crosswalk (age_min/age_max to",
                    "age_youngest/age_oldest)."),
    dams = paste("National Inventory of Dams records inside the watershed or within the",
                 "search distance, reprojected to output CRS, attributes renamed and",
                 "converted per crosswalk (feet to m, acre-feet to m3, acres and square",
                 "miles to km2, ft3/s to m3/s); owner names not retrieved, only owner types."),
    wetlands = paste("USFWS National Wetlands Inventory polygons touching the watershed,",
                     "reprojected to output CRS, clipped to watershed, area inside the",
                     "watershed added, Cowardin code split into system, first class, and water",
                     "regime with names, attributes renamed and converted per crosswalk (acres",
                     "to km2); wetland_area_km2 is the whole polygon."),
    waterbodies = paste("NHDPlus HR waterbodies touching the watershed, reprojected to output",
                        "CRS, clipped to watershed, area inside the watershed and feature type",
                        "name added, attributes renamed and converted per crosswalk (feature",
                        "date from milliseconds); waterbody_area_km2 is the whole waterbody."),
    snotel = paste("NRCS SNOTEL stations within the search distance of the watershed",
                   "(the AWDB station list filtered by distance to the watershed), reprojected",
                   "to output CRS, attributes renamed and converted per crosswalk (elevation",
                   "from feet to meters). Daily records of every station combined into one",
                   "table, one row per station and day, converted from inches to mm (snow",
                   "depth to cm) and from degrees F to degrees C; values as reported by NRCS,",
                   "without further quality screening."),
    gauges = paste("USGS monitoring locations with a daily mean discharge series (parameter",
                   "00060, statistic 00003) within the search buffer of the watershed, one",
                   "record per gauge (primary series); reprojected to output CRS; attributes",
                   "renamed and converted per crosswalk (drainage areas from mi2 to km2)."),
    streamflow = paste("USGS daily mean discharge for those gauges, requested together;",
                       "converted from ft3/s to m3/s; approval status (Approved or",
                       "Provisional) and qualifiers kept as published."),
    terrain = paste("Derived from the harmonized DEM: closed depressions filled (Planchon and",
                    "Darboux 2002, 1 mm per cell gradient across filled areas) for flow routing",
                    "only; slope of the filled surface in m/m from the eight surrounding cells;",
                    "D8 flow direction to the steepest downhill neighbor; contributing area in",
                    "km2 accumulated along D8 paths. Every boundary cell can be an outlet."),
    watershed_metrics = paste("Shape, relief, slope, and drainage metrics computed from the",
                              "harmonized boundary, DEM, and streams by watershed_metrics():",
                              "basin length is the longest straight line across the boundary;",
                              "slope from the DEM cells inside the watershed; drainage density",
                              "from the streams clipped to the watershed. Hypsometric curve:",
                              "share of the watershed area above each relative elevation."),
    surface = paste("Aspect and curvature from the harmonized DEM by surface_layers():",
                    "aspect in degrees clockwise from north (NA on flat cells); total,",
                    "profile, and plan curvature in 1/m from the Zevenbergen and Thorne",
                    "(1987) fit of each 3 x 3 neighborhood, positive where convex."),
    wetness = paste("Topographic wetness index ln(a / tan b) (Beven and Kirkby 1979) by",
                    "wetness_index(): specific catchment area a from D-infinity",
                    "(Tarboton 1997) or D8 accumulation on the filled DEM divided by the",
                    "cell width; slope b of the filled DEM, at least 0.001 m/m."),
    stream_distance = paste("Height above nearest drainage (Renno et al. 2008) and flow-path",
                            "distance to stream by stream_distance_layers(): D8 paths on the",
                            "filled DEM followed to the first cell touched by a stream line;",
                            "NA where a path leaves the DEM without reaching a stream."),
    catchments = paste("Catchments delineated by delineate_catchments(): each point moved to",
                       "the cell of largest D8 contributing area within the snap distance,",
                       "then every cell draining to it on the filled DEM, as one polygon."),
    road_crossings = paste("Road-stream crossings by road_stream_crossings(): intersections of",
                           "the harmonized road and stream lines, one point per crossing (a",
                           "road running along a stream reported once, at the middle of the",
                           "overlap; points repeated at shared vertices removed); depends on",
                           "how well the road and stream datasets line up."),
    road_density = paste("Road density by road_density(): road length inside the watershed",
                         "and inside bands within each buffer distance of the streams,",
                         "divided by each zone's area; one row per road layer (layers can",
                         "overlap, so they are not added); crossings counted as in",
                         "road_stream_crossings()."),
    zonal_summary = paste("Raster summaries by zonal_summary(): cells whose center is inside",
                          "each zone (the watershed, bands within set distances of the streams,",
                          "or polygons such as land managers, clipped to the watershed);",
                          "mean, standard deviation, and quartiles for continuous rasters;",
                          "area and percent of each class for labeled rasters."),
    rusle = paste("RUSLE soil loss by rusle(): A = R x K x LS x C x P (Renard et al. 1997)",
                  "on the common grid in metric units; K from SSURGO whole-soil K times",
                  "0.1317; LS by the unit contributing area method (Moore and Burch",
                  "1986) from D-infinity or D8 flow on the filled DEM, with the",
                  "contributing width capped at the maximum slope length; C from land",
                  "cover and a C table (rough, uncalibrated defaults unless replaced);",
                  "R from annual precipitation (Renard and Freimund 1994) or a given",
                  "value. A relative index of hillslope sheet and rill erosion."),
    debris_flow = paste("Post-fire debris-flow likelihood by debris_flow_likelihood(): the M1",
                        "logistic model of Staley et al. (2017) for each stream segment's",
                        "catchment (D8 on the filled DEM), with T the share burned at",
                        "moderate or high severity on slopes of 23 degrees or more, F mean",
                        "dNBR / 1000 (estimated from MTBS severity classes unless a dNBR",
                        "raster is given), S mean SSURGO KF-factor, and the published",
                        "coefficients for the rainfall duration."),
    connectivity = paste("Index of sediment connectivity (Cavalli et al. 2013) from the",
                         "harmonized DEM, filled for routing: upslope component from D-infinity",
                         "contributing area and mean weight and slope (Tarboton 1997);",
                         "downslope impedance along D8 paths to the nearest stream (NHD streams",
                         "rasterized and widened by one cell); slope bounded to 0.005-1 m/m;",
                         "weight 1 - RI/RImax from surface roughness RI (5 x 5 standard",
                         "deviation of the DEM minus its 5 x 5 mean), bounded below at 0.001."),
    roads   = paste("National Forest System roads only (no county, state, or private roads);",
                    "reprojected to output CRS; clipped to watershed; attributes renamed and",
                    "converted per crosswalk (GIS miles to km). road_length_km describes the",
                    "whole road segment, not the clipped piece.")
  )
}

# Table layers whose columns depend on what was downloaded.
optional_column_layers <- c("climate_gridmet", "climate_terraclimate", "snotel")

# Package functions that retrieve and process each layer.
layer_functions <- c(
  watershed_boundary = "get_watershed(); harmonize_watershed(); harmonize_attributes()",
  dem         = "get_dem(); harmonize_dem()",
  streams     = "get_streams(); harmonize_streams(); harmonize_attributes()",
  soils       = "get_soils(); harmonize_soils()",
  precip      = "get_precip(); harmonize_precip()",
  forest      = "get_forest(); harmonize_forest()",
  disturbance = "get_disturbance(); harmonize_disturbance()",
  roads       = "get_roads(); harmonize_roads(); harmonize_attributes()",
  roads_tiger = "get_roads_tiger(); harmonize_roads(); harmonize_attributes()",
  roads_blm   = "get_roads_blm(); harmonize_roads(); harmonize_attributes()",
  ownership   = "get_ownership(); harmonize_ownership()",
  landcover   = "get_landcover(); harmonize_landcover()",
  gauges      = "get_gauges(); harmonize_gauges()",
  streamflow  = "get_streamflow(); harmonize_streamflow()",
  fire        = "get_fires(); harmonize_fires(); harmonize_attributes()",
  snotel      = "get_snotel(); harmonize_snotel(); harmonize_attributes()",
  waterbodies = "get_waterbodies(); harmonize_waterbodies(); harmonize_attributes()",
  wetlands    = "get_wetlands(); harmonize_wetlands(); harmonize_attributes()",
  dams        = "get_dams(); harmonize_dams(); harmonize_attributes()",
  geology     = "get_geology(); harmonize_geology(); harmonize_attributes()",
  water_quality = "get_water_quality(); harmonize_water_quality(); harmonize_attributes()",
  climate_gridmet      = "get_climate(source = \"gridmet\"); harmonize_climate()",
  climate_terraclimate = "get_climate(source = \"terraclimate\"); harmonize_climate()"
)

#' Build the layer catalog
#'
#' Writes one row per layer combining the retrieval log (source, version,
#' retrieval date, checksum) with the properties of the raw and harmonized
#' files (see [describe_layer()]), how the layer was processed (see
#' [processing_notes()]), and the functions and code version that made it.
#'
#' Each layer is matched to the newest log row that lists all of its raw
#' files, not just the newest row for the layer, so a log shared by several
#' watersheds still gives the right entry. A layer can have several files (soils has two);
#' the first is described and all are listed.
#'
#' @param raw,harmonized Named lists of file paths, one element per layer.
#'   Names must match the layer names in the retrieval log (such as
#'   `watershed_boundary`, `dem`, `streams`, `soils`, `precip`, `forest`,
#'   `disturbance`, `roads`).
#' @param log_path The retrieval log; see [log_retrieval()].
#' @param processing Processing note for each layer, named by layer.
#' @param code_version Text identifying the code that made the files, such as
#'   a git commit. The package version is always recorded as well.
#' @param out_file Where to write the catalog.
#'
#' @return The path of the catalog (CSV).
#'
#' @export
#' @examples
#' \dontrun{
#' build_layer_catalog(
#'   raw        = list(watershed_boundary = ws_raw, dem = dem_file),
#'   harmonized = list(watershed_boundary = ws_final, dem = dem_final))
#' }
build_layer_catalog <- function(raw, harmonized,
                                log_path = "1_input/retrieval_log.csv",
                                processing = processing_notes(),
                                code_version = NA_character_,
                                out_file = "4_product/layer_catalog.csv") {
  if (is.null(names(raw)) || !all(names(raw) %in% names(harmonized))) {
    stop("`raw` and `harmonized` must be lists named by layer, with the same names.",
         call. = FALSE)
  }
  log     <- utils::read.csv(log_path, stringsAsFactors = FALSE)
  version <- paste0("watershedharmonize ", utils::packageVersion("watershedharmonize"),
                    if (!is.na(code_version)) paste0("; ", code_version))

  rows <- lapply(names(raw), function(layer) {
    raw_files <- unname(unlist(raw[[layer]]))
    out_files <- unname(unlist(harmonized[[layer]]))
    # The log entry must list every raw file, so a file shared by several
    # watersheds (such as a NOAA rainfall grid) matches this watershed's entry
    has_all <- vapply(log$file, function(f) all(vapply(raw_files, grepl, logical(1),
                                                       x = f, fixed = TRUE)), logical(1))
    match <- log[log$layer == layer & has_all, ]
    if (nrow(match) == 0) {
      stop("No retrieval log entry for ", raw_files[1], " in ", log_path,
           ". Download it again with refresh = TRUE so it is logged.", call. = FALSE)
    }
    entry <- utils::tail(match, 1)
    md5   <- if (is.null(entry$md5) || is.na(entry$md5)) {
      "not recorded (downloaded before checksums were logged)"
    } else entry$md5
    nat <- describe_layer(raw_files[1])
    out <- describe_layer(out_files[1])
    note <- if (layer %in% names(processing)) unname(processing[[layer]]) else NA_character_
    fun  <- if (layer %in% names(layer_functions)) unname(layer_functions[[layer]]) else NA_character_
    data.frame(
      layer             = layer,
      source            = entry$source,
      source_url        = entry$url,
      version           = entry$version,
      retrieved         = entry$retrieved,
      source_md5        = md5,
      data_type         = out$type,
      native_crs        = nat$crs,
      native_resolution = nat$resolution,
      output_crs        = out$crs,
      output_resolution = out$resolution,
      output_size       = out$size,
      processing        = note,
      functions         = fun,
      code_version      = version,
      raw_file          = paste(raw_files, collapse = "; "),
      harmonized_file   = paste(out_files, collapse = "; "),
      stringsAsFactors  = FALSE
    )
  })
  catalog <- do.call(rbind, rows)
  dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(catalog, out_file, row.names = FALSE)
  out_file
}

#' Build the data dictionary
#'
#' Writes one row per variable in the final dataset, combining the crosswalk
#' (name, units, description, and how the value was derived) with the actual
#' values in the final files: data type, range, and, for vector layers, the
#' number of missing values.
#'
#' @param files Named list of final file paths. Names match crosswalk layers:
#'   vector layers by layer (`watershed_boundary`, `streams`, `roads`), and
#'   rasters by variable (`dem`, `soil_kw`, `precip_2yr_30m`, ...).
#' @param crosswalk_file Crosswalk table; see [crosswalk_path()].
#' @param out_file Where to write the dictionary.
#'
#' @return The path of the data dictionary (CSV).
#'
#' @export
#' @examples
#' \dontrun{
#' build_data_dictionary(list(watershed_boundary = ws_final, dem = dem_final))
#' }
build_data_dictionary <- function(files, crosswalk_file = crosswalk_path(),
                                  out_file = "4_product/data_dictionary.csv") {
  cw <- utils::read.csv(crosswalk_file, colClasses = "character", na.strings = "")
  cw <- expand_year_rows(cw, names(files))
  cw <- cw[toupper(cw$keep) == "TRUE" & cw$layer %in% names(files), ]
  # Climate tables hold only the variables someone chose to download, so
  # their other crosswalk rows are skipped rather than reported missing
  optional <- which(cw$layer %in% optional_column_layers)
  if (length(optional) > 0) {
    present <- vapply(optional, function(i) {
      f <- unlist(files[[cw$layer[i]]])[1]
      cw$harmonized_name[i] %in% names(utils::read.csv(f, nrows = 1, check.names = FALSE))
    }, logical(1))
    cw <- cw[!seq_len(nrow(cw)) %in% optional[!present], , drop = FALSE]
  }
  if (nrow(cw) == 0) {
    stop("None of the names in `files` match a kept crosswalk layer in ", crosswalk_file,
         call. = FALSE)
  }

  rows <- lapply(seq_len(nrow(cw)), function(i) {
    row  <- cw[i, ]
    file <- unlist(files[[row$layer]])[1]
    is_raster <- grepl("\\.tif$", file)
    if (is_raster) {
      r   <- terra::rast(file)
      mm  <- terra::global(r, c("min", "max"), na.rm = TRUE)
      # A layer with no values at all (e.g. no harvest recorded) gives NaN
      rng <- if (!is.finite(mm$min)) "no values (none recorded)" else
        paste(signif(mm$min, 6), "to", signif(mm$max, 6))
      vals <- list(type = "numeric (raster)", range = rng, n_missing = NA_integer_)
    } else {
      d <- if (grepl("\\.csv$", file)) utils::read.csv(file, stringsAsFactors = FALSE) else
        sf::st_drop_geometry(sf::st_read(file, quiet = TRUE))
      if (!row$harmonized_name %in% names(d)) {
        stop("Column ", row$harmonized_name, " is not in ", file,
             ". Was it made with harmonize_attributes() and this crosswalk?", call. = FALSE)
      }
      vals <- summarize_values(d[[row$harmonized_name]])
    }

    steps <- c(
      if (!identical(row$source_attribute, row$harmonized_name))
        paste0(if (is_raster) "derived from " else "renamed from ", row$source_attribute),
      if (!is.na(row$nodata_source)) paste0("source NoData ", row$nodata_source, " set to NA"),
      if (!is.na(row$multiply_by))   paste0("multiplied by ", row$multiply_by,
                                            " (", row$source_units, " to ", row$units, ")"),
      if (!is.na(row$units) && row$units == "date") "converted to date"
    )

    data.frame(
      variable         = row$harmonized_name,
      layer            = row$layer,
      description      = row$description,
      units            = ifelse(is.na(row$units), "", row$units),
      data_type        = vals$type,
      range            = vals$range,
      n_missing        = vals$n_missing,
      source_attribute = row$source_attribute,
      processing       = paste(steps, collapse = "; "),
      stringsAsFactors = FALSE
    )
  })
  dictionary <- do.call(rbind, rows)
  dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(dictionary, out_file, row.names = FALSE)
  out_file
}

# Crosswalk rows for layers that have one variable per year use "{year}" in
# their names (land_cover_{year}); turn each into a row for every matching
# layer in `layers` (land_cover_2005, land_cover_2025, ...).
expand_year_rows <- function(cw, layers) {
  # {year} is one year (land_cover_2025); {period} is two (gridmet_precip_1991_2020)
  slots <- c("{year}" = "([0-9]{4})", "{period}" = "([0-9]{4}_[0-9]{4})")
  templ <- grepl("\\{(year|period)\\}", cw$layer)
  if (!any(templ)) return(cw)
  extra <- do.call(rbind, lapply(which(templ), function(i) {
    slot <- regmatches(cw$layer[i], regexpr("\\{(year|period)\\}", cw$layer[i]))
    pattern <- paste0("^", sub(slot, slots[[slot]], cw$layer[i], fixed = TRUE), "$")
    hits <- layers[grepl(pattern, layers)]
    if (length(hits) == 0) return(NULL)
    yrs <- sub(pattern, "\\1", hits)
    rows <- cw[rep(i, length(hits)), ]
    rows$layer <- hits
    rows$harmonized_name <- vapply(yrs, function(y) sub(slot, y, cw$harmonized_name[i],
                                                       fixed = TRUE), "")
    rows$description <- paste0(rows$description, " (", sub("_", "-", yrs), ")")
    rows
  }))
  rbind(cw[!templ, ], extra)
}

# Data type, range, and missing count of one column.
summarize_values <- function(x) {
  # Large whole numbers (IDs such as nhdplus_id) are written in full, not in
  # scientific notation, which would hide their digits
  fmt <- function(v) {
    if (is.numeric(v) && abs(v) >= 1e6 && v == round(v)) {
      format(v, scientific = FALSE, big.mark = "")
    } else format(v)
  }
  rng <- if (is.numeric(x) || inherits(x, "Date")) {
    if (all(is.na(x))) NA_character_
    else paste(fmt(min(x, na.rm = TRUE)), "to", fmt(max(x, na.rm = TRUE)))
  } else {
    paste(length(unique(stats::na.omit(x))), "distinct values")
  }
  list(type = class(x)[1], range = rng, n_missing = sum(is.na(x)))
}
