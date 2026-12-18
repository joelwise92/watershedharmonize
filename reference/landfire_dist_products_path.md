# Paths to the disturbance lookup tables

`landfire_dist_products_path()` lists each disturbance year and its
LANDFIRE product name, checked against LANDFIRE's product table.
`dist_type_groups_path()` assigns each LANDFIRE disturbance type
(`DIST_TYPE`) to a group: harvest, fire, insect, or other. Prescribed
fire is grouped with fire, and "Unknown/Possibly Fire" with other, so
the fire group counts only attributed fire. To change either, copy the
file, edit it, and pass your copy to
[`get_disturbance()`](https://joelwise92.github.io/watershedharmonize/reference/get_disturbance.md)
or
[`harmonize_disturbance()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_disturbance.md).

## Usage

``` r
landfire_dist_products_path()

dist_type_groups_path()
```

## Value

The path of the table in the installed package.

## Examples

``` r
tail(read.csv(landfire_dist_products_path()))
#>    year       product notes
#> 22 2020 LF2020_Dist20      
#> 23 2021 LF2022_Dist21      
#> 24 2022 LF2022_Dist22      
#> 25 2023 LF2023_Dist23      
#> 26 2024 LF2024_Dist24      
#> 27 2025 LF2025_Dist25      
read.csv(dist_type_groups_path())[, 1:2]
#>                dist_type   group
#> 1               Clearcut harvest
#> 2                Harvest harvest
#> 3               Thinning harvest
#> 4               Wildfire    fire
#> 5          Wildland Fire    fire
#> 6      Wildland Fire Use    fire
#> 7        Prescribed Fire    fire
#> 8                   Fire    fire
#> 9                Insects  insect
#> 10               Disease  insect
#> 11       Insects/Disease  insect
#> 12           Mastication   other
#> 13      Other Mechanical   other
#> 14        Mechanical Add   other
#> 15     Mechanical Remove   other
#> 16    Mechanical Unknown   other
#> 17               Weather   other
#> 18           Insecticide   other
#> 19              Chemical   other
#> 20             Herbicide   other
#> 21            Biological   other
#> 22              Planting   other
#> 23         Reforestation   other
#> 24               Seeding   other
#> 25           Development   other
#> 26               Unknown   other
#> 27 Unknown/Fire Doubtful   other
#> 28 Unknown/Possibly Fire   other
#> 29                 Water   other
```
