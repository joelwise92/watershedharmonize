# Post-fire debris-flow likelihood (USGS M1 model)

Estimates the likelihood of a debris flow from each stream segment's
catchment in a design storm, with the M1 model of Staley et al. (2017)
that the USGS uses for post-fire hazard assessments in the western
United States:

## Usage

``` r
debris_flow_likelihood(
  dem_file,
  streams_file,
  severity_file,
  kf_file,
  rainfall_mm = c(6, 10),
  duration = 15,
  dnbr_file = NULL,
  dnbr_by_class = c(`0` = 0, `1` = 50, `2` = 185, `3` = 465, `4` = 800, `5` = 0),
  eps = 0.001,
  out_file = "4_product/data/debris_flow.gpkg"
)
```

## Arguments

- dem_file:

  Path to the harmonized DEM.

- streams_file:

  Path to the stream segments (one line per segment).

- severity_file:

  Path to an MTBS burn severity raster (classes 0-6, as
  [`harmonize_fires()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_fires.md)
  writes) on the DEM's grid.

- kf_file:

  Path to the KF-factor raster (`soil_kf` from
  [`harmonize_soils()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_soils.md))
  on the DEM's grid.

- rainfall_mm:

  Design storm peak rainfall accumulations in mm over `duration`
  minutes, one likelihood column each. The defaults, 6 and 10 mm in 15
  minutes, are 24 and 40 mm/h, intensities often used in USGS
  assessments.

- duration:

  Rainfall duration in minutes: 15, 30, or 60.

- dnbr_file:

  Optional dNBR raster on the DEM's grid (raw dNBR, not divided by
  1000).

- dnbr_by_class:

  dNBR assumed for each MTBS severity code when `dnbr_file` is not
  given.

- eps:

  Height step used when filling depressions; see
  [`terrain_layers()`](https://joelwise92.github.io/watershedharmonize/reference/terrain_layers.md).

- out_file:

  Path of the GeoPackage to write.

## Value

The path of `out_file`: the stream segments with their attributes and
`area_km2`, `pct_mod_high` (percent of the catchment burned at moderate
or high severity), `T`, `F`, `S`, `dnbr_source`, `edge_catchment`, then
for each design storm `p_<R>mm` and `class_<R>mm`, and `r50_mm`.

## Details

p = e^X / (1 + e^X), with X = B + Ct T R + Cf F R + Cs S R

where R is the peak rainfall accumulation (mm) over 15, 30, or 60
minutes, and for the catchment draining to each segment:

- T, the proportion with both moderate or high burn severity and slope
  of at least 23 degrees;

- F, the mean dNBR / 1000;

- S, the mean KF-factor (fine-earth soil erodibility).

B, Ct, Cf, and Cs are the published coefficients for the chosen
duration. For each segment the function also gives the rainfall at which
the likelihood reaches 50 % (`r50_mm`), solved from the same equation,
and the USGS likelihood class (0-20, 20-40, 40-60, 60-80, 80-100 %).

**dNBR.** MTBS burn severity comes as classes. Give `dnbr_file` (the
differenced Normalized Burn Ratio, such as from an MTBS fire bundle or a
BAER assessment) for the real values; otherwise each class gets a
typical dNBR from `dnbr_by_class` (by default the middle of the usual
dNBR range for the class), and `dnbr_source` in the output says the
values are estimated. Moderate and high severity for T come from the
severity classes either way.

**Limits.** The model was fitted to debris flows in the first year or
two after fire, mostly in southern California, and is applied across the
western United States. Catchments are routed by D8 flow on the
depression-filled DEM, so they stop at the DEM's edge. Segments fed from
upstream watersheds have only part of their catchment, and are flagged
in `edge_catchment` (routed area under 90 % of NHD's drainage area, when
the streams have `drainage_area_km2`); build the larger watershed (a
HUC10) to assess them. Results for large catchments (more than about 8
km2) or barely burned ones are less meaningful; `area_km2` and
`pct_mod_high` let you leave them out.

## References

Staley, D. M., et al. (2017). Prediction of spatially explicit rainfall
intensity-duration thresholds for post-fire debris-flow generation in
the western United States. Geomorphology, 278, 149-162.

## Examples

``` r
if (FALSE) { # \dontrun{
debris_flow_likelihood(dem_final, streams_final,
                       severity_file = fire_final[["fire_severity_2021"]],
                       kf_file = soils_final[["soil_kf"]],
                       out_file = "4_product/data/debris_flow_100301030801.gpkg")
} # }
```
