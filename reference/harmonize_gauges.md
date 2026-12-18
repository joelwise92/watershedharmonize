# Reproject gauges and rename their attributes

Reprojects gauges from
[`get_gauges()`](https://joelwise92.github.io/watershedharmonize/reference/get_gauges.md)
to the output coordinate system and renames and converts their
attributes with the crosswalk (layer `"gauges"`; drainage areas from
square miles to km2).

## Usage

``` r
harmonize_gauges(
  gauges_file,
  crs = 5070,
  clip_dir = "3_incremental/clipped",
  out_dir = "4_product/data"
)
```

## Arguments

- gauges_file:

  Path from
  [`get_gauges()`](https://joelwise92.github.io/watershedharmonize/reference/get_gauges.md).

- crs:

  EPSG code of the output coordinate system.

- clip_dir:

  Folder for the reprojected gauges before renaming.

- out_dir:

  Folder for the final gauges.

## Value

The path of the final gauges, `gauges_<HUC12>.gpkg`.
