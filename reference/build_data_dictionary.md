# Build the data dictionary

Writes one row per variable in the final dataset, combining the
crosswalk (name, units, description, and how the value was derived) with
the actual values in the final files: data type, range, and, for vector
layers, the number of missing values.

## Usage

``` r
build_data_dictionary(
  files,
  crosswalk_file = crosswalk_path(),
  out_file = "4_product/data_dictionary.csv"
)
```

## Arguments

- files:

  Named list of final file paths. Names match crosswalk layers: vector
  layers by layer (`watershed_boundary`, `streams`, `roads`), and
  rasters by variable (`dem`, `soil_kw`, `precip_2yr_30m`, ...).

- crosswalk_file:

  Crosswalk table; see
  [`crosswalk_path()`](https://joelwise92.github.io/watershedharmonize/reference/crosswalk_path.md).

- out_file:

  Where to write the dictionary.

## Value

The path of the data dictionary (CSV).

## Examples

``` r
if (FALSE) { # \dontrun{
build_data_dictionary(list(watershed_boundary = ws_final, dem = dem_final))
} # }
```
