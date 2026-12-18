# Index of sediment connectivity

Computes the index of connectivity (IC) of Borselli et al. (2008) as
adapted by Cavalli et al. (2013) for steep mountain catchments with
high-resolution DEMs. IC compares the potential for sediment from
upslope to reach a cell with the impedance of the path from the cell
down to a target (here, the stream network):

## Usage

``` r
connectivity_index(
  dem_file,
  streams_file = NULL,
  weight = "roughness",
  stream_buffer_m = NULL,
  window = 5,
  eps = 0.001,
  out_dir = "4_product/data"
)
```

## Arguments

- dem_file:

  Path to the harmonized DEM (see
  [`harmonize_dem()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_dem.md)).

- streams_file:

  Optional path to stream lines, such as the result of
  [`harmonize_streams()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_streams.md).

- weight:

  `"roughness"` (Cavalli et al. 2013), `"none"` (W = 1 everywhere), or a
  path to a raster on the same grid with values in (0, 1\], such as one
  from
  [`cover_weight()`](https://joelwise92.github.io/watershedharmonize/reference/cover_weight.md)
  or
  [`disturbance_weight()`](https://joelwise92.github.io/watershedharmonize/reference/disturbance_weight.md).
  Higher values mean less impedance (better connected).

- stream_buffer_m:

  Distance from a mapped stream within which cells count as stream
  cells. Defaults to one cell.

- window:

  Size of the roughness window, in cells.

- eps:

  Elevation added per cell across filled depressions, in meters.

- out_dir:

  Folder for the rasters.

## Value

A named vector of three paths, `<layer>_<HUC12>_<resolution>m.tif`: `ic`
(the index), `ic_weight` (the weighting factor used), and
`flow_acc_dinf` (D-infinity contributing area, km2).

## Details

\$\$IC = \log\_{10}(D\_{up} / D\_{dn})\$\$ \$\$D\_{up} = \bar{W} \bar{S}
\sqrt{A}, \quad D\_{dn} = \sum_i d_i / (W_i S_i)\$\$

where \\A\\ is the upslope contributing area (m2), \\\bar{W}\\ and
\\\bar{S}\\ are the mean weighting factor and slope over it, and the sum
runs along the downslope path from the cell to the target, with \\d_i\\
the path length through each cell. Higher (less negative) IC means
better connected.

Following Cavalli et al. (2013):

- The DEM is filled (as in
  [`terrain_layers()`](https://joelwise92.github.io/watershedharmonize/reference/terrain_layers.md));
  upslope area and means use D-infinity routing (Tarboton 1997), and the
  downslope path uses D8.

- Slope (m/m) is bounded to 0.005-1, so flat and near-vertical cells do
  not produce infinite or misleading values.

- The default weighting factor is surface roughness: the standard
  deviation, in a 5 x 5 window, of the DEM minus its 5 x 5 mean, scaled
  as \\W = 1 - RI / RI\_{max}\\ and bounded below at 0.001.

**Targets.** Paths end at stream cells: the NHD streams rasterized onto
the grid and widened by `stream_buffer_m`, so a DEM flow path running
beside a mapped stream still reaches it. Stream cells themselves get no
IC (NA). Paths that never reach a stream end where they leave the
watershed; the share of the watershed in that situation is reported.
Without `streams_file`, the targets are the watershed's outlets.

IC is relative: compare values within a watershed, or across watersheds
computed the same way, not to absolute thresholds.

## References

Borselli, L., Cassi, P., and Torri, D. (2008). Prolegomena to sediment
and flow connectivity in the landscape: a GIS and field numerical
assessment. Catena 75, 268-277.
[doi:10.1016/j.catena.2008.07.006](https://doi.org/10.1016/j.catena.2008.07.006)

Cavalli, M., Trevisani, S., Comiti, F., and Marchi, L. (2013).
Geomorphometric assessment of spatial sediment connectivity in small
Alpine catchments. Geomorphology 188, 31-41.
[doi:10.1016/j.geomorph.2012.05.007](https://doi.org/10.1016/j.geomorph.2012.05.007)

Tarboton, D. G. (1997). A new method for the determination of flow
directions and upslope areas in grid digital elevation models. Water
Resources Research 33, 309-319.
[doi:10.1029/96WR03137](https://doi.org/10.1029/96WR03137)

## Examples

``` r
if (FALSE) { # \dontrun{
ic <- connectivity_index(dem_final, streams_file = streams_final)
terra::plot(terra::rast(ic[["ic"]]))
} # }
```
