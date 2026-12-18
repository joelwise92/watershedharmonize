# Path to the NWI Cowardin code table

Names of the Cowardin systems, classes, and nontidal water regimes used
to decode NWI wetland codes in
[`harmonize_wetlands()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_wetlands.md).

## Usage

``` r
nwi_codes_path()
```

## Value

The path of `nwi_codes.csv` in the installed package.

## Examples

``` r
read.csv(nwi_codes_path())
#>            part code                         name
#> 1        system    M                       Marine
#> 2        system    E                    Estuarine
#> 3        system    R                     Riverine
#> 4        system    L                   Lacustrine
#> 5        system    P                   Palustrine
#> 6         class   RB                  Rock Bottom
#> 7         class   UB        Unconsolidated Bottom
#> 8         class   AB                  Aquatic Bed
#> 9         class   RF                         Reef
#> 10        class   RS                  Rocky Shore
#> 11        class   US         Unconsolidated Shore
#> 12        class   SB                    Streambed
#> 13        class   ML                  Moss-Lichen
#> 14        class   EM                     Emergent
#> 15        class   SS                  Scrub-Shrub
#> 16        class   FO                     Forested
#> 17 water_regime    A          Temporarily Flooded
#> 18 water_regime    B                    Saturated
#> 19 water_regime    C           Seasonally Flooded
#> 20 water_regime    E Seasonally Flooded/Saturated
#> 21 water_regime    F      Semipermanently Flooded
#> 22 water_regime    G       Intermittently Exposed
#> 23 water_regime    H          Permanently Flooded
#> 24 water_regime    J       Intermittently Flooded
#> 25 water_regime    K         Artificially Flooded
```
