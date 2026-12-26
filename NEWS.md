# watershedharmonize 0.2.0

A large release: more than a dozen new data sources, terrain and stream
metrics, road and stream analysis, summaries across watersheds, two models
(RUSLE soil loss and post-fire debris-flow likelihood), sediment
connectivity with weights you set, whole-HUC10 and HUC8 builds, and
metadata written into every file.

## Building watersheds

* Added `build_watershed()`, which runs every step for one HUC12 (downloads,
  harmonizing, catalog, dictionary, optional EML, and a map), and
  `build_watersheds()`, which runs many in one project, keeps going when one
  fails, and saves a summary table. `huc12s_in()` lists the HUC12s inside a
  HUC8 or HUC10. A layer that fails (such as rainfall outside Atlas 14) is
  recorded and the others continue.
* `build_layer_catalog()` now matches each layer to the log entry that lists
  all of its raw files, so watersheds sharing a download get their own entry.
* `build_watersheds()` gains `workers` to build several watersheds at once,
  each in its own R process. Downloads now land whole (written to a
  temporary file, then moved into place), and each worker logs to its own
  copy of the retrieval log, merged into the project log afterwards.

## Whole HUC10s and HUC8s

* `get_watershed()`, `build_watershed()`, and `build_watersheds()` accept a
  10- or 8-digit code to build a whole HUC10 or HUC8 as one watershed, so
  flow accumulation and connectivity run through the entire unit instead of
  stopping at HUC12 boundaries. A HUC10 at 10 m (about 4-6 million cells)
  takes roughly 5-10 minutes each for terrain and connectivity and under
  2 GB of memory; a HUC8 gets a warning suggesting `resolution_m = 30`.
* HUC10 and HUC8 boundaries, which the WBD gives no downstream code, get an
  empty `downstream_huc12`, and messages, map titles, and EML name the
  right level ("HUC10 1003010308").
* Tested on Tenderfoot Creek, Montana (HUC10 1003010308, 282 km2): its area
  and drainage density equal the area-weighted sums of its three HUC12s.

## New data sources

* Added stream gauges and discharge from the USGS Water Data APIs (through
  the new `read_waterdata_*()` functions in dataRetrieval, an optional
  dependency): `get_gauges()` finds gauges with daily mean discharge in or
  near a watershed, `get_streamflow()` downloads all of them in one request,
  `harmonize_gauges()` and `harmonize_streamflow()` tidy them (m3/s).
  `build_watershed(layers = c(..., "gauges"), gauge_buffer_m = )` builds
  them; maps can show gauges. Rate-limit errors point to a free USGS API key
  (`API_USGS_PAT`).
* Added land cover: `get_landcover()` downloads USGS Annual NLCD (land cover
  or fractional impervious surface, any year from 1985 on, the latest by
  default). It tries the MRLC Web Coverage Service first and, if that
  fails, reads the watershed's window from the Source Cooperative public copy
  of the USGS Cloud-Optimized GeoTIFF mosaics (Collection 1.1, 1985-2024);
  `source` picks one. The log records which was used. `harmonize_landcover()`
  grids it and tabulates class areas per year. `build_watershed()` builds
  the latest year by default (`landcover_years`). `nlcd_classes_path()` gives
  the 16 classes.
* Land cover and land manager rasters now carry their class and manager
  names (in a `.tif.aux.xml` companion file), so maps label them by name.
* Added climate: `get_climate()` downloads daily gridMET (1979 on) or monthly
  TerraClimate (1950 on, with water balance variables) for a box around a
  watershed from the University of Idaho THREDDS server, checking each
  variable's dates against the server's own description and each file's
  number of days or months. `harmonize_climate()` writes a watershed-average
  table (cells weighted by their area inside the watershed; temperatures in
  degrees C) and, for a period of whole years, mean maps on the common grid.
  `climate_variables_path()` lists the variables. `build_watershed()` builds
  them with the opt-in layers `"climate_gridmet"` and `"climate_terraclimate"`.
* Added fire: `get_fires()` downloads MTBS burned area boundaries for every
  fire touching a watershed (USDA Forest Service map service) and, for each
  fire year, the 30 m MTBS thematic burn severity (Forest Service image
  service on GeoPlatform, one year at a time). `harmonize_fires()` clips the
  perimeters and adds each fire's area inside the watershed, grids severity
  with class names, and tabulates class areas by year.
  `mtbs_severity_classes_path()` lists the codes. `build_watershed()` builds
  them with the opt-in layer `"fire"`.
