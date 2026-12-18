# Clip waterbodies to the watershed and rename their attributes

Reprojects the waterbodies from
[`get_waterbodies()`](https://joelwise92.github.io/watershedharmonize/reference/get_waterbodies.md),
clips them to the watershed, adds each one's area inside the watershed
and the name of its feature type (see
[`nhd_waterbody_types_path()`](https://joelwise92.github.io/watershedharmonize/reference/nhd_waterbody_types_path.md)),
and renames attributes with the crosswalk. `waterbody_area_km2` still
describes the whole waterbody.

## Usage

``` r
harmonize_waterbodies(
  waterbodies_file,
  watershed_file,
  crs = 5070,
  clip_dir = "3_incremental/clipped",
  out_dir = "4_product/data"
)
```

## Arguments

- waterbodies_file:

  Path from
  [`get_waterbodies()`](https://joelwise92.github.io/watershedharmonize/reference/get_waterbodies.md).

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- crs:

  EPSG code of the output coordinate system.

- clip_dir:

  Folder for the clipped waterbodies before renaming.

- out_dir:

  Folder for the final file.

## Value

The path of the final waterbodies, `waterbodies_<HUC12>.gpkg`.
