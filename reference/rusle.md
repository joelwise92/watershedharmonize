# Soil loss with the Revised Universal Soil Loss Equation (RUSLE)

Estimates average annual soil loss from sheet and rill erosion, A = R x
K x LS x C x P (Renard et al. 1997), on the common grid, in metric
units: A in t/ha/yr. Every factor is written as its own raster, so each
can be checked, mapped, or swapped.

## Usage

``` r
rusle(
  dem_file,
  k_file,
  r_factor,
  c_factor = NULL,
  landcover_file = NULL,
  c_table = rusle_c_template(),
  p_factor = 1,
  k_units = c("us", "si"),
  routing = c("dinf", "d8"),
  max_slope_length_m = 300,
  eps = 0.001,
  out_dir = "4_product/data"
)
```

## Arguments

- dem_file:

  Path to the harmonized DEM.

- k_file:

  Path to the K-factor raster on the same grid.

- r_factor:

  R as a number or a raster path.

- c_factor:

  C as a number or a raster path; leave `NULL` to use `landcover_file`.

- landcover_file:

  Path to a land cover raster (NLCD classes) for C, looked up in
  `c_table`.

- c_table:

  Table with columns `code` and `c`, by default
  [`rusle_c_template()`](https://joelwise92.github.io/watershedharmonize/reference/rusle_c_template.md).

- p_factor:

  P as a number or a raster path.

- k_units:

  `"us"` if K is in US customary units (as SSURGO gives it), `"si"` if
  already metric.

- routing:

  `"dinf"` or `"d8"` flow for the contributing area.

- max_slope_length_m:

  Largest contributing area per unit width (about the slope length) used
  in LS.

- eps:

  Height step used when filling depressions; see
  [`terrain_layers()`](https://joelwise92.github.io/watershedharmonize/reference/terrain_layers.md).

- out_dir:

  Folder for the rasters.

## Value

A named vector of raster paths, named after the DEM: `rusle_r`,
`rusle_k`, `rusle_ls`, `rusle_c`, `rusle_p`, and `rusle_a` (soil loss,
t/ha/yr).

## Details

- **R**, rainfall erosivity (MJ mm / ha / h / yr): a number for the
  whole watershed, or a raster such as
  [`rusle_r_from_precip()`](https://joelwise92.github.io/watershedharmonize/reference/rusle_r_from_precip.md)
  makes from annual precipitation.

- **K**, soil erodibility: the `soil_kw` raster from
  [`harmonize_soils()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_soils.md),
  converted from US customary units (times 0.1317) to t ha h / (ha MJ
  mm). Cells with no K (rock outcrop, water) get no soil loss estimate.

- **LS**, slope length and steepness, from the DEM by the unit
  contributing area method (Moore and Burch 1986): (As / 22.13)^0.4 x
  (sin b / 0.0896)^1.3, with As the specific catchment area from
  D-infinity (or D8) flow on the depression-filled DEM, capped at
  `max_slope_length_m`. RUSLE describes hillslopes, not channels, and
  the cap keeps flow accumulating down a valley from being treated as
  one very long slope.

- **C**, cover-management: a number, a C raster (such as one from
  [`disturbance_weight()`](https://joelwise92.github.io/watershedharmonize/reference/disturbance_weight.md)),
  or land cover classes looked up in a table (see
  [`rusle_c_template()`](https://joelwise92.github.io/watershedharmonize/reference/rusle_c_template.md)).

- **P**, support practice: 1 (none) by default.

RUSLE gives long-term averages for hillslopes; it does not route
sediment to streams (see
[`connectivity_index()`](https://joelwise92.github.io/watershedharmonize/reference/connectivity_index.md)
for that), does not estimate gully, channel, or mass-wasting erosion,
and was built from rainfall on agricultural plots. In snow-dominated
mountains much of the runoff comes from snowmelt, which R from rainfall
leaves out. The default C values are rough and uncalibrated. Treat the
results as relative: which slopes are likely to lose more soil than
others.

## References

Renard, K. G., et al. (1997). Predicting soil erosion by water: a guide
to conservation planning with the Revised Universal Soil Loss Equation
(RUSLE). USDA Agriculture Handbook 703.

Moore, I. D., and Burch, G. J. (1986). Physical basis of the
length-slope factor in the Universal Soil Loss Equation. Soil Science
Society of America Journal, 50, 1294-1298.

## Examples

``` r
if (FALSE) { # \dontrun{
r <- rusle_r_from_precip(precip_normal_file, out_file = "4_product/data/rusle_r_source.tif")
rusle(dem_final, soils_final[["soil_kw"]], r_factor = r,
      landcover_file = landcover_final[["land_cover_2024"]])
} # }
```
