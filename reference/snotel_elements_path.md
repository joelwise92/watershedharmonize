# Path to the SNOTEL element table

The AWDB elements
[`get_snotel()`](https://joelwise92.github.io/watershedharmonize/reference/get_snotel.md)
can download, with their stored units, output column names and units,
and the conversion applied by
[`harmonize_snotel()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_snotel.md).

## Usage

``` r
snotel_elements_path()
```

## Value

The path of `snotel_elements.csv` in the installed package.

## Examples

``` r
read.csv(snotel_elements_path())[, c("element", "name", "units")]
#>   element            name units
#> 1    WTEQ          swe_mm    mm
#> 2    SNWD   snow_depth_cm    cm
#> 3    PREC precip_accum_mm    mm
#> 4    PRCP       precip_mm    mm
#> 5    TAVG          tavg_c  degC
#> 6    TMAX          tmax_c  degC
#> 7    TMIN          tmin_c  degC
```
