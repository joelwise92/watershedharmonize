# Path to the package's default attribute crosswalk

The crosswalk lists every source attribute of each vector layer, whether
it is kept, its harmonized name, units, unit conversion, and NoData
code. See
[`harmonize_attributes()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_attributes.md).

## Usage

``` r
crosswalk_path()
```

## Value

The file path of `crosswalk.csv` installed with the package.

## Examples

``` r
head(read.csv(crosswalk_path()))
#>                layer source_attribute  keep harmonized_name source_units units
#> 1 watershed_boundary               id FALSE                                   
#> 2 watershed_boundary         objectid FALSE                                   
#> 3 watershed_boundary            tnmid FALSE                                   
#> 4 watershed_boundary     metasourceid FALSE                                   
#> 5 watershed_boundary   sourcedatadesc FALSE                                   
#> 6 watershed_boundary sourceoriginator FALSE                                   
#>   multiply_by nodata_source description
#> 1          NA            NA            
#> 2          NA            NA            
#> 3          NA            NA            
#> 4          NA            NA            
#> 5          NA            NA            
#> 6          NA            NA            
```
