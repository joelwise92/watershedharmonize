# Path to the MTBS burn severity class table

The codes of the MTBS thematic burn severity mosaics: 0 outside a mapped
fire, 1 unburned to low, 2 low, 3 moderate, 4 high, 5 increased
greenness, 6 non-processing area (clouds, shadows, scan-line gaps).

## Usage

``` r
mtbs_severity_classes_path()
```

## Value

The path of `mtbs_severity_classes.csv` in the installed package.

## Examples

``` r
read.csv(mtbs_severity_classes_path())
#>   code               class
#> 1    0 Outside mapped fire
#> 2    1     Unburned to low
#> 3    2                 Low
#> 4    3            Moderate
#> 5    4                High
#> 6    5 Increased greenness
#> 7    6 Non-processing area
#>                                                                   description
#> 1                                 Not inside a fire MTBS mapped for that year
#> 2                                               Unburned to low burn severity
#> 3                                                           Low burn severity
#> 4                                                      Moderate burn severity
#> 5                                                          High burn severity
#> 6                                     Increased post-fire vegetation response
#> 7 Non-processing area mask: clouds, cloud shadow, or Landsat 7 scan-line gaps
```
