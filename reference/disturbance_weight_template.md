# Path to the disturbance weight template

A blank C-factor table for
[`disturbance_weight()`](https://joelwise92.github.io/watershedharmonize/reference/disturbance_weight.md):
rows for fire by severity and time since fire, harvest, insects, and
undisturbed ground, with empty `c_factor` and `source` columns for you
to fill from the literature. Copy it, fill it in, and delete or add rows
as needed.

## Usage

``` r
disturbance_weight_template()
```

## Value

The path of `disturbance_weight_template.csv` in the installed package.

## Examples

``` r
read.csv(disturbance_weight_template())
#>           type severity years_min years_max c_factor source
#> 1  undisturbed      any        NA        NA       NA     NA
#> 2         fire        3         0         1       NA     NA
#> 3         fire        3         2         4       NA     NA
#> 4         fire        3         5        NA       NA     NA
#> 5         fire        2         0         1       NA     NA
#> 6         fire        2         2         4       NA     NA
#> 7         fire        2         5        NA       NA     NA
#> 8         fire        1         0         1       NA     NA
#> 9         fire        1         2         4       NA     NA
#> 10        fire        1         5        NA       NA     NA
#> 11        fire      any         0        NA       NA     NA
#> 12     harvest      any         0         4       NA     NA
#> 13     harvest      any         5        NA       NA     NA
#> 14      insect      any         0        NA       NA     NA
```
