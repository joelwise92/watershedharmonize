# Height above nearest drainage and flow distance to stream

Follows each cell's D8 flow path on the depression-filled DEM down to
the first stream cell it reaches, and records how far above that stream
cell it is (height above nearest drainage, HAND; Renno et al. 2008) and
how far it travels to get there along the flow path. Streams are burned
into the DEM's grid (every cell a stream line touches).

## Usage

``` r
stream_distance_layers(
  dem_file,
  streams_file,
  eps = 0.001,
  out_dir = "4_product/data"
)
```

## Arguments

- dem_file:

  Path to the DEM, projected in meters with square cells.

- streams_file:

  Path to the stream lines.

- eps:

  Height step used when filling depressions; see
  [`terrain_layers()`](https://joelwise92.github.io/watershedharmonize/reference/terrain_layers.md).

- out_dir:

  Folder for the rasters.

## Value

A named vector of paths: `hand` (meters above the drainage cell) and
`stream_distance` (meters along the flow path), named after the DEM.

## Details

Cells whose flow path leaves the DEM without reaching a stream get `NA`.
On a watershed's own DEM that happens only where the mapped streams stop
short of the outlet.

## References

Renno, C. D., et al. (2008). HAND, a new terrain descriptor using
SRTM-DEM: Mapping terra-firme rainforest environments in Amazonia.
Remote Sensing of Environment, 112, 3469-3481.
