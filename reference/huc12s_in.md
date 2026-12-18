# The HUC12 watersheds inside a larger hydrologic unit

Lists every HUC12 inside a HUC8 (subbasin) or HUC10 (watershed), from
the USGS Watershed Boundary Dataset, for use with
[`build_watersheds()`](https://joelwise92.github.io/watershedharmonize/reference/build_watersheds.md).

## Usage

``` r
huc12s_in(huc)
```

## Arguments

- huc:

  An 8- or 10-digit hydrologic unit code, as text.

## Value

A data frame with one row per HUC12: `huc12`, `name`, `states`, and
`areasqkm`, sorted by code.

## Examples

``` r
if (FALSE) { # \dontrun{
huc12s_in("10030103")          # every HUC12 in the Smith River subbasin
huc12s_in("1003010308")
} # }
```
