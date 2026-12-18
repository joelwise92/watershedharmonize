# Path to the NLCD land cover class table

The 16 Annual NLCD land cover classes (modified Anderson Level II) for
the conterminous United States, with their codes and a broader group.

## Usage

``` r
nlcd_classes_path()
```

## Value

The path of `nlcd_classes.csv` in the installed package.

## Examples

``` r
read.csv(nlcd_classes_path())
#>    code                        class              group
#> 1    11                   Open Water              Water
#> 2    12           Perennial Ice/Snow              Water
#> 3    21        Developed, Open Space          Developed
#> 4    22     Developed, Low Intensity          Developed
#> 5    23  Developed, Medium Intensity          Developed
#> 6    24    Developed, High Intensity          Developed
#> 7    31                  Barren Land             Barren
#> 8    41             Deciduous Forest             Forest
#> 9    42             Evergreen Forest             Forest
#> 10   43                 Mixed Forest             Forest
#> 11   52                  Shrub/Scrub          Shrubland
#> 12   71         Grassland/Herbaceous         Herbaceous
#> 13   81                  Pasture/Hay Planted/Cultivated
#> 14   82             Cultivated Crops Planted/Cultivated
#> 15   90               Woody Wetlands           Wetlands
#> 16   95 Emergent Herbaceous Wetlands           Wetlands
```