* Added SNOTEL: `get_snotel()` finds NRCS SNOTEL stations within a distance
  of a watershed (30 km by default) and downloads their daily snow water
  equivalent, snow depth, precipitation, and temperature from the NRCS Air
  and Water Database REST API; `harmonize_snotel()` reprojects the stations
  and combines the records in one table in metric units.
  `snotel_elements_path()` lists the elements. `build_watershed()` builds
  them with the opt-in layer `"snotel"`. The package now imports jsonlite.
* Added waterbodies: `get_waterbodies()` downloads NHDPlus HR waterbodies
  touching a watershed, querying the map service directly so timeouts are
  reported as errors, not as "no waterbodies"; `harmonize_waterbodies()`
  clips them and adds each one's area inside the watershed and its feature
  type name (`nhd_waterbody_types_path()`). `build_watershed()` builds them
  with the opt-in layer `"waterbodies"`.
* Added wetlands: `get_wetlands()` downloads National Wetlands Inventory
  polygons touching a watershed (USFWS map service, paged at 500 features);
  `harmonize_wetlands()` clips them, adds each polygon's area inside the
  watershed, and splits the Cowardin code into system, class, and water
  regime with names (`nwi_codes_path()`). `build_watershed()` builds them
  with the opt-in layer `"wetlands"`.
* Added dams: `get_dams()` downloads National Inventory of Dams records
  inside a watershed or within a distance of it (USACE map service; owner
  types only, never owner names); `harmonize_dams()` converts heights,
  storage, areas, and discharge to metric. `build_watershed()` builds them
  with the opt-in layer `"dams"`.
* Added geology: `get_geology()` downloads USGS State Geologic Map
  Compilation units touching a watershed (the ScienceBase copy of the
  SGMC feature service, with the USGS energy program copy as a fallback;
  the energy program copy began refusing public requests in December 2026); `harmonize_geology()` clips them,
  merges each map unit's pieces, and adds area and percent of the
  watershed. `build_watershed()` builds them with the opt-in layer
  `"geology"`.
* Added water quality: `get_water_quality()` finds Water Quality Portal
  sites inside a watershed (or within a distance) and downloads their
  physical and chemical results from the WQX 3.0 services, which include
  USGS data after March 2024; requests go by site ID in small groups and are
  retried, because WQX 3.0 sometimes stops partway.
  `harmonize_water_quality()` makes a long results table (units as
  reported, quality-control samples flagged) and a summary by
  characteristic. `build_watershed()` builds them with the opt-in layer
  `"water_quality"`.
* Added land ownership: `get_ownership()` (USGS PAD-US fee-manager areas)
  and `harmonize_ownership()` (a clipped vector layer covering the whole
  watershed, with uncovered ground labeled "Private or unknown", plus a
  manager raster on the common grid and a legend with areas).
  `build_watershed()` builds it by default.
* Added two more road sources, each its own layer: `get_roads_tiger()`
  (Census TIGER/Line roads for every county the watershed touches, vehicle
  classes by default) and `get_roads_blm()` (BLM Ground Transportation
  Linear Features). `harmonize_roads()` gains `prefix` for their file names,
  and `build_watershed()` builds both by default. Maps draw all road layers.

## Terrain and stream metrics

* Added `terrain_layers()`: filled DEM (Planchon-Darboux), slope (m/m), D8
  flow direction, and contributing area (km2) from the harmonized DEM, in
  plain R. These have crosswalk rows, so the data dictionary and EML
  describe them, with flow-direction codes listed in the EML.
* New terrain and stream metrics, all from the harmonized DEM:
  `watershed_metrics()` (area, perimeter, basin length, elongation,
  circularity, form factor, relief, relief ratio, hypsometric integral and
  curve, mean slope, stream length, drainage density, highest stream order);
  `surface_layers()` (aspect, and total, profile, and plan curvature);
  `wetness_index()` (topographic wetness index, D-infinity or D8);
  `stream_distance_layers()` (height above nearest drainage and flow-path
  distance to the stream); and `delineate_catchments()` (the area draining
  to each of any set of points, snapped to the stream). Their columns are in
  the crosswalk, so the data dictionary and EML describe them.

