# Rainfall erosivity (R-factor) from annual precipitation

Estimates the RUSLE R-factor from mean annual precipitation P (mm) with
the relation Renard and Freimund (1994) fitted across the United States:
R = 0.0483 x P^1.61 for P up to 850 mm, and R = 587.8 - 1.219 P +
0.004105 P^2 above, in MJ mm / ha / h / yr. The precipitation raster can
be the gridMET 1991-2020 normal from
[`harmonize_climate()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_climate.md).

## Usage

``` r
rusle_r_from_precip(precip_file, out_file)
```

## Arguments

- precip_file:

  Path to a raster of mean annual precipitation in mm.

- out_file:

  Where to write the R raster.

## Value

The path of `out_file`.

## Details

The relation predicts erosivity from total rainfall, so it is rough,
especially in mountains where much precipitation falls as snow (it then
overstates R) or in short intense storms. Where a published R map (such
as the isoerodent maps in USDA Agriculture Handbook 703) or local storm
records are available, use them instead.

## References

Renard, K. G., and Freimund, J. R. (1994). Using monthly precipitation
data to estimate the R-factor in the revised USLE. Journal of Hydrology,
157, 287-306.
