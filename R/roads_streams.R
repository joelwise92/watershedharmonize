#' Find where roads cross streams
#'
#' Finds every point where a road line crosses a stream line, the usual
#' places for culverts and bridges and a common source of road sediment
#' reaching streams. Each crossing carries the road's and the stream's
#' attributes, so crossings on perennial streams or large drainages can be
#' picked out.
#'
#' Where a road runs along a stream (the two lines overlap rather than
#' cross), the overlap is reported once, at its midpoint. Crossings are
#' counted per road layer: with several layers (Forest Service and Census
#' roads, say), a road mapped in both is counted in each, with `road_source`
#' telling them apart. Crossings depend on how well the two datasets line up:
#' a road that bridges a stream on the ground but is mapped a little short of
#' it is missed, and a road mapped across a stream it does not cross is not.
#'
#' @param roads_file Path(s) to road lines, such as harmonized `roads_*.gpkg`,
#'   `roads_tiger_*.gpkg`, or `roads_blm_*.gpkg`. Names, if given, become
#'   `road_source`; otherwise it comes from the file name.
#' @param streams_file Path to the stream lines.
#' @param out_file Path of the GeoPackage to write.
#'
#' @return The path of `out_file`: one point per crossing with `crossing_id`,
#'   `road_source`, `road_id`, `road_name`, the stream's `nhdplus_id`,
#'   `stream_name`, `stream_order`, `feature_code`, `stream_flow`
#'   (perennial, intermittent, ephemeral, or artificial path) and
#'   `drainage_area_km2` where the streams have them, `crossing_type`
#'   (`"cross"` or `"overlap"`), and `x` and `y`.
#' @seealso [road_density()]
#' @export
#' @examples
#' \dontrun{
#' road_stream_crossings(c(roads_final, roads_tiger_final), streams_final,
#'                       out_file = "4_product/data/road_crossings_100301030801.gpkg")
#' }
road_stream_crossings <- function(roads_file, streams_file,
                                  out_file = "4_product/data/road_crossings.gpkg") {
  st <- read_streams(streams_file)
  roads <- read_roads(roads_file, sf::st_crs(st))
  pts <- crossing_points(roads, st)
  sources <- attr(roads, "sources")
  dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
  sf::st_write(pts, out_file, delete_dsn = TRUE, quiet = TRUE)
  n <- vapply(sources, function(s) sum(pts$road_source == s), integer(1))
  message(nrow(pts), " road-stream crossing(s) (",
          paste(sources, n, sep = ": ", collapse = ", "), ")")
  out_file
}

