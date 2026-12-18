# Path to the climate variable table

The gridMET and TerraClimate variables
[`get_climate()`](https://joelwise92.github.io/watershedharmonize/reference/get_climate.md)
can download: code, server dataset and grid names, source and output
units, conversion, output column and map names, whether period maps sum
or average, and whether the variable is downloaded by default.

## Usage

``` r
climate_variables_path()
```

## Value

The path of `climate_variables.csv` in the installed package.

## Examples

``` r
v <- read.csv(climate_variables_path())
v[v$source == "gridmet", c("variable", "name", "units", "default")]
#>    variable               name units default
#> 1        pr          precip_mm    mm    TRUE
#> 2      tmmn             tmin_c  degC    TRUE
#> 3      tmmx             tmax_c  degC    TRUE
#> 4      rmin          rhmin_pct     %   FALSE
#> 5      rmax          rhmax_pct     %   FALSE
#> 6       sph spec_humidity_kgkg kg/kg   FALSE
#> 7      srad           srad_wm2  W/m2    TRUE
#> 8        vs            wind_ms   m/s   FALSE
#> 9       pet       pet_grass_mm    mm    TRUE
#> 10      etr  et_ref_alfalfa_mm    mm   FALSE
#> 11      vpd            vpd_kpa   kPa    TRUE
#> 12       bi      burning_index         FALSE
#> 13      erc                erc         FALSE
#> 14    fm100          fm100_pct     %   FALSE
#> 15   fm1000         fm1000_pct     %   FALSE
```
