#' Summarize rasters by watershed, stream buffer, or zone
#'
#' Summarizes one or more rasters over the watershed, over bands along its
#' streams, and over the zones of any polygon layer (land manager or owner
#' from [get_ownership()], geology units, fire perimeters, or your own),
#' each clipped to the watershed.
#'
#' Continuous rasters (elevation, slope, wetness index, connectivity) get the
#' mean, standard deviation, minimum, quartiles, and maximum. Categorical
#' rasters (land cover, burn severity, or any raster with class labels) get
#' the area and percent of each class instead; a raster counts as
#' categorical when it has class labels, or when `categorical = TRUE`.
#'
#' A cell belongs to a zone when its center is inside it. Zones may overlap
#' (a 100 m stream buffer contains the 30 m one, and fire perimeters can
#' overlap), and each is summarized on its own. `pct_with_data` is the share
#' of a zone's cells with a value, so a raster that does not cover the whole
#' zone, or is masked to part of it, shows up.
#'
#' @param raster_file Path(s) to rasters. Each band is summarized; its name
#'   becomes `variable`.
#' @param watershed_file Path to the watershed boundary.
#' @param zones_file Optional path to polygons to summarize by, such as the
#'   harmonized `ownership_*.gpkg`.
#' @param zone_field Column of `zones_file` naming each zone (such as
#'   `"manager_name"` or `"manager_type"` for ownership). Polygons with the
#'   same value are combined. Without it, each polygon is its own zone.
#' @param streams_file Optional path to the stream lines, for stream buffer
#'   zones.
#' @param buffers_m Distances from streams, in meters, for the buffer zones.
#' @param categorical `NULL` to decide from class labels, or `TRUE`/`FALSE`
#'   to treat every raster that way.
#' @param out_file Path of the CSV to write. By default
#'   `4_product/data/zonal_summary_<HUC>.csv`, which [compare_watersheds()]
#'   finds.
#'
#' @return The path of `out_file`, a table with one row per variable and zone
#'   (and class, for categorical rasters): `huc12`, `variable`, `zone_type`
#'   (`"watershed"`, `"stream buffer"`, or the name of `zone_field`), `zone`,
#'   `buffer_m`, `zone_area_km2`, `pct_with_data`, then for continuous rasters
#'   `mean`, `sd`, `min`, `p25`, `median`, `p75`, `max`, and for categorical
#'   ones `class`, `class_label`, `class_area_km2`, and `class_percent`
#'   (percent of the zone's cells with data). Empty cells are missing
#'   values. Read it with `read.csv(file, colClasses = c(huc12 = "character",
#'   class = "character"), na.strings = c("", "NA"))` to keep codes that start
#'   with 0 as text and the empty cells as `NA`.
#' @export
#' @examples
#' \dontrun{
#' zonal_summary(c(twi_file, slope_file, landcover_file), ws_final,
#'               zones_file = ownership_final, zone_field = "manager_type",
#'               streams_file = streams_final, buffers_m = c(30, 100),
#'               out_file = "4_product/data/zonal_summary_100301030801.csv")
#' }
zonal_summary <- function(raster_file, watershed_file, zones_file = NULL, zone_field = NULL,
                          streams_file = NULL, buffers_m = NULL, categorical = NULL,
                          out_file = NULL) {
  missing <- is.na(raster_file) | !file.exists(ifelse(is.na(raster_file), "", raster_file))
  if (length(raster_file) == 0 || any(missing)) {
    stop("Raster file(s) not found: ",
         paste(ifelse(is.na(raster_file[missing]), "NA", raster_file[missing]), collapse = ", "),
         if (any(is.na(raster_file))) ". An NA usually means a list.files() search found nothing.",
         call. = FALSE)
  }
  if (!is.null(buffers_m) && is.null(streams_file)) {
    stop("`buffers_m` needs `streams_file`.", call. = FALSE)
  }
  ws <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- if ("huc12" %in% names(ws)) as.character(ws$huc12[1]) else NA_character_
  r1 <- terra::rast(raster_file[1])
  crs <- sf::st_crs(terra::crs(r1))
  ws_geom <- sf::st_transform(sf::st_union(sf::st_geometry(ws)), crs)
  zones <- summary_zones(ws_geom, crs, zones_file, zone_field, streams_file, buffers_m)

  rows <- list()
  for (f in raster_file) {
    r <- terra::rast(f)
    if (sf::st_crs(terra::crs(r)) != crs) {
      stop(basename(f), " is not in the same coordinate system as ", basename(raster_file[1]),
           "; harmonize the rasters to one grid first.", call. = FALSE)
    }
    for (b in seq_len(terra::nlyr(r))) {
      band <- r[[b]]
      is_cat <- if (is.null(categorical)) has_classes(band) else isTRUE(categorical)
      for (z in zones) {
        rows[[length(rows) + 1]] <- summarize_zone(band, z, is_cat, huc)
      }
    }
  }
  out <- do.call(rbind, rows)
  if (is.null(out_file)) out_file <- default_table_path("zonal_summary", huc)
  dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(out, out_file, row.names = FALSE, na = "")
  out_file
}

