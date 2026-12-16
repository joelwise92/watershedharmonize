#' Map a watershed and its layers
#'
#' Draws one map of a watershed: elevation over a hillshade, with the
#' boundary, streams, and roads on top, plus a scale bar and north arrow.
#' Every layer except the boundary is optional, so the map works at any
#' stage of a project. It is meant as a quick check that the layers line up,
#' and as a figure for a talk or report.
#'
#' Streams are drawn thicker as their Strahler order increases when they have
#' a `stream_order` column (as harmonized streams do). Layers are reprojected
#' to the boundary's coordinate system after it is converted to `crs`.
#'
#' @param watershed_file Path to the watershed boundary.
#' @param dem_file Optional path to an elevation raster, such as the result
#'   of [harmonize_dem()].
#' @param streams_file,roads_file Optional paths to stream and road lines,
#'   such as the results of [harmonize_streams()] and [harmonize_roads()],
#'   before or after [harmonize_attributes()]. `roads_file` can hold several
#'   paths (for example Forest Service, Census, and BLM roads); all are drawn
#'   as roads.
#' @param gauges_file Optional path to gauge points, such as the result of
#'   [harmonize_gauges()]; drawn as yellow triangles. Gauges outside the map
#'   area (found with a search buffer) are not shown.
#' @param crs EPSG code of the coordinate system to draw in.
#' @param main Title. By default the watershed name and HUC12, when the
#'   boundary has them.
#' @param out_file Optional path of a PNG to save the map to, instead of
#'   drawing it in the plot window.
#' @param width,height,res Size of the PNG in inches, and its resolution in
#'   pixels per inch.
#'
#' @return `out_file` if given, otherwise `NULL`, invisibly.
#'
#' @export
#' @examples
#' \dontrun{
#' plot_watershed(ws_final, dem_file = dem_final, streams_file = streams_final,
#'                roads_file = roads_final)
#' plot_watershed(ws_final, dem_file = dem_final, out_file = "watershed_map.png")
#' }
plot_watershed <- function(watershed_file, dem_file = NULL, streams_file = NULL,
                           roads_file = NULL, gauges_file = NULL, crs = 5070, main = NULL,
                           out_file = NULL, width = 8, height = 8, res = 200) {
  ws <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), crs)
  if (is.null(main)) main <- map_title(ws)

  if (!is.null(out_file)) {
    dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
    grDevices::png(out_file, width = width, height = height, units = "in", res = res)
    on.exit(grDevices::dev.off(), add = TRUE)
  }

  ws_v <- terra::vect(ws)
  # Map area: the watershed plus a 4% margin, so the boundary is not on the edge
  e <- terra::ext(ws_v)
  e <- terra::extend(e, 0.04 * max(terra::xmax(e) - terra::xmin(e), terra::ymax(e) - terra::ymin(e)))
  if (!is.null(dem_file)) {
    dem <- terra::rast(dem_file)
    if (!terra::same.crs(dem, ws_v)) dem <- terra::project(dem, paste0("EPSG:", crs))
    dem <- terra::crop(dem, e)
    hill <- terra::shade(terra::terrain(dem, "slope", unit = "radians"),
                         terra::terrain(dem, "aspect", unit = "radians"),
                         angle = 40, direction = 315)
    # A layer with a single value (flat ground) needs an explicit range to plot
    spread <- function(r) {
      mm <- as.numeric(terra::minmax(r, compute = TRUE))
      if (any(!is.finite(mm))) return(NULL)
      if (diff(mm) < 1e-6) mm + c(-1, 1) else mm
    }
    terra::plot(dem, col = grDevices::hcl.colors(100, "Terrain 2"), main = main, ext = e,
                axes = FALSE, mar = c(1.5, 1, 2.5, 5), range = spread(dem),
                plg = list(title = "Elevation (m)"))
    # No relief (all one value, give or take rounding) means nothing to shade
    hill_mm <- as.numeric(terra::minmax(hill, compute = TRUE))
    hill_range <- if (all(is.finite(hill_mm)) && diff(hill_mm) > 1e-6) hill_mm else NULL
    if (!is.null(hill_range)) {
      terra::plot(hill, col = grDevices::grey(0:100 / 100, alpha = 0.35), legend = FALSE,
                  axes = FALSE, add = TRUE, range = hill_range)
    }
  } else {
    terra::plot(ws_v, col = "grey97", border = NA, main = main, axes = FALSE, ext = e,
                mar = c(1.5, 1, 2.5, 1))
  }

  key <- list(label = "Watershed boundary", col = "black", lwd = 2, lty = 1)
  if (length(roads_file) > 0) {
    for (rf in roads_file) {
      roads <- sf::st_transform(sf::st_read(rf, quiet = TRUE), crs)
      if (nrow(roads) > 0) {
        terra::lines(terra::vect(roads), col = "#7a4a1e", lwd = 1.2, lty = 2)
      }
    }
    key <- add_key(key, "Roads", "#7a4a1e", 1.2, 2)
  }
  if (!is.null(streams_file)) {
    streams <- sf::st_transform(sf::st_read(streams_file, quiet = TRUE), crs)
    if (nrow(streams) > 0) {
      terra::lines(terra::vect(streams), col = "#1f5fa8", lwd = stream_widths(streams))
    }
    key <- add_key(key, "Streams", "#1f5fa8", 1.5, 1)
  }
  terra::lines(ws_v, col = "black", lwd = 2)
  if (!is.null(gauges_file)) {
    g <- sf::st_transform(sf::st_read(gauges_file, quiet = TRUE), crs)
    if (nrow(g) > 0) {
      terra::points(terra::vect(g), pch = 24, bg = "#f2c14e", col = "black", cex = 1.3)
    }
    key$label <- c(key$label, "USGS gauge"); key$col <- c(key$col, "black")
    key$lwd <- c(key$lwd, NA); key$lty <- c(key$lty, NA); key$pch <- c(rep(NA, length(key$label) - 1), 24)
  }

  # terra limits drawing to the map area; lift that limit so the legend's
  # sample lines are not cut off in some plot windows (such as RStudio's)
  old_par <- graphics::par(xpd = NA)
  on.exit(graphics::par(old_par), add = TRUE)
  usr <- graphics::par("usr")
  graphics::clip(usr[1], usr[2], usr[3], usr[4])

  # Anchor the legend, scale bar, and north arrow to the map area itself,
  # not the plot window, which may be wider or taller than the map
  x0 <- terra::xmin(e); x1 <- terra::xmax(e); y0 <- terra::ymin(e); y1 <- terra::ymax(e)
  pad <- 0.02 * max(x1 - x0, y1 - y0)
  graphics::legend(x0 + pad, y0 + pad, xjust = 0, yjust = 0, legend = key$label, col = key$col, lwd = key$lwd,
                   lty = key$lty, pch = key$pch, pt.bg = "#f2c14e", pt.cex = 1.2,
                   bg = grDevices::adjustcolor("white", 0.8),
                   box.col = NA, cex = 0.85, seg.len = 2.5, xpd = NA)
  km <- nice_km((x1 - x0) / 4000)
  terra::sbar(km * 1000, xy = c(x1 - pad - km * 1000, y0 + 2 * pad), type = "bar", divs = 2,
              labels = c("0", "", paste(km, "km")), cex = 0.8)
  terra::north(xy = c(x1 - 2 * pad, y1 - 3 * pad), type = 2, cex = 0.8)
  invisible(out_file)
}

