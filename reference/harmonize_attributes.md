# Rename and convert a vector layer's attributes with a crosswalk

Applies an attribute crosswalk to a vector layer, so every layer uses
consistent names and units. For each attribute marked `keep = TRUE` for
the layer, it:

## Usage

``` r
harmonize_attributes(
  in_file,
  layer,
  crosswalk_file = crosswalk_path(),
  out_dir = "4_product/data"
)
```

## Arguments

- in_file:

  Path to the layer, such as the file from
  [`harmonize_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_watershed.md).

- layer:

  The layer's name in the crosswalk's `layer` column, such as
  `"watershed_boundary"`.

- crosswalk_file:

  Path to the crosswalk CSV.

- out_dir:

  Folder for the result. It keeps the input's file name.

## Value

The path of the harmonized layer.

## Details

1.  sets the source's NoData code (`nodata_source`) to `NA`;

2.  converts units by multiplying (`multiply_by`), such as centimeters
    to meters;

3.  converts dates (`units = "date"`) to R `Date` values, including
    milliseconds since 1970 when `source_units` says so;

4.  renames it to `harmonized_name`.

Attributes marked `keep = FALSE`, or not listed, are dropped. If the
crosswalk names an attribute the data doesn't have (for example, because
the provider renamed a field), it stops rather than silently dropping
it.

The package's default crosswalk
([`crosswalk_path()`](https://joelwise92.github.io/watershedharmonize/reference/crosswalk_path.md))
covers the watershed boundary, streams, and roads. To keep a field it
drops, such as the NHDPlus flow estimates, copy it, set `keep` to
`TRUE`, give a `harmonized_name`, and pass your copy as
`crosswalk_file`.

## Examples

``` r
# The default crosswalk's rows for the watershed boundary
cw <- read.csv(crosswalk_path())
cw[cw$layer == "watershed_boundary" & cw$keep, c("source_attribute", "harmonized_name")]
#>    source_attribute  harmonized_name
#> 8          loaddate    wbd_load_date
#> 11         areasqkm         area_km2
#> 12           states           states
#> 13            huc12            huc12
#> 14             name   watershed_name
#> 17            tohuc downstream_huc12
```
