# Clip geologic units to the watershed and merge their pieces

Reprojects the units from
[`get_geology()`](https://joelwise92.github.io/watershedharmonize/reference/get_geology.md),
clips them to the watershed, merges the pieces of each map unit into one
feature, adds each unit's area and percent of the watershed, turns blank
text into `NA`, and renames the attributes with the crosswalk (`age_min`
and `age_max` become `age_youngest` and `age_oldest`).

## Usage

``` r
harmonize_geology(
  geology_file,
  watershed_file,
  crs = 5070,
  clip_dir = "3_incremental/clipped",
  out_dir = "4_product/data"
)
```

## Arguments

- geology_file:

  Path from
  [`get_geology()`](https://joelwise92.github.io/watershedharmonize/reference/get_geology.md).

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- crs:

  EPSG code of the output coordinate system.

- clip_dir:

  Folder for the clipped units before renaming.

- out_dir:

  Folder for the final file.

## Value

The path of the final units, `geology_<HUC12>.gpkg`, largest first.
