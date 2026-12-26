# Build the full dataset for many watersheds

Runs
[`build_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/build_watershed.md)
for each HUC12 in turn, in one shared project folder. A watershed that
fails does not stop the others. Progress is printed as it goes, and a
summary table is saved to `4_product/build_summary.csv`.

## Usage

``` r
build_watersheds(
  huc12s,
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
  workers = 1
)
```

## Arguments

- huc12s:

  HUC12 codes, as text; for example, the `huc12` column of
  [`huc12s_in()`](https://joelwise92.github.io/watershedharmonize/reference/huc12s_in.md).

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

- workers:

  Number of watersheds to build at once, each in its own R process.
  Downloads are mostly waiting on servers, so 2 to 4 workers often
  finish a batch several times faster; more can overload a service
  (several allow only a few requests at once) or run out of memory,
  since each worker holds its own rasters (about 1 GB for a HUC12 at 10
  m, more for a HUC10). With more than one worker, each watershed's
  progress messages go to `1_input/logs/build_<code>.txt` instead of the
  console. Needs the package installed (not just loaded with
  `devtools::load_all()`).

## Value

The summary table, invisibly: one row per HUC12 with `status`
(`complete`, `partial`, or `failed`), the layers that failed, the error
message, and the minutes taken.

## Details

Because downloads already on disk are reused, the simplest way to finish
after outages is to run the same call again: only what is missing is
downloaded. Shared downloads (NOAA rainfall grids and the LANDFIRE
disturbance tables) are downloaded once for all watersheds.

## Examples

``` r
if (FALSE) { # \dontrun{
basin <- huc12s_in("10030103")
summary <- build_watersheds(basin$huc12, project_dir = "smith_river")
} # }
```
