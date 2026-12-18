# Source dates and vertical datum of a 3DEP tile

Reads a 3DEP tile's FGDC metadata XML and returns the range of its
source dates and its vertical datum. Anything not found (for example, if
USGS changes the XML layout) is returned as `NA` rather than stopping.

## Usage

``` r
dem_tile_info(xml_file, tile_id)
```

## Arguments

- xml_file:

  Path to the tile's metadata XML.

- tile_id:

  Tile name, such as `"n47w111"`.

## Value

A one-row data frame: `tile`, `source_begin` and `source_end` (as
written in the metadata, YYYY or YYYYMMDD), and `vertical_datum`.

## Examples

``` r
dem_tile_info("no_such_file.xml", "n47w111")   # all NA, no error
#>      tile source_begin source_end vertical_datum
#> 1 n47w111         <NA>       <NA>           <NA>
```
