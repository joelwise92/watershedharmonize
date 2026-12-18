# Clip wetlands to the watershed and decode their Cowardin codes

Reprojects the wetlands from
[`get_wetlands()`](https://joelwise92.github.io/watershedharmonize/reference/get_wetlands.md),
clips them to the watershed, adds each polygon's area inside the
watershed, splits the Cowardin code (`ATTRIBUTE`, such as `PEM1A`) into
its system, class, and water regime with their names (see
[`nwi_codes_path()`](https://joelwise92.github.io/watershedharmonize/reference/nwi_codes_path.md)),
and renames attributes with the crosswalk. `wetland_area_km2` still
describes the whole polygon.

## Usage

``` r
harmonize_wetlands(
  wetlands_file,
  watershed_file,
  crs = 5070,
  clip_dir = "3_incremental/clipped",
  out_dir = "4_product/data"
)
```

## Arguments

- wetlands_file:

  Path from
  [`get_wetlands()`](https://joelwise92.github.io/watershedharmonize/reference/get_wetlands.md).

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- crs:

  EPSG code of the output coordinate system.

- clip_dir:

  Folder for the clipped wetlands before renaming.

- out_dir:

  Folder for the final file.

## Value

The path of the final wetlands, `wetlands_<HUC12>.gpkg`.

## Details

Only the first class of a mixed code (such as `PSS1/EM1A`) is named; the
full code is kept in `cowardin_code`. Codes that do not follow the usual
pattern get `NA` for the parts.