#' Road density for a watershed and near its streams
#'
#' Computes road length per unit area for the whole watershed and for bands
#' along its streams (all ground within each buffer distance of a stream,
#' inside the watershed). Road density near streams is often a better guide
#' to road sediment reaching streams than density over the whole watershed.
#' With streams, the whole-watershed rows also give the number of road-stream
#' crossings and crossings per km of stream.
#'
#' Each road layer gets its own rows, including layers with no roads in the
#' watershed (length 0). Layers overlap (a Forest Service road may also be a
#' Census road), so add them only if you know they do not.
#'
#' HUC codes can start with 0, so read the table with
#' `read.csv(file, colClasses = c(huc12 = "character"))` to keep them as text.
#'
#' @param roads_file Path(s) to road lines; names, if given, become
#'   `road_source`, as in [road_stream_crossings()].
#' @param watershed_file Path to the watershed boundary.
#' @param streams_file Optional path to the stream lines, for the buffer rows
#'   and crossings.
#' @param buffers_m Distances from streams, in meters, for the near-stream
#'   rows.
#' @param out_file Path of the CSV to write. By default
#'   `4_product/data/road_density_<HUC>.csv`, which [compare_watersheds()]
#'   finds.
#'
#' @return The path of `out_file`: one row per road source and zone, with
#'   `huc12`, `road_source`, `zone` (`"watershed"` or `"stream buffer"`),
#'   `buffer_m`, `zone_area_km2`, `road_length_km`, `road_density_km_km2`, and
#'   for the watershed rows `stream_length_km`, `n_crossings`, and
#'   `crossings_per_stream_km`.
#' @seealso [road_stream_crossings()]
#' @export
#' @examples
#' \dontrun{
#' road_density(c(fs = roads_final, census = roads_tiger_final), ws_final,
#'              streams_final, buffers_m = c(30, 100),
#'              out_file = "4_product/data/road_density_100301030801.csv")
#' }
road_density <- function(roads_file, watershed_file, streams_file = NULL,
                         buffers_m = c(30, 100), out_file = NULL) {
  ws <- sf::st_read(watershed_file, quiet = TRUE)
  if (isTRUE(sf::st_is_longlat(ws))) {
    stop("road_density() needs a projected watershed in meters; use the harmonized one.",
         call. = FALSE)
  }
  huc <- if ("huc12" %in% names(ws)) as.character(ws$huc12[1]) else NA_character_
  crs <- sf::st_crs(ws)
  ws_geom <- sf::st_union(sf::st_geometry(ws))
  ws_area <- as.numeric(sf::st_area(ws_geom)) / 1e6
  roads <- read_roads(roads_file, crs)
  st <- if (!is.null(streams_file)) read_streams(streams_file, crs)

  zones <- list(list(zone = "watershed", buffer_m = NA_real_, geom = ws_geom, area = ws_area))
  if (!is.null(st) && nrow(st) > 0) {
    st_ws <- sf::st_intersection(sf::st_geometry(st), ws_geom)
    for (b in sort(unique(buffers_m))) {
      g <- sf::st_intersection(sf::st_union(sf::st_buffer(st_ws, b)), ws_geom)
      zones[[length(zones) + 1]] <- list(zone = "stream buffer", buffer_m = b, geom = g,
                                         area = sum(as.numeric(sf::st_area(g))) / 1e6)
    }
    stream_km <- sum(as.numeric(sf::st_length(st_ws))) / 1000
    sf::st_agr(st) <- "constant"
    st_in <- suppressWarnings(sf::st_intersection(st, ws_geom))
  }

  rows <- list()
  for (src in attr(roads, "sources")) {
    r <- sf::st_geometry(roads[roads$road_source == src, ])
    if (!is.null(st) && nrow(st) > 0) {
      r_in <- roads[roads$road_source == src, ]
      sf::st_agr(r_in) <- "constant"
      r_in <- suppressWarnings(sf::st_intersection(r_in, ws_geom))
      n_cross <- nrow(crossing_points(r_in, st_in))
    }
    for (z in zones) {
      len <- if (length(r) == 0) 0 else
        sum(as.numeric(sf::st_length(sf::st_intersection(r, z$geom)))) / 1000
      whole <- z$zone == "watershed" && !is.null(st) && nrow(st) > 0
      rows[[length(rows) + 1]] <- data.frame(
        huc12 = huc, road_source = src, zone = z$zone, buffer_m = z$buffer_m,
        zone_area_km2 = round(z$area, 4), road_length_km = round(len, 3),
        road_density_km_km2 = if (z$area > 0) round(len / z$area, 3) else NA_real_,
        stream_length_km = if (whole) round(stream_km, 3) else NA_real_,
        n_crossings = if (whole) n_cross else NA_integer_,
        crossings_per_stream_km = if (whole && stream_km > 0) round(n_cross / stream_km, 3)
                                  else NA_real_,
        stringsAsFactors = FALSE)
    }
  }
  out <- do.call(rbind, rows)
  if (is.null(out_file)) out_file <- default_table_path("road_density", huc)
  dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(out, out_file, row.names = FALSE, na = "")
  out_file
}

# 4_product/data/<name>_<HUC>.csv, or <name>.csv without a code.
default_table_path <- function(name, huc) {
  file.path("4_product/data", paste0(name, if (!is.na(huc)) paste0("_", huc), ".csv"))
}

# Road lines from one or more files, with road_source, road_id, and road_name.
read_roads <- function(roads_file, crs) {
  src <- names(roads_file)
  if (is.null(src)) src <- rep("", length(roads_file))
  auto <- sub("_([0-9]{12}|[0-9]{10}|[0-9]{8})$", "",
              tools::file_path_sans_ext(basename(roads_file)))
  src[src == ""] <- auto[src == ""]
  parts <- lapply(seq_along(roads_file), function(i) {
    r <- sf::st_read(roads_file[i], quiet = TRUE)
    if (isTRUE(sf::st_is_longlat(r)) && isTRUE(sf::st_is_longlat(crs))) {
      stop("Roads and streams must be projected in meters; use the harmonized layers.",
           call. = FALSE)
    }
    if (sf::st_crs(r) != crs) r <- sf::st_transform(r, crs)
    id <- intersect(c("road_id", "route_id"), names(r))
    d <- data.frame(road_source = rep(src[i], nrow(r)),
                    road_id = if (length(id)) as.character(r[[id[1]]]) else
                      rep(NA_character_, nrow(r)),
                    road_name = if ("road_name" %in% names(r)) as.character(r$road_name) else
                      rep(NA_character_, nrow(r)),
                    stringsAsFactors = FALSE)
    sf::st_sf(d, geometry = sf::st_geometry(r))
  })
  # rbind() on an empty layer warns about its empty bounding box, so leave
  # empty layers out (they stay in the list of sources)
  full <- parts[vapply(parts, nrow, integer(1)) > 0]
  out <- if (length(full) == 0) parts[[1]] else do.call(rbind, full)
  out <- out[sf::st_geometry_type(out) %in% c("LINESTRING", "MULTILINESTRING"), ]
  attr(out, "sources") <- unique(src)   # every layer, including empty ones
  out
}