## Roads and streams

* New `road_stream_crossings()` finds every point where a road crosses a
  stream, with the road's name and ID and the stream's name, order, flow
  class (perennial, intermittent, ephemeral), and drainage area; roads that
  run along a stream are reported once as an overlap. New `road_density()`
  gives road length per area for the whole watershed and within set
  distances of streams (30 and 100 m by default), plus crossings per km of
  stream, one row per road layer.

## Summaries

* New `zonal_summary()` summarizes any rasters over the watershed, over bands
  within set distances of the streams (riparian buffers), and over the zones
  of any polygon layer, such as land manager or owner from PAD-US: mean,
  standard deviation, and quartiles for continuous rasters, and the area
  and percent of each class for labeled ones (land cover, burn severity).
* New `compare_watersheds()` gathers each watershed's
  `watershed_metrics()`, `road_density()`, and `zonal_summary()` tables into
  one table with a row per watershed: shape and relief, road density and
  crossings for each road layer, raster means, the percent of each land
  cover or severity class, and the percent of each land manager type.
  `road_density()` and `zonal_summary()` now name their tables after the HUC
  by default (`road_density_<HUC>.csv`, `zonal_summary_<HUC>.csv`), so
  `compare_watersheds()` finds them.

## Sediment connectivity

* Added `connectivity_index()`: the index of sediment connectivity of
  Borselli et al. (2008) as adapted by Cavalli et al. (2013), with
  D-infinity upslope area (Tarboton 1997), D8 downslope paths to the NHD
  streams, bounded slope, and a roughness, uniform, or user-supplied
  weighting factor. Also writes the weight and the D-infinity contributing
  area.
* Added weight helpers for `connectivity_index()`: `cover_weight()` (from
  canopy cover, with user-set end points) and `disturbance_weight()` (a
  C-factor style weight from disturbance type, severity, and years since,
  using a table you fill in from `disturbance_weight_template()`; the
  package ships no C values).

## Models

* New `rusle()` estimates average annual soil loss with the Revised
  Universal Soil Loss Equation on the common grid, writing R, K, LS, C, P,
  and soil loss as separate rasters. K comes from SSURGO, LS from the DEM by
  the unit contributing area method, and C from land cover with a starting
  table (`rusle_c_template()`) or from any C raster, such as one from
  `disturbance_weight()`. `rusle_r_from_precip()` estimates R from annual
  precipitation, such as the gridMET normals.
* New `debris_flow_likelihood()` applies the USGS M1 post-fire debris-flow
  model (Staley et al. 2017) to each stream segment's catchment, using MTBS
  burn severity, SSURGO KF-factor, and slope: likelihood and USGS class for
  design storms, and the rainfall at which likelihood reaches 50 %. dNBR is
  estimated from severity classes unless a dNBR raster is given.

## Maps

* `plot_watershed()` can draw more layers: `background` (any raster in place
  of the elevation colors, with a class legend or color bar), `geology_file`,
  `wetlands_file`, `waterbodies_file`, `fires_file` (labeled perimeters),
  `dams_file`, and `snotel_file`. The legend lists only layers with
  something on the map, goes to the right of the map by default (beside a
  color bar or under a list of classes) with the north arrow and scale bar
  in the map's emptiest corners; `legend_pos = "below"` or a corner name
  places it elsewhere. Without `background_title`, the legend title is made
  from the file name (such as "Land cover 2024"). `palette` recolors the
  background or elevation (an `hcl.colors()` palette name, a vector of
  colors, or for classes a vector named by class), and `colors` recolors
  individual layers; both keep the defaults when left out. `fire_labels =
  "legend"` names each fire in the legend in its own color instead of on the
  map (`"none"` for no names). `scale_bar`, `north_arrow`, and
  `raster_legend` can each be turned off, and its entries are returned as attribute
  `"legend"`. Land cover and burn severity backgrounds use the standard NLCD
  and MTBS colors. The title sits above the map's left edge, clear of a
  color bar's title.
* `plot_watershed()` gains `rev_palette` (run a palette the other way) and
  `zlim` (cap the colors of a skewed raster; the legend says so). Long
  color-bar titles wrap, the legend below a map stays on the page, and the
  newer layers get readable legend titles ("Soil loss (t/ha/yr)",
  "Wetness index (TWI)").
