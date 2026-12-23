# Starting C-factor values for NLCD land cover classes

Returns the path of a table of RUSLE cover-management (C) values for the
16 NLCD land cover classes, with the range of values commonly used for
each class. The values are rough midpoints, not calibrated for any
place, and undisturbed forest in particular can lose far more soil after
fire or logging. Copy the table, change the `c` column for your
landscape, and pass your copy to
[`rusle()`](https://joelwise92.github.io/watershedharmonize/reference/rusle.md)
as `c_table`; or build a C raster that accounts for disturbance with
[`disturbance_weight()`](https://joelwise92.github.io/watershedharmonize/reference/disturbance_weight.md).

## Usage

``` r
rusle_c_template()
```

## Value

Path to the CSV: `code`, `class`, `c`, `typical_range`, `note`.

## Examples

``` r
read.csv(rusle_c_template())
#>    code                        class     c typical_range
#> 1    11                   Open Water 0.000             0
#> 2    12           Perennial Ice/Snow 0.000             0
#> 3    21        Developed, Open Space 0.005    0.003-0.01
#> 4    22     Developed, Low Intensity 0.003    0.001-0.01
#> 5    23  Developed, Medium Intensity 0.001       0-0.005
#> 6    24    Developed, High Intensity 0.000       0-0.001
#> 7    31                  Barren Land 0.500         0.1-1
#> 8    41             Deciduous Forest 0.003   0.001-0.005
#> 9    42             Evergreen Forest 0.003   0.001-0.005
#> 10   43                 Mixed Forest 0.003   0.001-0.005
#> 11   52                  Shrub/Scrub 0.040      0.01-0.1
#> 12   71         Grassland/Herbaceous 0.030      0.01-0.1
#> 13   81                  Pasture/Hay 0.020    0.005-0.05
#> 14   82             Cultivated Crops 0.240       0.1-0.5
#> 15   90               Woody Wetlands 0.003   0.001-0.005
#> 16   95 Emergent Herbaceous Wetlands 0.003    0.001-0.01
#>                                                                  note
#> 1                                             No soil loss from water
#> 2                                               No soil loss from ice
#> 3                                               Mostly lawn and parks
#> 4                                                   Partly impervious
#> 5                                                   Mostly impervious
#> 6                                     Impervious: little exposed soil
#> 7  Rock, talus, and bare soil vary widely; rock gives little sediment
#> 8                                      Undisturbed forest with litter
#> 9   Undisturbed forest with litter; much higher after fire or logging
#> 10                                     Undisturbed forest with litter
#> 11                             Depends on ground cover between shrubs
#> 12                                Depends on ground cover and grazing
#> 13                                              Depends on management
#> 14                                        Depends on crop and tillage
#> 15                                                Mostly depositional
#> 16                                                Mostly depositional
```
