# Reproject SNOTEL stations and tabulate their daily data in metric units

Reprojects the stations from
[`get_snotel()`](https://joelwise92.github.io/watershedharmonize/reference/get_snotel.md)
and renames their attributes with the crosswalk (elevation from feet to
meters), and combines every station's daily record into one table, one
row per station and day, one column per element, converted to metric
units as listed in
[`snotel_elements_path()`](https://joelwise92.github.io/watershedharmonize/reference/snotel_elements_path.md).

## Usage

``` r
harmonize_snotel(
  snotel_files,
  crs = 5070,
  clip_dir = "3_incremental/clipped",
  out_dir = "4_product/data"
)
```

## Arguments

- snotel_files:

  Paths from
  [`get_snotel()`](https://joelwise92.github.io/watershedharmonize/reference/get_snotel.md),
  as returned.

- crs:

  EPSG code of the output coordinate system.

- clip_dir:

  Folder for the reprojected stations before renaming.

- out_dir:

  Folder for the final files.

## Value

A named vector of paths: `snotel_stations` and, if any station has data,
`snotel` (`snotel_daily_<HUC12>.csv`).
