# Map a watershed and its layers

Draws one map of a watershed: elevation (or any other raster) over a
hillshade, with geology, wetlands and waterbodies, fire perimeters,
roads, streams, the boundary, and gauges, dams, and SNOTEL stations on
top, plus a legend of what was drawn, a scale bar, and a north arrow.
Every layer except the boundary is optional, so the map works at any
stage of a project. It is meant as a quick check that the layers line
up, and as a figure for a talk or report.

## Usage

``` r
plot_watershed(
  watershed_file,
  dem_file = NULL,
  streams_file = NULL,
  roads_file = NULL,
  gauges_file = NULL,
  background = NULL,
  background_title = NULL,
  geology_file = NULL,
  wetlands_file = NULL,
  waterbodies_file = NULL,
  fires_file = NULL,
  dams_file = NULL,
  snotel_file = NULL,
  palette = NULL,
  rev_palette = FALSE,
  zlim = NULL,
  colors = NULL,
  fire_labels = c("map", "legend", "none"),
  scale_bar = TRUE,
  north_arrow = TRUE,
  raster_legend = TRUE,
  legend_pos = c("right", "below", "auto", "bottomleft", "bottomright", "topleft",
    "topright", "none"),
  crs = 5070,
  main = NULL,
  out_file = NULL,
  width = 8,
  height = 8,
  res = 200
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary.

- dem_file:

  Optional path to an elevation raster, such as the result of
  [`harmonize_dem()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_dem.md).

- streams_file, roads_file:

  Optional paths to stream and road lines, such as the results of
  [`harmonize_streams()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_streams.md)
  and
  [`harmonize_roads()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_roads.md),
  before or after
  [`harmonize_attributes()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_attributes.md).
  `roads_file` can hold several paths (for example Forest Service,
  Census, and BLM roads); all are drawn as roads.

- gauges_file:

  Optional path to gauge points, such as the result of
  [`harmonize_gauges()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_gauges.md);
  drawn as yellow triangles. Gauges outside the map area (found with a
  search buffer) are not shown.

- background:

  Optional path to a raster drawn in place of the elevation colors
  (still under the hillshade when `dem_file` is given), such as land
  cover, fire severity, connectivity, or soil erodibility. Rasters with
  class names (from the `harmonize_*()` functions) get a legend of the
  classes; other rasters get a color bar.

- background_title:

  Legend title for `background`. By default it is made from the file
  name for the package's own rasters (such as "Land cover 2024" or "Burn
  severity 2021"), otherwise the raster's layer name.

- geology_file:

  Optional path to geologic units
  ([`harmonize_geology()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_geology.md)),
  shaded by generalized lithology.

- wetlands_file, waterbodies_file:

  Optional paths to NWI wetlands
  ([`harmonize_wetlands()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_wetlands.md))
  and NHD waterbodies
  ([`harmonize_waterbodies()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_waterbodies.md)),
  drawn light blue-green and blue.

- fires_file:

  Optional path to fire perimeters
  ([`harmonize_fires()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_fires.md)),
  drawn as red outlines labeled with fire name and year.

- dams_file, snotel_file:

  Optional paths to dams
  ([`harmonize_dams()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_dams.md))
  and SNOTEL stations
  ([`harmonize_snotel()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_snotel.md),
  the `snotel_stations` file); drawn as dark squares and blue stars.
  Points outside the map area are not shown.

- palette:

  Optional colors for `background`, or for the elevation when there is
  no background. Either the name of an
  [`grDevices::hcl.colors()`](https://rdrr.io/r/grDevices/palettes.html)
  palette (such as `"YlOrRd"`, `"Blues"`, `"Viridis"`; see
  [`grDevices::hcl.pals()`](https://rdrr.io/r/grDevices/palettes.html))
  or a vector of colors (such as `c("white", "darkred")`). For a raster
  with classes, a vector named by class name or code (such as
  `c("High" = "black")`) changes just those classes; an unnamed vector
  or a palette name recolors all of them in order. `NULL` (the default)
  keeps the standard colors.

- rev_palette:

  If `TRUE`, run the colors of a continuous raster the other way. Most
  [`grDevices::hcl.colors()`](https://rdrr.io/r/grDevices/palettes.html)
  palettes run dark to light, so for `"YlOrRd"` with low values yellow
  and high values red, use `rev_palette = TRUE`.

- zlim:

  Optional `c(low, high)` limits for the colors of a continuous raster.
  Values outside are drawn in the end colors, and the legend title says
  so. Useful for skewed values such as soil loss, where a few cells
  would otherwise stretch the scale: for example the 95th percentile,
  `zlim = c(0, quantile(terra::values(terra::rast(f)), 0.95, na.rm = TRUE))`.

- colors:

  Optional named list of colors for the other layers; any layer not
  named keeps its default: `boundary`, `streams`, `roads`, `fires`,
  `wetlands`, `waterbodies`, `gauges`, `dams`, `snotel`, and `geology`
  (a palette name or a vector of colors for its lithologies). For
  example, `colors = list(fires = "black", streams = "#08519c")`.

- fire_labels:

  How fires are named. `"map"` (the default) writes each fire's name and
  year on the map. `"legend"` gives each fire its own color and legend
  entry (such as "Ellis (2021)") and writes nothing on the map;
  `colors = list(fires = ...)` then takes a palette name or one color
  per fire. `"none"` draws all perimeters in one color, unnamed.

- scale_bar, north_arrow, raster_legend:

  Draw the scale bar, the north arrow, and the color bar or class list
  of the elevation or background; `FALSE` leaves any of them off. (For
  no title use `main = ""`; for no legend of layers,
  `legend_pos = "none"`.)

- legend_pos:

  Where the legend of layers goes. `"right"` (the default) puts it to
  the right of the map, beside a color bar or under a list of classes,
  with the north arrow and scale bar inside the map in the corners that
  cover the least of the watershed. `"below"` puts it under the map in
  two columns, with the north arrow and scale bar on a line under the
  map (useful for multi-panel figures); it is also used when the page is
  too narrow for a legend on the right. `"auto"` puts it inside the map,
  in the corner that covers the least of the watershed; a corner name
  puts it in that corner. The scale bar and north arrow move to corners
  the legend does not use. `"none"` draws no legend.

- crs:

  EPSG code of the coordinate system to draw in.

- main:

  Title. By default the watershed name and HUC12, when the boundary has
  them.

- out_file:

  Optional path of a PNG to save the map to, instead of drawing it in
  the plot window.

- width, height, res:

  Size of the PNG in inches, and its resolution in pixels per inch.

## Value

`out_file` if given, otherwise an empty character vector, invisibly;
either way with the legend's entries as attribute `"legend"`.

## Details

Streams are drawn thicker as their Strahler order increases when they
have a `stream_order` column (as harmonized streams do). Layers are
reprojected to the boundary's coordinate system after it is converted to
`crs`.

## Examples

``` r
if (FALSE) { # \dontrun{
plot_watershed(ws_final, dem_file = dem_final, streams_file = streams_final,
               roads_file = roads_final)
plot_watershed(ws_final, dem_file = dem_final, out_file = "watershed_map.png")
# Connectivity with fire perimeters and wetlands
plot_watershed(ws_final, dem_file = dem_final, background = ic_final,
               fires_file = fires_final, wetlands_file = wetlands_final,
               streams_file = streams_final)
} # }
```