# "Upper Tenderfoot Creek (HUC12 100301030801)", or whatever parts exist.
map_title <- function(ws) {
  name <- first_column(ws, c("watershed_name", "name"))
  huc  <- first_column(ws, c("huc12"))
  if (!is.na(name) && !is.na(huc)) paste0(name, " (HUC12 ", huc, ")")
  else if (!is.na(huc)) paste("HUC12", huc)
  else if (!is.na(name)) name
  else ""
}

# Line widths from Strahler order (1 -> 1.2, 2 -> 1.8, ...), or one width.
stream_widths <- function(streams) {
  ord <- suppressWarnings(as.numeric(streams[["stream_order"]]))
  if (length(ord) == 0 || all(is.na(ord))) return(1)
  ord[is.na(ord) | ord < 1] <- 1
  0.6 + 0.6 * pmin(ord, 7)
}

add_key <- function(key, label, col, lwd, lty) {
  list(label = c(key$label, label), col = c(key$col, col),
       lwd = c(key$lwd, lwd), lty = c(key$lty, lty))
}

# A round scale-bar length near x km: 1, 2, or 5 times a power of ten.
nice_km <- function(x) {
  if (!is.finite(x) || x <= 0) return(1)
  p <- 10^floor(log10(x))
  m <- x / p
  p * (if (m < 1.5) 1 else if (m < 3.5) 2 else 5)
}
