# Describe a raster or vector file

Reports a layer's type, coordinate system, resolution, and size. Grids
inside zip files (such as NOAA Atlas 14 or LANDFIRE downloads) are read
in place. A raster with no coordinate system is reported as "not defined
in source file".

## Usage

``` r
describe_layer(file)
```

## Arguments

- file:

  Path to a GeoTIFF, ASCII grid, zip holding one of those, or a vector
  file that sf can read.

## Value

A list with `type`, `crs`, `resolution` (`NA` for vectors), and `size`.

## Examples

``` r
f <- tempfile(fileext = ".tif")
terra::writeRaster(terra::rast(nrows = 2, ncols = 3, vals = 1:6), f)
describe_layer(f)
#> $type
#> [1] "raster"
#> 
#> $crs
#> [1] "EPSG:4326 (WGS 84)"
#> 
#> $resolution
#> [1] "120 x 90"
#> 
#> $size
#> [1] "2 rows x 3 cols"
#> 
```
