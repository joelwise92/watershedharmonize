# Path to the NHD waterbody feature type table

NHD waterbody feature types (`ftype`) and their names.

## Usage

``` r
nhd_waterbody_types_path()
```

## Value

The path of `nhd_waterbody_types.csv` in the installed package.

## Examples

``` r
read.csv(nhd_waterbody_types_path())
#>   ftype   type_name
#> 1   361       Playa
#> 2   378    Ice Mass
#> 3   390   Lake/Pond
#> 4   436   Reservoir
#> 5   466 Swamp/Marsh
#> 6   493     Estuary
```
