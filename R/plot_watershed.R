#' Map a watershed and its layers
#'
#' Draws one map of a watershed: elevation (or any other raster) over a
#' hillshade, with geology, wetlands and waterbodies, fire perimeters, roads,
#' streams, the boundary, and gauges, dams, and SNOTEL stations on top, plus a
#' legend of what was drawn, a scale bar, and a north arrow.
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
#' @param background Optional path to a raster drawn in place of the
#'   elevation colors (still under the hillshade when `dem_file` is given),
#'   such as land cover, fire severity, connectivity, or soil erodibility.
#'   Rasters with class names (from the `harmonize_*()` functions) get a
#'   legend of the classes; other rasters get a color bar.
#' @param background_title Legend title for `background`. By default it is
#'   made from the file name for the package's own rasters (such as "Land
#'   cover 2024" or "Burn severity 2021"), otherwise the raster's layer name.
#' @param geology_file Optional path to geologic units ([harmonize_geology()]),
#'   shaded by generalized lithology.
#' @param wetlands_file,waterbodies_file Optional paths to NWI wetlands
#'   ([harmonize_wetlands()]) and NHD waterbodies ([harmonize_waterbodies()]),
#'   drawn light blue-green and blue.
#' @param fires_file Optional path to fire perimeters ([harmonize_fires()]),
#'   drawn as red outlines labeled with fire name and year.
#' @param dams_file,snotel_file Optional paths to dams ([harmonize_dams()])
#'   and SNOTEL stations ([harmonize_snotel()], the `snotel_stations` file);
#'   drawn as dark squares and blue stars. Points outside the map area are not
#'   shown.
#' @param palette Optional colors for `background`, or for the elevation
#'   when there is no background. Either the name of an [grDevices::hcl.colors()]
#'   palette (such as `"YlOrRd"`, `"Blues"`, `"Viridis"`; see
#'   [grDevices::hcl.pals()]) or a vector of colors (such as
#'   `c("white", "darkred")`). For a raster with classes, a vector named by
#'   class name or code (such as `c("High" = "black")`) changes just those
#'   classes; an unnamed vector or a palette name recolors all of them in
#'   order. `NULL` (the default) keeps the standard colors.
#' @param rev_palette If `TRUE`, run the colors of a continuous raster the
#'   other way. Most [grDevices::hcl.colors()] palettes run dark to light, so
#'   for `"YlOrRd"` with low values yellow and high values red, use
#'   `rev_palette = TRUE`.
#' @param zlim Optional `c(low, high)` limits for the colors of a continuous
#'   raster. Values outside are drawn in the end colors, and the legend title
#'   says so. Useful for skewed values such as soil loss, where a few cells
#'   would otherwise stretch the scale: for example the 95th percentile,
#'   `zlim = c(0, quantile(terra::values(terra::rast(f)), 0.95, na.rm = TRUE))`.
#' @param colors Optional named list of colors for the other layers; any
#'   layer not named keeps its default: `boundary`, `streams`, `roads`,
#'   `fires`, `wetlands`, `waterbodies`, `gauges`, `dams`, `snotel`, and
#'   `geology` (a palette name or a vector of colors for its lithologies).
#'   For example, `colors = list(fires = "black", streams = "#08519c")`.
#' @param fire_labels How fires are named. `"map"` (the default) writes each
#'   fire's name and year on the map. `"legend"` gives each fire its own
#'   color and legend entry (such as "Ellis (2021)") and writes nothing on the
#'   map; `colors = list(fires = ...)` then takes a palette name or one color
#'   per fire. `"none"` draws all perimeters in one color, unnamed.
#' @param scale_bar,north_arrow,raster_legend Draw the scale bar, the north
#'   arrow, and the color bar or class list of the elevation or background;
#'   `FALSE` leaves any of them off. (For no title use `main = ""`; for no legend of
#'   layers, `legend_pos = "none"`.)
#' @param legend_pos Where the legend of layers goes. `"right"` (the default)
#'   puts it to the right of the map, beside a color bar or under a list of
#'   classes, with the north arrow and scale bar inside the map in the
#'   corners that cover the least of the watershed. `"below"` puts it under
#'   the map in two columns, with the north arrow and scale bar on a line
#'   under the map (useful for multi-panel figures); it is also used when the
#'   page is too narrow for a legend on the right. `"auto"` puts it inside the
#'   map, in the corner that covers the least of the watershed; a corner name
#'   puts it in that corner. The scale bar and north arrow move to corners the
#'   legend does not use. `"none"` draws no legend.
#' @param crs EPSG code of the coordinate system to draw in.
#' @param main Title. By default the watershed name and HUC12, when the
#'   boundary has them.
#' @param out_file Optional path of a PNG to save the map to, instead of
#'   drawing it in the plot window.
#' @param width,height,res Size of the PNG in inches, and its resolution in
#'   pixels per inch.
#'
#' @return `out_file` if given, otherwise an empty character vector,
#'   invisibly; either way with the legend's entries as attribute `"legend"`.
#'
#' @export
#' @examples
#' \dontrun{
#' plot_watershed(ws_final, dem_file = dem_final, streams_file = streams_final,
#'                roads_file = roads_final)
#' plot_watershed(ws_final, dem_file = dem_final, out_file = "watershed_map.png")
#' # Connectivity with fire perimeters and wetlands
#' plot_watershed(ws_final, dem_file = dem_final, background = ic_final,
#'                fires_file = fires_final, wetlands_file = wetlands_final,
#'                streams_file = streams_final)
#' }
plot_watershed <- function(watershed_file, dem_file = NULL, streams_file = NULL,
                           roads_file = NULL, gauges_file = NULL, background = NULL,
                           background_title = NULL, geology_file = NULL,
                           wetlands_file = NULL, waterbodies_file = NULL, fires_file = NULL,
                           dams_file = NULL, snotel_file = NULL,
                           palette = NULL, rev_palette = FALSE, zlim = NULL, colors = NULL,
                           fire_labels = c("map", "legend", "none"),
                           scale_bar = TRUE, north_arrow = TRUE, raster_legend = TRUE,
                           legend_pos = c("right", "below", "auto", "bottomleft",
                                          "bottomright", "topleft", "topright", "none"),
                           crs = 5070, main = NULL,
                           out_file = NULL, width = 8, height = 8, res = 200) {
  ws <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), crs)
  legend_pos <- match.arg(legend_pos)
  fire_labels <- match.arg(fire_labels)
  fires_set <- !is.null(colors) && "fires" %in% names(colors)
  col_def <- list(boundary = "black", streams = "#1f5fa8", roads = "#7a4a1e", fires = "#c0392b",
                  wetlands = "#7fcdbb", waterbodies = "#3a7bd5", gauges = "#f2c14e",
                  dams = "#3d3d3d", snotel = "#1d4f91", geology = "Set 2")
  if (!is.null(colors)) {
    bad <- setdiff(names(colors), names(col_def))
    if (is.null(names(colors)) || any(names(colors) == "") || length(bad) > 0) {
      stop("`colors` must be a named list using: ", paste(names(col_def), collapse = ", "),
           if (length(bad) > 0) paste0(" (not ", paste(bad, collapse = ", "), ")"), ".",
           call. = FALSE)
    }
    col_def[names(colors)] <- colors
  }
  cl <- col_def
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
  read_map <- function(f) {
    x <- sf::st_transform(sf::st_read(f, quiet = TRUE), crs)
    x[!sf::st_is_empty(x), ]
  }
  in_map <- function(x) {
    xy <- sf::st_coordinates(x)
    x[xy[, 1] >= terra::xmin(e) & xy[, 1] <= terra::xmax(e) &
        xy[, 2] >= terra::ymin(e) & xy[, 2] <= terra::ymax(e), ]
  }
  # Read every layer first, so the space the legend needs is known before
  # the map is drawn
  opt <- function(f, points = FALSE) {
    if (is.null(f)) return(NULL)
    x <- read_map(f)
    if (points) in_map(x) else x
  }
  L <- list(geology = opt(geology_file), wetlands = opt(wetlands_file),
            waterbodies = opt(waterbodies_file), streams = opt(streams_file),
            fires = opt(fires_file), gauges = opt(gauges_file, TRUE),
            dams = opt(dams_file, TRUE), snotel = opt(snotel_file, TRUE),
            roads = lapply(roads_file, read_map))
  has <- function(x) !is.null(x) && nrow(x) > 0
  n_lith <- if (has(L$geology)) {
    length(unique(column_values(L$geology, c("generalized_lithology", "generalize", "unit_name"))))
  } else 0
  fire_names <- if (has(L$fires)) fire_label_text(L$fires) else character(0)
  n_fire_keys <- if (fire_labels == "legend") length(unique(fire_names)) else as.numeric(has(L$fires))
  n_key <- 1 + n_lith + n_fire_keys + sum(vapply(L[c("wetlands", "waterbodies", "streams", "gauges",
                                       "dams", "snotel")], has, logical(1))) +
    any(vapply(L$roads, has, logical(1)))
  key_cols <- if (n_key > 3) 2 else 1
  # Below the map: a line for the scale bar, then the legend
  mar_b <- if (legend_pos == "below") 3.2 + ceiling(n_key / key_cols) * 1.25 else 1.5
  # Width of the legend in text lines, from its longest label
  key_labels <- c("Watershed boundary", "Fire perimeter (MTBS)",
                  if (fire_labels == "legend") fire_names,
                  if (n_lith > 0) column_values(L$geology, c("generalized_lithology", "generalize",
                                                             "unit_name")))
  key_w <- max(nchar(key_labels), na.rm = TRUE) * 0.85 * 0.42 + 3

  # A layer with a single value (flat ground) needs an explicit range to plot
  spread <- function(r) {
    mm <- as.numeric(terra::minmax(r, compute = TRUE))
    if (any(!is.finite(mm))) return(NULL)
    if (diff(mm) < 1e-6) mm + c(-1, 1) else mm
  }
  prep <- function(f) {
    r <- terra::rast(f)[[1]]
    if (!terra::same.crs(r, ws_v)) {
      r <- terra::project(r, paste0("EPSG:", crs), method = if (terra::is.factor(r)) "near" else "bilinear")
    }
    terra::crop(r, e)
  }
  dem <- if (!is.null(dem_file)) prep(dem_file) else NULL
  bg  <- if (!is.null(background)) prep(background) else NULL
  # What sits in the right margin already: a color bar, a list of classes, or nothing
  n_cls <- 0
  raster_key <- if (!is.null(bg) && terra::is.factor(bg)) {
    present <- as.character(terra::unique(bg)[[1]])   # class names present in the map
    n_cls <- length(present)
    cls_w <- max(nchar(present), 5) * 0.8 * 0.55 + 3
    "classes"
  } else if (!is.null(bg) || !is.null(dem)) "bar" else "none"
  if (!isTRUE(raster_legend)) raster_key <- "none"
  right_margin <- function(pos) switch(raster_key,
    bar     = if (pos == "right") 5.5 + key_w else 5,
    classes = if (pos == "right") max(cls_w, key_w) + 1 else cls_w + 1,
    none    = if (pos == "right") key_w + 1 else 1)
  mar_r <- right_margin(legend_pos)
  # On a narrow page the legend goes below the map instead, and no margin
  # may take more than about half the page
  page_lines <- graphics::par("din") / graphics::par("csi")
  if (legend_pos == "right" && mar_r > 0.55 * page_lines[1]) {
    legend_pos <- "below"
    mar_r <- right_margin("below")
    mar_b <- 3.2 + ceiling(n_key / key_cols) * 1.25
  }
  mar_r <- min(mar_r, 0.55 * page_lines[1])
  mar_b <- min(mar_b, 0.45 * page_lines[2])
  if (!is.null(bg)) {
    title <- background_title %||% layer_title(background, names(bg))
    if (is.null(background_title)) title <- wrap_legend_title(title)
    if (terra::is.factor(bg)) {
      bg <- with_class_colors(bg, palette)
      terra::plot(bg, main = "", ext = e, axes = FALSE, mar = c(mar_b, 1, 4.2, mar_r),
                  legend = isTRUE(raster_legend), plg = list(title = title, cex = 0.8))
    } else {
      lim <- limit_colors(bg, zlim, title, spread)
      terra::plot(lim$r, col = ramp(palette, "viridis", rev = rev_palette), main = "", ext = e,
                  axes = FALSE, mar = c(mar_b, 1, 4.2, mar_r), range = lim$range,
                  legend = isTRUE(raster_legend), plg = list(title = lim$title))
    }
  } else if (!is.null(dem)) {
    lim <- limit_colors(dem, zlim, "Elevation (m)", spread)
    terra::plot(lim$r, col = ramp(palette, "Terrain 2", rev = rev_palette), main = "", ext = e,
                axes = FALSE, mar = c(mar_b, 1, 4.2, mar_r), range = lim$range,
                legend = isTRUE(raster_legend), plg = list(title = lim$title))
  } else {
    terra::plot(ws_v, col = "grey97", border = NA, main = "", axes = FALSE, ext = e,
                mar = c(mar_b, 1, 4.2, mar_r))
  }
  if (!is.null(dem)) {
    hill <- terra::shade(terra::terrain(dem, "slope", unit = "radians"),
                         terra::terrain(dem, "aspect", unit = "radians"),
                         angle = 40, direction = 315)
    # No relief (all one value, give or take rounding) means nothing to shade
    hill_mm <- as.numeric(terra::minmax(hill, compute = TRUE))
    if (all(is.finite(hill_mm)) && diff(hill_mm) > 1e-6) {
      terra::plot(hill, col = grDevices::grey(0:100 / 100, alpha = 0.35), legend = FALSE,
                  axes = FALSE, add = TRUE, range = hill_mm)
    }
  }

  key <- new_key()
  if (has(L$geology)) {
    geo <- L$geology
    {
      grp <- column_values(geo, c("generalized_lithology", "generalize", "unit_name"))
      grp[is.na(grp)] <- "Unknown"
      lev <- sort(unique(grp))
      pal <- if (is_hcl_name(cl$geology)) {
        grDevices::hcl.colors(max(length(lev), 2), cl$geology)[seq_along(lev)]
      } else rep_len(cl$geology, length(lev))
      fill <- grDevices::adjustcolor(pal[match(grp, lev)], 0.45)
      terra::polys(terra::vect(geo), col = fill, border = grDevices::grey(0.3, 0.6), lwd = 0.5)
      for (i in seq_along(lev)) {
        key <- add_key(key, lev[i], fill = grDevices::adjustcolor(pal[i], 0.45))
      }
    }
  }
  if (has(L$wetlands)) {
    wet <- L$wetlands
    {
      wet_fill <- grDevices::adjustcolor(cl$wetlands, 0.7)
      terra::polys(terra::vect(wet), col = wet_fill, border = darker(cl$wetlands), lwd = 0.4)
      key <- add_key(key, "Wetlands (NWI)", fill = wet_fill)
    }
  }
  if (has(L$waterbodies)) {
    wb <- L$waterbodies
    {
      terra::polys(terra::vect(wb), col = cl$waterbodies, border = darker(cl$waterbodies), lwd = 0.5)
      key <- add_key(key, "Lakes and ponds", fill = cl$waterbodies)
    }
  }
  if (length(roads_file) > 0) {
    drawn <- FALSE
    for (roads in L$roads) {
      if (nrow(roads) > 0) {
        terra::lines(terra::vect(roads), col = cl$roads, lwd = 1.2, lty = 2)
        drawn <- TRUE
      }
    }
    if (drawn) key <- add_key(key, "Roads", col = cl$roads, lwd = 1.2, lty = 2)
  }
  if (has(L$streams)) {
    streams <- L$streams
    {
      terra::lines(terra::vect(streams), col = cl$streams, lwd = stream_widths(streams))
      key <- add_key(key, "Streams", col = cl$streams, lwd = 1.5, lty = 1)
    }
  }
  if (has(L$fires)) {
    fires <- L$fires
    if (fire_labels == "legend") {
      # One color and one legend entry per fire
      nm <- fire_label_text(fires)
      lev <- unique(nm[order(column_values(fires, c("fire_year", "year")), nm)])
      fire_cols <- if (!fires_set) {
        # Reds, oranges, and purples stand out on terrain, IC, and land cover
        rep_len(c("#c0392b", "#e67e22", "#8e44ad", "#7f1d1d", "#f1c40f", "#d35400", "#5b2c6f"),
                length(lev))
      } else if (is_hcl_name(cl$fires)) {
        grDevices::hcl.colors(max(length(lev), 3), cl$fires)[seq_along(lev)]
      } else rep_len(cl$fires, length(lev))
      terra::polys(terra::vect(fires), border = fire_cols[match(nm, lev)], lwd = 2, col = NA)
      for (i in seq_along(lev)) key <- add_key(key, lev[i], col = fire_cols[i], lwd = 2.5, lty = 1)
    } else {
      fire_col <- if (is_hcl_name(cl$fires)) grDevices::hcl.colors(3, cl$fires)[1] else cl$fires[1]
      terra::polys(terra::vect(fires), border = fire_col, lwd = 2, col = NA)
      if (fire_labels == "map") {
        at <- sf::st_coordinates(suppressWarnings(sf::st_point_on_surface(sf::st_geometry(fires))))
        graphics::text(at[, 1], at[, 2], toupper(fire_label_text(fires, upper = TRUE)),
                       col = darker(fire_col), cex = 0.7, font = 2)
      }
      key <- add_key(key, "Fire perimeter (MTBS)", col = fire_col, lwd = 2.5, lty = 1)
    }
  }
  terra::lines(ws_v, col = cl$boundary, lwd = 2)
  key <- add_key(key, "Watershed boundary", col = cl$boundary, lwd = 2, lty = 1, first = TRUE)

  points_layer <- function(pts, label, pch, bg, col, cex, lwd = 1) {
    if (!has(pts)) return(key)
    terra::points(terra::vect(pts), pch = pch, bg = bg, col = col, cex = cex, lwd = lwd)
    add_key(key, label, col = col, pch = pch, pt.bg = bg)
  }
  key <- points_layer(L$gauges, "USGS gauge", 24, cl$gauges, "black", 1.3)
  key <- points_layer(L$dams, "Dam (NID)", 22, cl$dams, "black", 1.2)
  key <- points_layer(L$snotel, "SNOTEL station", 8, NA, cl$snotel, 1.4, lwd = 2)

  # terra limits drawing to the map area; lift that limit so the legend's
  # sample lines are not cut off in some plot windows (such as RStudio's)
  old_par <- graphics::par(xpd = NA)
  on.exit(graphics::par(old_par), add = TRUE)
  # Allow drawing anywhere on the page (the legend can sit below the map)
  dev_x <- graphics::grconvertX(c(0, 1), "ndc", "user")
  dev_y <- graphics::grconvertY(c(0, 1), "ndc", "user")
  graphics::clip(dev_x[1], dev_x[2], dev_y[1], dev_y[2])

  # Anchor the legend, scale bar, and north arrow to the map area itself,
  # not the plot window, which may be wider or taller than the map
  x0 <- terra::xmin(e); x1 <- terra::xmax(e); y0 <- terra::ymin(e); y1 <- terra::ymax(e)
  pad <- 0.02 * max(x1 - x0, y1 - y0)
  has_fill <- !is.na(key$fill)
  # Height of one text line in map units
  line_h <- diff(graphics::grconvertY(c(0, graphics::par("csi")), "inches", "user"))
  draw_legend <- function(x, y, xj, yj, plot = TRUE, ncol = 1, cex = 0.85) {
    args <- list(x, y, xjust = xj, yjust = yj, legend = key$label, col = key$col, ncol = ncol,
                 lwd = key$lwd, lty = key$lty, pch = key$pch, pt.bg = key$pt.bg, pt.cex = 1.2,
                 bg = grDevices::adjustcolor("white", 0.8),
                 box.col = NA, cex = cex, seg.len = 2.5, xpd = NA, plot = plot)
    # Boxes only when some entry is a filled area (passing fill at all draws them)
    if (any(has_fill)) {
      args$fill <- key$fill
      args$border <- ifelse(has_fill, "grey30", NA)
    }
    do.call(graphics::legend, args)
  }
  corners <- list(bottomleft  = c(x0 + pad, y0 + pad, 0, 0),
                  bottomright = c(x1 - pad, y0 + pad, 1, 0),
                  topleft     = c(x0 + pad, y1 - pad, 0, 1),
                  topright    = c(x1 - pad, y1 - pad, 1, 1))
  used <- "none"
  line_w <- diff(graphics::grconvertX(c(0, graphics::par("csi")), "inches", "user"))
  if (legend_pos == "right" && length(key$label) > 0) {
    used <- "right"
    # Beside the color bar (which sits just right of the map), or under the
    # list of classes
    lx <- switch(raster_key, bar = x1 + 5.2 * line_w, x1 + 0.3 * line_w)
    ly <- if (raster_key == "classes") y1 - ((n_cls + 1) * 0.7 + 1.2) * line_h else y1
    draw_legend(lx, ly, 0, 1)
  } else if (legend_pos == "below" && length(key$label) > 0) {
    used <- "below"
    # Fit the legend across the page: start at the map's left edge, move left
    # if it would run off the right, then shrink the text, then use one column
    page_w <- diff(dev_x) - 2 * pad
    fit <- NULL
    for (try_cols in unique(c(key_cols, 1))) for (try_cex in c(0.85, 0.75, 0.65)) {
      w <- draw_legend(x0, 0, 0, 1, plot = FALSE, ncol = try_cols, cex = try_cex)$rect$w
      if (is.null(fit) && w <= page_w) fit <- list(cols = try_cols, cex = try_cex, w = w)
    }
    if (is.null(fit)) fit <- list(cols = 1, cex = 0.65, w = page_w)
    lx <- max(dev_x[1] + pad, min(x0, dev_x[2] - pad - fit$w))
    draw_legend(lx, y0 - 2.6 * line_h, 0, 1, ncol = fit$cols, cex = fit$cex)
  } else if (legend_pos != "none" && length(key$label) > 0) {
    size <- draw_legend(x0, y0, 0, 0, plot = FALSE)$rect
    used <- if (legend_pos == "auto") {
      cover <- vapply(corners, function(cn) {
        bx <- cn[1] - cn[3] * size$w; by <- cn[2] - cn[4] * size$h
        box <- sf::st_sfc(sf::st_polygon(list(rbind(c(bx, by), c(bx + size$w, by),
                                                    c(bx + size$w, by + size$h),
                                                    c(bx, by + size$h), c(bx, by)))), crs = crs)
        sum(as.numeric(sf::st_area(suppressWarnings(sf::st_intersection(box, sf::st_geometry(ws))))))
      }, numeric(1))
      names(corners)[which.min(cover)]
    } else legend_pos
    cn <- corners[[used]]
    draw_legend(cn[1], cn[2], cn[3], cn[4])
  }
  km <- nice_km((x1 - x0) / 3000)
  draw_sbar  <- function(...) if (isTRUE(scale_bar)) terra::sbar(...)
  draw_north <- function(...) if (isTRUE(north_arrow)) terra::north(...)
  # Area of the watershed under a box, to find the emptiest corner
  covered <- function(bx, by, w, h) {
    box <- sf::st_sfc(sf::st_polygon(list(rbind(c(bx, by), c(bx + w, by), c(bx + w, by + h),
                                                c(bx, by + h), c(bx, by)))), crs = crs)
    sum(as.numeric(sf::st_area(suppressWarnings(sf::st_intersection(box, sf::st_geometry(ws))))))
  }
  if (used == "below") {
    # Outside the map, on one line under its right edge: north arrow, then
    # scale bar (clear of the watershed and of a color bar's title)
    draw_sbar(km * 1000, xy = c(x1 - km * 1000, y0 - 0.9 * line_h), type = "bar", divs = 2,
                labels = c("0", "", paste(km, "km")), cex = 0.8)
    draw_north(xy = c(x1 - km * 1000 - 2 * line_h, y0 - 1.1 * line_h), type = 2, cex = 0.6)
  } else if (used %in% c("right", "none")) {
    # Inside the map: scale bar in the bottom corner and north arrow in the
    # top corner that cover the least of the watershed
    sw <- km * 1000 + 2 * pad; sh <- 2.5 * line_h
    sb_left <- covered(x0, y0, sw, sh) <= covered(x1 - sw, y0, sw, sh)
    draw_sbar(km * 1000, xy = c(if (sb_left) x0 + pad else x1 - pad - km * 1000, y0 + pad),
                type = "bar", divs = 2, labels = c("0", "", paste(km, "km")), cex = 0.8)
    aw <- 3 * line_h
    na_left <- covered(x0, y1 - aw, aw, aw) < covered(x1 - aw, y1 - aw, aw, aw)
    draw_north(xy = c(if (na_left) x0 + 1.2 * line_h else x1 - 1.2 * line_h, y1 - 1.8 * line_h),
                 type = 2, cex = 0.7)
  } else {
    sb_x <- if (used == "bottomright") x0 + pad else x1 - pad - km * 1000
    draw_sbar(km * 1000, xy = c(sb_x, y0 + 2 * pad), type = "bar", divs = 2,
                labels = c("0", "", paste(km, "km")), cex = 0.8)
    na_x <- if (used == "topright") x0 + 2 * pad else x1 - 2 * pad
    draw_north(xy = c(na_x, y1 - 3 * pad), type = 2, cex = 0.8)
  }
  # Title above the map's left edge, two lines up so it clears the title of a
  # color bar, and shrunk only if it would run off the page
  if (nzchar(main)) {
    w <- graphics::strwidth(main, units = "user", cex = 1.15, font = 2)
    room <- 0.98 * (dev_x[2] - x0)          # from the map's left edge to the page edge
    graphics::mtext(main, side = 3, line = 2.4, adj = 0, at = x0, font = 2,
                    cex = 1.15 * min(1, room / w))
  }
  invisible(structure(if (is.null(out_file)) character(0) else out_file, legend = key$label))
}