* Added `plot_watershed()`: one map of elevation over a hillshade with the
  boundary, streams (thicker for higher Strahler order), and roads, a scale
  bar, and a north arrow; drawn in the plot window or saved as a PNG.

## Metadata

* New `embed_metadata()` writes each layer's description, units, source,
  retrieval date, processing, and package version into its GeoTIFF (TIFF
  tags) or GeoPackage (layer description and metadata items), so a file
  copied on its own still says what it is; QGIS and ArcGIS show these items.
  `build_watershed()` runs it after the data dictionary.
* The data dictionary and EML now describe CSV tables.
* Crosswalk rows can use `{year}` for layers with one variable per year.
* Crosswalk rows can use `{period}` (two years) as well as `{year}`.
* The layer catalog reads NetCDF files (gridMET, TerraClimate) as rasters
  and CSV files as tables, and records anything else as a file instead of
  stopping a build.
* Added `codemeta.json`, software metadata for Zenodo and other indexes,
  written from DESCRIPTION by `dev/codemeta.R`.

## Utilities

* New `check_services()` sends one small request to each data service and
  reports which are up, so an outage is known before a long build.
* New `cite_data()` lists the citation for every dataset in a layer catalog
  (with DOIs and retrieval dates) as text, Markdown, or BibTeX, plus the
  package itself.

## Other changes

* `get_soils()` now puts the HUC12 in the names of its two metadata tables
  (`ssurgo_survey_areas_<HUC12>.csv`, `ssurgo_mapunits_<HUC12>.csv`), so
  watersheds in one project no longer overwrite each other's.
* Provider metadata downloads now share the package's retrying downloader.

# watershedharmonize 0.1.1

* README: install `remotes` first, build the vignette on install, and an
  R-CMD-check badge (Windows, macOS, and Linux on GitHub Actions).
* Vignette: editing `eml_settings.yml` is now its own step before
  `build_eml()`, and the setup says to work in a project folder of its own.
* `.gitignore` and `.Rbuildignore` exclude the data folders and
  `eml_settings.yml`, so a test run inside the package folder can't be
  committed or built into the package.

# watershedharmonize 0.1.0

First public release. Every function was checked against the LRES 511
watershed pipeline on Upper Tenderfoot Creek, MT (HUC12 100301030801):
each layer's grid and values are identical.

* **Watershed:** `find_huc12()`, `get_watershed()`, `harmonize_watershed()`.
* **Elevation:** `get_dem()`, `dem_tile_info()`, `make_template()`,
  `harmonize_dem()` (USGS 3DEP 1/3 arc-second, on a shared 10 m grid in
  EPSG:5070).
* **Streams:** `get_streams()`, `harmonize_streams()` (NHDPlus HR).
* **Roads:** `get_roads()`, `harmonize_roads()` (USFS National Forest System
  roads).
* **Soils:** `get_soils()`, `soil_k_by_mapunit()`, `harmonize_soils()`
  (SSURGO K-factors).
* **Rainfall:** `get_precip()`, `harmonize_precip()`,
  `atlas14_volumes_path()` (NOAA Atlas 14 intensity for any return period
  and duration).
* **Forest:** `get_forest()`, `harmonize_forest()` (LANDFIRE canopy cover
  and height).
* **Disturbance:** `get_disturbance()`, `harmonize_disturbance()`,
  `landfire_dist_products_path()`, `dist_type_groups_path()` (LANDFIRE
  Annual Disturbance for any year range).
* **Attributes:** `harmonize_attributes()`, `crosswalk_path()`.
* **Provenance and metadata:** `log_retrieval()`, `describe_layer()`,
  `processing_notes()`, `build_layer_catalog()`, `build_data_dictionary()`,
  `build_eml()`, `eml_settings_template()`.
* Vignette: `vignette("watershedharmonize")`.

Downloads are reused when present, retried after pauses when a service does
not respond, and stop with a message naming the service when it is down. The
LANDFIRE email is read from `LANDFIRE_EMAIL` and never written to any file.

# watershedharmonize 0.0.0.9011

* Added the vignette "Getting started: one watershed, start to finish"
  (`vignette("watershedharmonize")`), which builds the full dataset and its
  metadata for Upper Tenderfoot Creek, MT.

# watershedharmonize 0.0.0.9010