# The watershed, then stream buffers, then the zones of a polygon layer, each
# as list(zone_type, zone, buffer_m, geom), clipped to the watershed.
summary_zones <- function(ws_geom, crs, zones_file, zone_field, streams_file, buffers_m) {
  zones <- list(list(zone_type = "watershed", zone = "watershed", buffer_m = NA_real_,
                     geom = ws_geom))
  if (!is.null(streams_file) && length(buffers_m) > 0) {
    st <- sf::st_transform(sf::st_read(streams_file, quiet = TRUE), crs)
    st <- sf::st_intersection(sf::st_geometry(st), ws_geom)
    for (b in sort(unique(buffers_m))) {
      g <- sf::st_intersection(sf::st_union(sf::st_buffer(st, b)), ws_geom)
      zones[[length(zones) + 1]] <- list(zone_type = "stream buffer",
                                         zone = paste0("within ", b, " m of a stream"),
                                         buffer_m = b, geom = g)
    }
  }
  if (!is.null(zones_file)) {
    zp <- sf::st_transform(sf::st_read(zones_file, quiet = TRUE), crs)
    if (!is.null(zone_field) && !zone_field %in% names(zp)) {
      stop("`zone_field` \"", zone_field, "\" is not a column of ", basename(zones_file),
           ". Columns: ", paste(setdiff(names(zp), attr(zp, "sf_column")), collapse = ", "),
           call. = FALSE)
    }
    key <- if (is.null(zone_field)) as.character(seq_len(nrow(zp))) else {
      k <- as.character(zp[[zone_field]]); k[is.na(k) | k == ""] <- "(none)"; k
    }
    type <- if (is.null(zone_field)) "polygon" else zone_field
    for (k in unique(key)) {
      g <- sf::st_union(sf::st_make_valid(sf::st_geometry(zp)[key == k]))
      g <- suppressWarnings(sf::st_intersection(g, ws_geom))
      if (length(g) == 0 || all(sf::st_is_empty(g))) next
      zones[[length(zones) + 1]] <- list(zone_type = type, zone = k, buffer_m = NA_real_,
                                         geom = g)
    }
  }
  zones
}

has_classes <- function(r) {
  lv <- terra::levels(r)[[1]]
  is.data.frame(lv) && nrow(lv) > 0
}

summarize_zone <- function(band, z, is_cat, huc) {
  v <- terra::vect(sf::st_sf(id = 1, geometry = sf::st_sfc(z$geom)))
  cr <- terra::crop(band, v, snap = "out")
  inside <- terra::rasterize(v, cr, field = 1, background = NA)
  vals <- terra::values(cr, mat = FALSE)[!is.na(terra::values(inside, mat = FALSE))]
  cell_km2 <- prod(terra::res(band)) / 1e6
  n_zone <- length(vals)
  ok <- !is.na(vals)
  base <- data.frame(huc12 = huc, variable = names(band), zone_type = z$zone_type,
                     zone = z$zone, buffer_m = z$buffer_m,
                     zone_area_km2 = round(n_zone * cell_km2, 4),
                     pct_with_data = if (n_zone > 0) round(100 * sum(ok) / n_zone, 2) else NA_real_,
                     stringsAsFactors = FALSE)
  stat_na <- data.frame(mean = NA_real_, sd = NA_real_, min = NA_real_, p25 = NA_real_,
                        median = NA_real_, p75 = NA_real_, max = NA_real_)
  class_na <- data.frame(class = NA_character_, class_label = NA_character_,
                         class_area_km2 = NA_real_, class_percent = NA_real_,
                         stringsAsFactors = FALSE)
  x <- vals[ok]
  if (!is_cat) {
    st <- if (length(x) == 0) stat_na else {
      q <- stats::quantile(x, c(0, 0.25, 0.5, 0.75, 1), names = FALSE)
      data.frame(mean = mean(x), sd = if (length(x) > 1) stats::sd(x) else NA_real_,
                 min = q[1], p25 = q[2], median = q[3], p75 = q[4], max = q[5])
    }
    return(cbind(base, signif_df(st), class_na))
  }
  if (length(x) == 0) return(cbind(base, stat_na, class_na))
  # Category codes: values() returns codes for factor rasters
  tab <- table(x)
  codes <- names(tab)
  lv <- terra::levels(band)[[1]]
  lab <- if (is.data.frame(lv) && nrow(lv) > 0) {
    as.character(lv[[2]])[match(codes, as.character(lv[[1]]))]
  } else rep(NA_character_, length(codes))
  cls <- data.frame(class = codes, class_label = lab,
                    class_area_km2 = round(as.numeric(tab) * cell_km2, 4),
                    class_percent = round(100 * as.numeric(tab) / sum(tab), 2),
                    stringsAsFactors = FALSE)
  cls <- cls[order(-cls$class_area_km2), , drop = FALSE]
  cbind(base[rep(1, nrow(cls)), , drop = FALSE], stat_na[rep(1, nrow(cls)), , drop = FALSE],
        cls, row.names = NULL)
}

signif_df <- function(d) { d[] <- lapply(d, signif, digits = 6); d }