# "Upper Tenderfoot Creek (HUC12 100301030801)", or whatever parts exist.
map_title <- function(ws) {
  name <- first_column(ws, c("watershed_name", "name"))
  huc  <- first_column(ws, c("huc12", "huc10", "huc8"))
  if (!is.na(name) && !is.na(huc)) paste0(name, " (", huc_label(huc), " ", huc, ")")
  else if (!is.na(huc)) paste(huc_label(huc), huc)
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

# The legend: one entry per layer drawn, as a line, a point, or a filled box.
new_key <- function() {
  list(label = character(0), col = character(0), lwd = numeric(0), lty = numeric(0),
       pch = numeric(0), pt.bg = character(0), fill = character(0))
}

add_key <- function(key, label, col = NA, lwd = NA, lty = NA, pch = NA, pt.bg = NA, fill = NA,
                    first = FALSE) {
  entry <- list(label = label, col = col, lwd = lwd, lty = lty, pch = pch, pt.bg = pt.bg,
                fill = fill)
  stats::setNames(lapply(names(key), function(n) {
    if (first) c(entry[[n]], key[[n]]) else c(key[[n]], entry[[n]])
  }), names(key))
}

# The values of the first of these columns that exists (NA if none).
column_values <- function(x, cols) {
  hit <- intersect(cols, names(x))
  if (length(hit) == 0) return(rep(NA_character_, nrow(x)))
  as.character(sf::st_drop_geometry(x)[[hit[1]]])
}

# A raster with classes, with a color table tying each class code to its
# color: its own table if it has one, the standard NLCD colors for land cover
# and MTBS colors for burn severity, otherwise a qualitative palette.
with_class_colors <- function(r, palette = NULL) {
  lv <- terra::levels(r)[[1]]
  ct <- terra::coltab(r)[[1]]
  has_own <- !is.null(ct) && nrow(ct) > 0
  if (has_own && is.null(palette)) return(r)
  cols <- if (has_own) {
    grDevices::rgb(ct$red, ct$green, ct$blue, ct$alpha, maxColorValue = 255)[match(lv[[1]], ct$value)]
  } else known_palette(names(lv)[2], lv[[1]])
  if (is.null(cols)) cols <- grDevices::hcl.colors(max(nrow(lv), 2), "Dark 3")[seq_len(nrow(lv))]
  if (!is.null(palette)) {
    if (!is.null(names(palette))) {
      # Named: only the classes named, by class name or code
      i <- match(names(palette), as.character(lv[[2]]))
      i[is.na(i)] <- match(names(palette)[is.na(i)], as.character(lv[[1]]))
      if (anyNA(i)) {
        stop("`palette` names no class called ", paste(names(palette)[is.na(i)], collapse = ", "),
             ". Classes: ", paste(lv[[2]], collapse = ", "), ".", call. = FALSE)
      }
      cols[i] <- palette
    } else {
      cols <- ramp(palette, NULL, n = nrow(lv), classes = TRUE)
    }
  }
  rgba <- grDevices::col2rgb(cols, alpha = TRUE)
  terra::coltab(r) <- data.frame(value = lv[[1]], red = rgba[1, ], green = rgba[2, ],
                                 blue = rgba[3, ], alpha = rgba[4, ])
  r
}

# n colors from a palette name or a vector of colors (interpolated for a
# number raster, repeated in order for classes); the default name if NULL.
ramp <- function(palette, default, n = 100, classes = FALSE, rev = FALSE) {
  if (is.null(palette)) palette <- default
  if (is_hcl_name(palette)) return(grDevices::hcl.colors(n, palette, rev = rev))
  ok <- vapply(palette, function(p) !inherits(try(grDevices::col2rgb(p), silent = TRUE), "try-error"),
               logical(1))
  if (!all(ok)) {
    stop("`palette` must be an hcl.colors() palette name (see grDevices::hcl.pals()) or colors; ",
         "not ", paste(palette[!ok], collapse = ", "), ".", call. = FALSE)
  }
  if (rev) palette <- rev(palette)
  if (classes) rep_len(palette, n) else grDevices::colorRampPalette(palette, alpha = TRUE)(n)
}

# A long color-bar title runs off the right edge of the page, so put the part
# in parentheses (units or abbreviation) on its own line.
wrap_legend_title <- function(title, max_chars = 20) {
  if (nchar(title) <= max_chars || grepl("\n", title) || !grepl(" \\(", title)) return(title)
  sub(" \\(", "\n(", title)
}

# Clamp a continuous raster to zlim for drawing, and say so in the title.
limit_colors <- function(r, zlim, title, spread) {
  if (is.null(zlim)) return(list(r = r, range = spread(r), title = title))
  if (!is.numeric(zlim) || length(zlim) != 2 || anyNA(zlim) || zlim[1] >= zlim[2]) {
    stop("`zlim` must be two numbers, low then high, such as c(0, 10).", call. = FALSE)
  }
  zlim <- as.numeric(zlim)
  mm <- as.numeric(terra::minmax(r, compute = TRUE))
  note <- c(if (mm[1] < zlim[1]) paste0("< ", format(signif(zlim[1], 3)), " at bottom"),
            if (mm[2] > zlim[2]) paste0("> ", format(signif(zlim[2], 3)), " at top"))
  list(r = terra::clamp(r, zlim[1], zlim[2], values = TRUE), range = zlim,
       title = if (length(note)) paste0(title, "\n(", paste(note, collapse = ", "), ")") else title)
}

# "Ellis (2021)" for each fire (or "ELLIS 2021" with upper = TRUE, as on the map).
fire_label_text <- function(fires, upper = FALSE) {
  name <- column_values(fires, c("fire_name"))
  year <- column_values(fires, c("fire_year", "year"))
  name[is.na(name) | name == ""] <- "Unnamed fire"
  if (upper) return(trimws(paste(name, ifelse(is.na(year), "", year))))
  name <- gsub("(^|[ -])([a-z])", "\\1\\U\\2", tolower(name), perl = TRUE)
  ifelse(is.na(year), name, paste0(name, " (", year, ")"))
}

# TRUE for the name of an hcl.colors() palette, matched as hcl.colors() does
# (ignoring case, spaces, hyphens, and underscores).
is_hcl_name <- function(x) {
  norm <- function(v) tolower(gsub("[-, _]", "", v))
  is.character(x) && length(x) == 1 && norm(x) %in% norm(grDevices::hcl.pals())
}

# A darker shade of a color, for outlines and labels.
darker <- function(col, f = 0.65) {
  rgb <- grDevices::col2rgb(col)
  grDevices::rgb(t(rgb * f), maxColorValue = 255)
}

known_palette <- function(what, codes) {
  pal <- switch(what,
    land_cover = c(`11` = "#466b9f", `12` = "#d1def8", `21` = "#dec5c5", `22` = "#d99282",
                   `23` = "#eb0000", `24` = "#ab0000", `31` = "#b3ac9f", `41` = "#68ab5f",
                   `42` = "#1c5f2c", `43` = "#b5c58f", `52` = "#ccb879", `71` = "#dfdfc2",
                   `81` = "#dcd939", `82` = "#ab6c28", `90` = "#b8d9eb", `95` = "#6c9fb8"),
    severity   = c(`0` = "#00000000", `1` = "#006400", `2` = "#7fffd4", `3` = "#ffff00",
                   `4` = "#ff0000", `5` = "#7fff00", `6` = "#ffffff"),
    NULL)
  if (is.null(pal) || !all(as.character(codes) %in% names(pal))) return(NULL)
  unname(pal[as.character(codes)])
}

# A round scale-bar length near x km: 1, 2, or 5 times a power of ten.
nice_km <- function(x) {
  if (!is.finite(x) || x <= 0) return(1)
  p <- 10^floor(log10(x))
  m <- x / p
  p * (if (m < 1.5) 1 else if (m < 3.5) 2 else 5)
}

# A readable legend title from a product file name such as
# land_cover_2024_100301030705_10m.tif; the layer name if not recognized.
layer_title <- function(file, layer_name) {
  base <- sub("_([0-9]{12}|[0-9]{10}|[0-9]{8})(_[0-9]+m)?\\.tif$", "", basename(file))
  year <- regmatches(base, regexpr("_(19|20)[0-9]{2}(_(19|20)[0-9]{2})?$", base))
  stem <- if (length(year)) substr(base, 1, nchar(base) - nchar(year)) else base
  known <- c(land_cover = "Land cover", impervious = "Impervious surface (%)",
             fire_severity = "Burn severity", ic = "Connectivity index (IC)",
             ic_weight = "IC weight", ownership_manager = "Land manager",
             soil_kw = "Soil erodibility Kw", soil_kf = "Soil erodibility Kf",
             soil_pct_no_k = "Area without K (%)", forest_cc = "Forest canopy cover (%)",
             forest_ch = "Forest canopy height (m)", dist_count = "Disturbance count",
             dist_last_fire_year = "Last fire year", dist_last_harvest_year = "Last harvest year",
             dist_last_insect_year = "Last insect year", dist_last_severity = "Last disturbance severity",
             flow_acc = "Flow accumulation (km\u00b2)", flow_acc_dinf = "Flow accumulation (km\u00b2)",
             slope = "Slope (m/m)", dem = "Elevation (m)", dem_filled = "Elevation (m)",
             rusle_a = "Soil loss (t/ha/yr)", rusle_r = "Rainfall erosivity R",
             rusle_r_source = "Rainfall erosivity R", rusle_k = "Soil erodibility K",
             rusle_ls = "Slope length-steepness LS", rusle_c = "Cover factor C",
             rusle_p = "Support practice P", twi = "Wetness index (TWI)",
             hand = "Height above drainage (m)", stream_distance = "Flow distance to stream (m)",
             aspect = "Aspect (degrees)", curvature = "Curvature (1/m)",
             profile_curvature = "Profile curvature (1/m)", plan_curvature = "Plan curvature (1/m)",
             gridmet_precip = "Precipitation (mm/yr)", gridmet_tmax = "Max temperature (\u00b0C)",
             gridmet_tmin = "Min temperature (\u00b0C)", gridmet_vpd = "Vapor pressure deficit (kPa)",
             gridmet_srad = "Solar radiation (W/m\u00b2)", gridmet_pet_grass = "Reference ET (mm/yr)")
  if (!stem %in% names(known)) {
    if (identical(base, basename(file)) || grepl("\\.", base)) return(layer_name)
    return(paste0(toupper(substr(base, 1, 1)), gsub("_", " ", substr(base, 2, nchar(base)))))
  }
  paste0(known[[stem]], if (length(year)) paste0(" ", gsub("_", "-", sub("^_", "", year))))
}