* Added metadata: `build_layer_catalog()` (source, version, checksum, and
  processing for each layer), `build_data_dictionary()` (every variable with
  its units, description, and actual range), and `build_eml()` (schema-valid
  EML with checksums, NoData codes, severity code lists, custom units, and an
  optional change history). Helpers: `describe_layer()`, `processing_notes()`,
  and `eml_settings_template()`. EML and yaml are optional; only
  `build_eml()` needs them.

# watershedharmonize 0.0.0.9009

* `get_disturbance()`: the attribute-table address moved from the argument
  list into the help page (`tables_url = NULL` uses it), so the usage line
  fits the PDF manual.

# watershedharmonize 0.0.0.9008

* Added disturbance: `get_disturbance()` (LANDFIRE Annual Disturbance for any
  year range, in batches, with the attribute tables for every year) and
  `harmonize_disturbance()` (last harvest, fire, and insect year, number of
  disturbed years, and last severity, plus a table of every code used). The
  product-name and type-group tables are installed with the package; see
  `landfire_dist_products_path()` and `dist_type_groups_path()`.

# watershedharmonize 0.0.0.9007

* Added forest: `get_forest()` (LANDFIRE products through rlandfire, by
  default 2024 canopy cover and height) and `harmonize_forest()` (nearest
  neighbor onto the common grid, height in meters). The LANDFIRE email comes
  from `email` or the `LANDFIRE_EMAIL` environment variable and is never
  written to the request record or the log.

# watershedharmonize 0.0.0.9006

* Added rainfall: `get_precip()` (NOAA Atlas 14 partial duration grids for
  any return period and durations, with NOAA's point table as a check) and
  `harmonize_precip()` (intensity in mm/hr on the common grid). The volume
  table is installed with the package; see `atlas14_volumes_path()`.
  Durations without a crosswalk row get the factor 0.0254 / hours.

# watershedharmonize 0.0.0.9005

* Added soils: `get_soils()` (SSURGO map unit polygons and horizon records
  from NRCS Soil Data Access, via soilDB), `soil_k_by_mapunit()`, and
  `harmonize_soils()`, which grids whole-soil K, fine-earth K, and percent
  of each map unit without K. Map unit keys are checked before they go into
  a query.

# watershedharmonize 0.0.0.9004

* Provider metadata now downloads with a 5-minute time limit instead of R's
  60-second default (the USFS road metadata page can be slow). A failed
  metadata download gives one warning and leaves no partial file.

# watershedharmonize 0.0.0.9003

* Added roads: `get_roads()` (USFS National Forest System roads from the EDW
  map service, in pages with retries) and `harmonize_roads()`. A watershed
  with no forest roads gets an empty layer with every column. Their
  attributes use the `"roads"` rows of the default crosswalk.

# watershedharmonize 0.0.0.9002

* Added streams: `get_streams()` (NHDPlus HR network flowlines, queried in
  tiles with retries) and `harmonize_streams()`. Their attributes use the
  `"streams"` rows of the default crosswalk.
* The tiling, retry, and clipping steps are now separate internal functions,
  so they are tested without contacting the service.

# watershedharmonize 0.0.0.9001

* Added the watershed boundary: `get_watershed()` and `harmonize_watershed()`.
* Added attribute harmonization: `harmonize_attributes()` with the default
  crosswalk in `inst/extdata/crosswalk.csv` (`crosswalk_path()`). Users can
  pass their own crosswalk to keep fields the default drops.
* Changed from the pipeline versions: `get_watershed()` takes the HUC12 code
  instead of the config and checks it is 12 digits given as text;
  `harmonize_attributes()` takes `layer` second and the crosswalk as an
  optional argument; an unknown layer name now stops instead of writing an
  empty layer.

# watershedharmonize 0.0.0.9000

* First functions, moved from the LRES 511 watershed pipeline
  (github.com/joelwise92/lres511-watershed-pipeline):
  `find_huc12()`, `get_dem()`, `dem_tile_info()`, `harmonize_dem()`,
  `make_template()`, and `log_retrieval()`.
* Changed from the pipeline versions: file locations and grid settings are
  now arguments (with the pipeline's folders as defaults) rather than fixed
  paths and a config list. `harmonize_dem()` takes `crs` and `resolution_m`
  instead of `config`.
