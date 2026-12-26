# Build the full dataset for one watershed

Runs every step for one HUC12: downloads each layer, harmonizes it,
builds the layer catalog and data dictionary, writes each layer's
description and source into its GeoTIFF or GeoPackage (see
[`embed_metadata()`](https://joelwise92.github.io/watershedharmonize/reference/embed_metadata.md)),
and optionally builds EML metadata and a map. All files go under
`project_dir` in the usual folders (`1_input/`, `3_incremental/`,
`4_product/`), with the HUC12 in every file name, so many watersheds can
share one project.

## Usage

``` r
build_watershed(
  huc12,
  project_dir = ".",
  layers = c("dem", "streams", "roads", "roads_tiger", "roads_blm", "ownership",
    "landcover", "soils", "precip", "forest", "disturbance"),
  crs = 5070,
  resolution_m = 10,
  gauge_buffer_m = 0,
  landcover_years = NULL,
  climate_start = NULL,
  climate_end = NULL,
  climate_period = NULL,
  email = Sys.getenv("LANDFIRE_EMAIL"),
  eml_settings = NULL,
  code_version = NA_character_,
  map = TRUE,
  log_path = NULL
)
```

## Arguments

- huc12:

  A 12-digit HUC12 code, as text, or a 10- or 8-digit code to build a
  whole HUC10 or HUC8 as one watershed (flow routing and connectivity
  then run through the whole unit). A HUC10 at 10 m is a few million
  cells and needs a few GB of memory; a HUC8 is about ten times that, so
  consider `resolution_m = 30` for one.

- project_dir:

  Folder holding `1_input/`, `3_incremental/`, and `4_product/`.

- layers:

  Layers to build, from `"dem"`, `"streams"`, `"roads"` (Forest
  Service), `"roads_tiger"` (Census), `"roads_blm"` (BLM), `"ownership"`
  (PAD-US), `"landcover"` (Annual NLCD), `"soils"`, `"precip"`,
  `"forest"`, `"disturbance"`, and, if asked for, `"gauges"` (USGS
  gauges and their daily discharge; needs the dataRetrieval package),
  `"fire"` (MTBS perimeters and burn severity), `"snotel"` (NRCS SNOTEL
  stations within 30 km and their daily records), `"waterbodies"`
  (NHDPlus HR lakes, ponds, reservoirs, and wetlands), `"wetlands"`
  (National Wetlands Inventory), `"dams"` (National Inventory of Dams,
  inside the watershed), `"geology"` (USGS State Geologic Map
  Compilation), `"water_quality"` (Water Quality Portal sites and
  results inside the watershed; needs dataRetrieval),
  `"climate_gridmet"` (daily gridMET), and `"climate_terraclimate"`
  (monthly TerraClimate); climate uses each source's default variables
  (see
  [`get_climate()`](https://joelwise92.github.io/watershedharmonize/reference/get_climate.md)).
  The watershed boundary is always built.

- crs:

  EPSG code of the output coordinate system.

- resolution_m:

  Cell size of the common grid in meters.

- gauge_buffer_m:

  With `"gauges"`, distance around the watershed to search for gauges,
  in meters.

- landcover_years:

  With `"landcover"`, years of Annual NLCD land cover; `NULL` for the
  latest year available.

- climate_start, climate_end:

  With climate layers, first and last date or year; `NULL` for the whole
  record. See
  [`get_climate()`](https://joelwise92.github.io/watershedharmonize/reference/get_climate.md).

- climate_period:

  With climate layers, two years for period-mean maps, such as
  `c(1991, 2020)`; `NULL` for no maps. See
  [`harmonize_climate()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_climate.md).

- email:

  Your email address for LANDFIRE requests (forest and disturbance); see
  [`get_forest()`](https://joelwise92.github.io/watershedharmonize/reference/get_forest.md).

- eml_settings:

  Optional settings for
  [`build_eml()`](https://joelwise92.github.io/watershedharmonize/reference/build_eml.md).
  Without them, no EML is written.

- code_version:

  Optional text recorded in the layer catalog, such as a git commit.

- map:

  Save a map of the watershed with
  [`plot_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/plot_watershed.md).

- log_path:

  Retrieval log to record downloads in; by default
  `1_input/retrieval_log.csv` in the project.
  [`build_watersheds()`](https://joelwise92.github.io/watershedharmonize/reference/build_watersheds.md)
  with `workers > 1` gives each watershed its own copy and merges them
  after.

## Value

A list with `huc12`, `files` (the final files, named as in the data
dictionary), `metadata` (paths of the catalog, dictionary, EML, and map
that were written), and `failed` (an error message for each layer that
failed, named by layer).

## Details

If a layer fails (a service is down, or the watershed is outside a
source's coverage, such as NOAA Atlas 14 in Oregon), the error is
recorded and the other layers continue; the metadata then describes the
layers that worked. Downloads already on disk are reused, so running
again after a failure only repeats what is missing.

## See also

[`build_watersheds()`](https://joelwise92.github.io/watershedharmonize/reference/build_watersheds.md)
to run many watersheds.

## Examples

``` r
if (FALSE) { # \dontrun{
result <- build_watershed("100301030801", eml_settings = "eml_settings.yml")
result$failed     # empty if every layer worked
} # }
```
