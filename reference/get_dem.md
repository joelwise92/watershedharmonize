# Download the 3DEP 10 m elevation model for a watershed

Reads the USGS 3D Elevation Program (3DEP) 1/3 arc-second (about 10 m)
seamless DEM for a watershed plus a buffer, directly from the USGS
server, and saves it unchanged: no reprojection or resampling, which
happens later in
[`harmonize_dem()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_dem.md).

## Usage

``` r
get_dem(
  watershed_file,
  buffer_m = 1000,
  out_dir = "1_input/dem",
  meta_dir = "1_input/source_metadata/dem",
  log_path = "1_input/retrieval_log.csv"
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary (any format `sf` reads) with a `huc12`
  column, such as the file the pipeline downloads from the Watershed
  Boundary Dataset.

- buffer_m:

  Buffer around the watershed, in meters, so later terrain calculations
  have data past the edge.

- out_dir:

  Folder for the downloaded DEM.

- meta_dir:

  Folder for the tiles' metadata and the tile date table.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

## Value

The path of the saved DEM, `usgs_3dep_13_huc12_<HUC12>.tif`.

## Details

3DEP serves this DEM as 1 x 1 degree cloud-optimized GeoTIFF tiles named
by their northwest corner (for example, `n47w111` covers 46 to 47 N and
111 to 110 W). Only the needed area of each tile is read.

Each tile's metadata XML is saved, and its source date range and
vertical datum are written to `dem_tiles_<HUC12>.csv` and the retrieval
log. The seamless DEM is a mosaic of source projects flown in different
years, so a tile's date range spans all of its sources; it does not say
when a given cell was surveyed.

## See also

[`harmonize_dem()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_dem.md)
to put the DEM on the common grid;
[`dem_tile_info()`](https://joelwise92.github.io/watershedharmonize/reference/dem_tile_info.md)
for the tile metadata.

## Examples

``` r
if (FALSE) { # \dontrun{
dem_file <- get_dem("1_input/watershed/wbd_huc12_100301030801.gpkg")
} # }
```