stream_columns <- c("nhdplus_id", "stream_name", "stream_order", "feature_code",
                    "drainage_area_km2")

read_streams <- function(streams_file, crs = NULL) {
  st <- sf::st_read(streams_file, quiet = TRUE)
  if (is.null(crs) && isTRUE(sf::st_is_longlat(st))) {
    stop("Streams must be projected in meters; use the harmonized streams.", call. = FALSE)
  }
  if (!is.null(crs) && sf::st_crs(st) != crs) st <- sf::st_transform(st, crs)
  keep <- intersect(stream_columns, names(st))
  sf::st_sf(sf::st_drop_geometry(st)[keep], geometry = sf::st_geometry(st))
}

# One point per road-stream crossing, with both sets of attributes.
crossing_points <- function(roads, st) {
  empty <- sf::st_sf(crossing_id = integer(0), road_source = character(0),
                     road_id = character(0), road_name = character(0),
                     crossing_type = character(0), x = numeric(0), y = numeric(0),
                     geometry = sf::st_sfc(crs = sf::st_crs(st)))
  if (nrow(roads) == 0 || nrow(st) == 0) return(empty)
  sf::st_agr(roads) <- "constant"; sf::st_agr(st) <- "constant"
  hit <- suppressWarnings(sf::st_intersection(roads, st))
  if (nrow(hit) == 0) return(empty)
  if (any(sf::st_geometry_type(hit) == "GEOMETRYCOLLECTION")) {
    gc <- sf::st_geometry_type(hit) == "GEOMETRYCOLLECTION"
    hit <- rbind(hit[!gc, ],
                 suppressWarnings(sf::st_collection_extract(hit[gc, ], "POINT")),
                 suppressWarnings(sf::st_collection_extract(hit[gc, ], "LINESTRING")))
  }
  type <- as.character(sf::st_geometry_type(hit))
  is_pt <- type %in% c("POINT", "MULTIPOINT")
  pts <- if (any(is_pt)) suppressWarnings(sf::st_cast(sf::st_cast(hit[is_pt, ], "MULTIPOINT"),
                                                     "POINT"))
  if (!is.null(pts)) pts$crossing_type <- rep("cross", nrow(pts))
  ovl <- if (any(!is_pt)) {
    l <- suppressWarnings(sf::st_cast(sf::st_cast(hit[!is_pt, ], "MULTILINESTRING"),
                                      "LINESTRING"))
    sf::st_geometry(l) <- sf::st_cast(sf::st_line_sample(sf::st_geometry(l), sample = 0.5),
                                      "POINT")
    l$crossing_type <- rep("overlap", nrow(l))
    l
  }
  out <- rbind(pts, ovl)
  xy <- sf::st_coordinates(out)
  out$x <- round(xy[, 1], 2); out$y <- round(xy[, 2], 2)
  # A crossing at a vertex shared by two road or stream segments is found twice
  key <- paste(out$road_source, round(out$x, 1), round(out$y, 1))
  out <- out[!duplicated(key), ]
  if ("feature_code" %in% names(out)) {
    out$stream_flow <- c(`46006` = "perennial", `46003` = "intermittent",
                         `46007` = "ephemeral", `55800` = "artificial path")[
                           as.character(out$feature_code)]
    names(out$stream_flow) <- NULL
  }
  out <- out[order(out$road_source, out$x, out$y), ]
  out$crossing_id <- seq_len(nrow(out))
  front <- c("crossing_id", "road_source", "road_id", "road_name",
             intersect(c(stream_columns, "stream_flow"), names(out)),
             "crossing_type", "x", "y")
  out[, c(front, setdiff(names(out), c(front, attr(out, "sf_column"))))]
}
