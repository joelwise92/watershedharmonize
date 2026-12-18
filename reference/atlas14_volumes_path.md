# Path to the table of NOAA Atlas 14 volumes

The table lists each Atlas 14 volume, its project area, and the folder
NOAA serves its grids from, with a city where the volume was checked.
[`get_precip()`](https://joelwise92.github.io/watershedharmonize/reference/get_precip.md)
uses it to find the download folder for a watershed. To add or correct a
volume, copy the file, edit it, and pass your copy as `volumes_file`.

## Usage

``` r
atlas14_volumes_path()
```

## Value

The path of `atlas14_volumes.csv` in the installed package.

## Examples

``` r
read.csv(atlas14_volumes_path())
#>   volume        project_area folder        verified_location
#> 1      1           Southwest     sw               Phoenix AZ
#> 2      2    Ohio River Basin    orb              Columbus OH
#> 3      6           Southwest     sw            Sacramento CA
#> 4      8   Midwestern States     mw Des Moines IA; Denver CO
#> 5      9 Southeastern States     se               Atlanta GA
#> 6     10 Northeastern States     ne                Albany NY
#> 7     11               Texas     tx                Austin TX
#> 8     12  Interior Northwest    inw               Bozeman MT
#>                                                               notes
#> 1             Shares the Southwest name and sw folder with Volume 6
#> 2                                                                  
#> 3 California; shares the Southwest name and sw folder with Volume 1
#> 4                                                 Includes Colorado
#> 5                                                                  
#> 6                                                                  
#> 7                                                                  
#> 8                            Idaho Montana Wyoming; pilot watershed
```
