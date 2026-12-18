# Reproject dams and convert their attributes to metric units

Reprojects the dams from
[`get_dams()`](https://joelwise92.github.io/watershedharmonize/reference/get_dams.md)
and renames and converts their attributes with the crosswalk: heights
and lengths from feet to meters, storage from acre-feet to cubic meters,
surface area from acres and drainage area from square miles to square
kilometers, and maximum discharge from cubic feet per second to cubic
meters per second.

## Usage

``` r
harmonize_dams(
  dams_file,
  crs = 5070,
  clip_dir = "3_incremental/clipped",
  out_dir = "4_product/data"
)
```

## Arguments

- dams_file:

  Path from
  [`get_dams()`](https://joelwise92.github.io/watershedharmonize/reference/get_dams.md).

- crs:

  EPSG code of the output coordinate system.

- clip_dir:

  Folder for the reprojected dams before renaming.

- out_dir:

  Folder for the final file.

## Value

The path of the final dams, `dams_<HUC12>.gpkg`.
