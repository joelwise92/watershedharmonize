# Build the common grid for a watershed

Makes the empty raster ("template") that every layer is aligned to: the
watershed's bounding box in the output coordinate system, snapped
outward to whole multiples of the cell size. Snapping means grids for
different watersheds line up cell for cell with each other.

## Usage

``` r
make_template(ws, crs = 5070, resolution_m = 10)
```

## Arguments

- ws:

  The watershed boundary as an `sf` object, already in the output
  coordinate system.

- crs:

  EPSG code of the output coordinate system.

- resolution_m:

  Cell size in meters.

## Value

A `SpatRaster` with no values.

## Examples

``` r
ws <- sf::st_sf(geometry = sf::st_sfc(
  sf::st_polygon(list(rbind(c(3, 3), c(47, 3), c(47, 38), c(3, 38), c(3, 3)))),
  crs = 5070))
make_template(ws, crs = 5070, resolution_m = 10)   # extent 0 to 50, 0 to 40
#> class       : SpatRaster
#> size        : 4, 5, 1  (nrow, ncol, nlyr)
#> resolution  : 10, 10  (x, y)
#> extent      : 0, 50, 0, 40  (xmin, xmax, ymin, ymax)
#> coord. ref. : NAD83 / Conus Albers (EPSG:5070)
```
