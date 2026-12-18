# Summarize climate for a watershed and map period means

Turns the files from
[`get_climate()`](https://joelwise92.github.io/watershedharmonize/reference/get_climate.md)
into a table of watershed-average climate, one row per day (gridMET) or
month (TerraClimate) and one column per variable, in the units of
[`climate_variables_path()`](https://joelwise92.github.io/watershedharmonize/reference/climate_variables_path.md).
Each source cell counts in proportion to its area inside the watershed;
cells without a value on a date are left out of that date's average.

## Usage

``` r
harmonize_climate(
  climate_files,
  watershed_file,
  period = NULL,
  crs = 5070,
  resolution_m = 10,
  out_dir = "4_product/data"
)
```

## Arguments

- climate_files:

  Paths from
  [`get_climate()`](https://joelwise92.github.io/watershedharmonize/reference/get_climate.md),
  as returned.

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- period:

  Two years, first and last, for period-mean maps (such as
  `c(1991, 2020)`); every day or month of those years must have been
  downloaded. `NULL` (the default) makes no maps.

- crs:

  EPSG code of the output coordinate system.

- resolution_m:

  Cell size in meters.

- out_dir:

  Folder for the table and maps.

## Value

A named vector of paths: `climate_<source>` (the table,
`climate_<source>_<daily|monthly>_<HUC12>.csv`), and with `period`, one
map per variable, named like `gridmet_precip_1991_2020`.

## Details

With `period`, it also maps each variable's mean over those whole years
on the common grid (see
[`make_template()`](https://joelwise92.github.io/watershedharmonize/reference/make_template.md)):
a mean annual total for precipitation, evapotranspiration, runoff, and
water deficit, and a plain mean for the rest. The mean is taken on the
source grid and then interpolated bilinearly to the common grid, which
smooths the about 4 km cells but adds no detail.
