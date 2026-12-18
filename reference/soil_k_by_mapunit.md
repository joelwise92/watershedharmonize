# Soil erodibility (K-factor) for each map unit

Reduces SSURGO component and horizon records to one row per map unit:

## Usage

``` r
soil_k_by_mapunit(horizons)
```

## Arguments

- horizons:

  A data frame of horizon records with columns `mukey`, `cokey`,
  `comppct_r`, `hzdept_r`, `kwfact`, and `kffact`, such as the horizons
  file from
  [`get_soils()`](https://joelwise92.github.io/watershedharmonize/reference/get_soils.md)
  read with
  [`utils::read.csv()`](https://rdrr.io/r/utils/read.table.html).

## Value

A data frame with one row per map unit: `mukey`, `k_whole`, `k_fine`,
and `pct_no_k`.

## Details

1.  **Component K**: the K value of the first horizon from the top that
    has one. This skips organic (O) horizons, which have no K-factor.

2.  **Map unit K**: the mean of component K values weighted by component
    percent (`comppct_r`), using only components that have K.

3.  **Percent without K**: the share of the map unit made up of
    components with no K (rock outcrop, rubble land, pits, water).

Steps 1 and 2 are done separately for `kwfact` (whole soil, including
rock fragments) and `kffact` (fine earth only). Step 3 is based on
`kwfact`.

## Examples

``` r
hz <- data.frame(
  mukey = "1", cokey = c("a", "a", "b"), comppct_r = c(70, 70, 30),
  hzdept_r = c(0, 5, 0), kwfact = c(NA, 0.28, NA), kffact = c(NA, 0.32, NA))
soil_k_by_mapunit(hz)   # k_whole 0.28, pct_no_k 30
#>   mukey k_whole k_fine pct_no_k
#> 1     1    0.28   0.32       30
```
