# Put LANDFIRE forest structure on the common grid

For each kept crosswalk row with layer `forest_cc` or `forest_ch`, finds
the matching band in the LANDFIRE zip (the row's `source_attribute`,
such as `CC`, matches band `LF2024_CC_CONUS`), applies the row's
`multiply_by` (canopy height is stored in decimeters, so 0.1 gives
meters), resamples to the common grid (see
[`make_template()`](https://joelwise92.github.io/watershedharmonize/reference/make_template.md))
with nearest neighbor, and masks to the watershed.

## Usage

``` r
harmonize_forest(
  forest_file,
  watershed_file,
  crosswalk_file = crosswalk_path(),
  crs = 5070,
  resolution_m = 10,
  out_dir = "4_product/data"
)
```

## Arguments

- forest_file:

  Path to the zip from
  [`get_forest()`](https://joelwise92.github.io/watershedharmonize/reference/get_forest.md).

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- crosswalk_file:

  Crosswalk table; see
  [`crosswalk_path()`](https://joelwise92.github.io/watershedharmonize/reference/crosswalk_path.md).

- crs:

  EPSG code of the output coordinate system.

- resolution_m:

  Cell size in meters.

- out_dir:

  Folder for the rasters.

## Value

A named vector of raster paths, `<layer>_<HUC12>_<resolution>m.tif`,
named by layer (`forest_cc`, `forest_ch`).

## Details

Nearest neighbor is used because LANDFIRE stores both products as
classes (canopy cover 15, 25, ... 75 percent; height 3, 7, 11, ... m);
bilinear resampling would invent values between classes.

## Examples

``` r
if (FALSE) { # \dontrun{
forest_rasters <- harmonize_forest(get_forest(ws_file), ws_file)
} # }
```
