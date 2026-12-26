# watershedharmonize

<!-- badges: start -->
[![R-CMD-check](https://github.com/joelwise92/watershedharmonize/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/joelwise92/watershedharmonize/actions/workflows/R-CMD-check.yaml)
<!-- badges: end -->

Download public geospatial layers for a watershed in the lower 48 United States (a 12-, 10-, or 8-digit hydrologic unit), record where each came from, and put them on a common grid.

This package holds the functions from the [LRES 511 watershed pipeline](https://github.com/joelwise92/lres511-watershed-pipeline). The pipeline uses them for one study; this package lets any project use them. It covers the watershed boundary, streams, roads (Forest Service, Census, and BLM), land ownership, USGS stream gauges and discharge, Annual NLCD land cover, gridMET and TerraClimate climate, MTBS fire perimeters and burn severity, SNOTEL snow stations, NHD waterbodies, NWI wetlands, National Inventory of Dams, USGS SGMC geology, Water Quality Portal samples, soils, rainfall, forest structure, disturbance history, and the elevation layer, plus terrain and stream metrics (curvature, wetness index, height above nearest drainage, catchments, morphometrics), the index of sediment connectivity, and the layer catalog, data dictionary, and EML metadata.

## Install

```r
install.packages("remotes")   # once, if you don't have it
remotes::install_github("joelwise92/watershedharmonize", build_vignettes = TRUE)
```

To install this exact release, use `"joelwise92/watershedharmonize@v0.2.0"`. If R offers to update other packages during the install, choosing "None" is fine.

On Windows, packages install as prebuilt binaries. On macOS and Linux, `sf` and `terra` may build from source, which needs a compiler and the GDAL, GEOS, and PROJ libraries.

## Example

For a full walk-through, including setup and metadata, see the [Getting started article](https://joelwise92.github.io/watershedharmonize/articles/watershedharmonize.html) (`vignette("watershedharmonize")` after installing with `build_vignettes = TRUE`).

```r
library(watershedharmonize)

# Which HUC12 contains this point? (longitude first)
find_huc12(lon = -110.93, lat = 46.93)
#>          huc12                         name states areasqkm
#> 1 100301030801 Upper Tenderfoot Creek ...      MT   105.73

# Download its boundary, reproject it, and rename its attributes
ws_raw <- get_watershed("100301030801")
ws     <- harmonize_attributes(harmonize_watershed(ws_raw), "watershed_boundary")

# Download its NHDPlus HR streams, clip them, and rename their attributes
streams <- harmonize_attributes(harmonize_streams(get_streams(ws_raw), ws_raw), "streams")

# Download its National Forest System roads, clip them, and rename their attributes
roads <- harmonize_attributes(harmonize_roads(get_roads(ws_raw), ws_raw), "roads")

# Download its SSURGO soils and grid their erodibility (K-factor)
soil_rasters <- harmonize_soils(get_soils(ws_raw), ws_raw)

# Download its 2-year rainfall grids (30 min, 1 h, 6 h) and convert them to intensity
precip_rasters <- harmonize_precip(get_precip(ws_raw), ws_raw)

# Download LANDFIRE canopy cover and height (needs LANDFIRE_EMAIL; see ?get_forest)
forest_rasters <- harmonize_forest(get_forest(ws_raw), ws_raw)

# Download LANDFIRE annual disturbance 1999-2025 and summarize it per cell
dist_rasters <- harmonize_disturbance(get_disturbance(ws_raw), ws_raw)

# Download its 10 m DEM and put it on the common grid:
# EPSG:5070, 10 m cells snapped to whole multiples
dem_raw <- get_dem(ws_raw)
dem     <- harmonize_dem(dem_raw, ws_raw, crs = 5070, resolution_m = 10)
```

Every download is recorded in a retrieval log (`1_input/retrieval_log.csv` by default) with its source, version, date, and MD5 checksum.

## Functions

| Function | What it does |
| --- | --- |
| `find_huc12()` | The HUC12 that contains a point |
| `get_watershed()` | Download a HUC12, HUC10, or HUC8 boundary from the Watershed Boundary Dataset |
| `harmonize_watershed()` | Reproject the boundary to the output coordinate system |
| `harmonize_attributes()` | Rename and convert a vector layer's attributes with a crosswalk |
| `crosswalk_path()` | The package's default crosswalk, to read or copy and edit |
| `get_streams()` | Download NHDPlus HR network flowlines, in tiles with retries |
| `harmonize_streams()` | Clip the flowlines to the watershed in the output coordinate system |
| `get_waterbodies()` | Download NHDPlus HR lakes, ponds, reservoirs, and wetlands touching a watershed |
| `harmonize_waterbodies()` | Clip them, add area inside the watershed and type names, and rename attributes |
| `get_wetlands()` | Download National Wetlands Inventory polygons touching a watershed |
| `harmonize_wetlands()` | Clip them, add area inside the watershed, and decode Cowardin codes into named parts |
| `get_dams()` | Download National Inventory of Dams records in or near a watershed (owner types only, no names) |
| `harmonize_dams()` | Reproject dams and convert heights, storage, areas, and discharge to metric |
| `get_geology()` | Download USGS State Geologic Map Compilation units touching a watershed |
| `harmonize_geology()` | Clip units, merge each unit's pieces, and add area and percent of the watershed |
| `get_water_quality()` | Find Water Quality Portal sites in a watershed and download their results (WQX 3.0, which has current USGS data) |
| `harmonize_water_quality()` | Tidy results into one row per result, flag quality-control samples, and summarize by characteristic |
| `get_roads()` | Download USFS National Forest System roads, in pages with retries |
| `harmonize_roads()` | Clip the roads to the watershed in the output coordinate system |
| `get_roads_tiger()` | Download Census TIGER/Line roads (all jurisdictions) for the counties a watershed touches |
| `get_roads_blm()` | Download BLM roads, primitive roads, and trails, in pages with retries |
| `get_ownership()` | Download USGS PAD-US land ownership and management areas |
| `harmonize_ownership()` | Clip ownership to the watershed (uncovered ground = private or unknown) and grid the land manager |
| `get_gauges()` | Find USGS stream gauges with daily discharge in or near a watershed |
| `get_streamflow()` | Download their daily discharge in one request |
| `harmonize_gauges()`, `harmonize_streamflow()` | Reproject gauges; convert discharge to m3/s |
| `get_snotel()` | Find NRCS SNOTEL stations near a watershed and download their daily snow and weather records |
| `harmonize_snotel()` | Reproject the stations; combine their records in one table in metric units |
| `snotel_elements_path()` | The SNOTEL elements available, with their units and conversions |
| `get_landcover()` | Download USGS Annual NLCD land cover or impervious surface for any years since 1985 |
| `harmonize_landcover()` | Put land cover on the common grid and tabulate class areas per year |
| `get_climate()` | Download daily gridMET or monthly TerraClimate climate for a box around a watershed |
| `harmonize_climate()` | Watershed-average climate table, plus period-mean maps on the common grid |
| `climate_variables_path()` | The climate variables available, with their units and defaults |
| `get_fires()` | Download MTBS perimeters of fires touching a watershed and each fire year's burn severity |
| `harmonize_fires()` | Clip perimeters (with area inside the watershed), grid labeled severity, and tabulate it by year |
| `mtbs_severity_classes_path()` | The MTBS burn severity class codes |
| `get_soils()` | Download SSURGO map unit polygons and horizon records from Soil Data Access |
| `soil_k_by_mapunit()` | One K-factor per map unit: first horizon with a value, weighted by component percent |
| `harmonize_soils()` | Grid whole-soil K, fine-earth K, and percent without K, masked to the watershed |
| `get_precip()` | Download NOAA Atlas 14 rainfall frequency grids for any return period and durations |
| `harmonize_precip()` | Convert them to intensity (mm/hr) on the common grid, masked to the watershed |
| `atlas14_volumes_path()` | The table of Atlas 14 volumes and their download folders |
| `get_forest()` | Request LANDFIRE canopy cover and height (or other products) through rlandfire |
| `harmonize_forest()` | Put them on the common grid with nearest neighbor, height in meters |
| `get_disturbance()` | Request LANDFIRE annual disturbance for a range of years, with each year's code table |
| `harmonize_disturbance()` | Last harvest, fire, and insect year, disturbance count, and last severity per cell |
| `landfire_dist_products_path()`, `dist_type_groups_path()` | The disturbance lookup tables |
| `get_dem()` | Download the USGS 3DEP 1/3 arc-second DEM for a watershed, with each tile's metadata |
| `dem_tile_info()` | Source dates and vertical datum of a 3DEP tile |
| `make_template()` | The common grid every layer is aligned to |
| `harmonize_dem()` | Put the DEM on the common grid, masked to the watershed |
| `huc12s_in()` | Every HUC12 inside a HUC8 or HUC10 |
| `build_watershed()` | Every step for one watershed (HUC12, HUC10, or HUC8): all layers, metadata, and a map |
| `check_services()` | Check that every data service is answering before a long build |
| `cite_data()` | Citations (text, Markdown, or BibTeX) for every dataset in a build |
| `build_watersheds()` | `build_watershed()` for many watersheds, in parallel if you like (`workers`), with a summary of what worked |
| `plot_watershed()` | Map the watershed: elevation, hillshade, boundary, streams, and roads |
| `terrain_layers()` | Filled DEM, slope, D8 flow direction, and contributing area from the DEM |
| `surface_layers()` | Aspect, and total, profile, and plan curvature |
| `wetness_index()` | Topographic wetness index, from D-infinity or D8 flow |
| `stream_distance_layers()` | Height above nearest drainage (HAND) and flow-path distance to the stream |
| `delineate_catchments()` | The catchment draining to any point (a gauge, a culvert, a sample site) |
| `road_stream_crossings()` | Points where roads cross streams, with road and stream attributes (flow class, order, drainage area) |
| `road_density()` | Road density for the watershed and within set distances of streams, with crossings per km of stream |
| `zonal_summary()` | Summarize any rasters by watershed, stream buffer, or zone (land manager, geology, fire, your own polygons) |
| `compare_watersheds()` | One row per watershed: morphometrics, road density and crossings, raster means, class and land manager percents |
| `watershed_metrics()` | Area, relief, hypsometric integral, slope, shape ratios, and drainage density |
| `rusle()` | RUSLE soil loss (R x K x LS x C x P) on the common grid, with each factor as its own raster |
| `debris_flow_likelihood()` | Post-fire debris-flow likelihood for each stream segment (USGS M1 model), with the rainfall for a 50 % likelihood |
| `connectivity_index()` | Index of sediment connectivity (Cavalli et al. 2013) to the stream network |
| `cover_weight()`, `disturbance_weight()` | Weighting factors for the connectivity index, from canopy cover or from disturbance history with your own C-factor table |
| `build_layer_catalog()` | One row per layer: source, version, retrieval date, checksum, processing |
| `build_data_dictionary()` | One row per variable: units, description, actual range |
| `build_eml()` | Schema-valid EML metadata (needs the EML and yaml packages) |
| `embed_metadata()` | Write each layer's description, units, and source into its GeoTIFF or GeoPackage |
| `log_retrieval()` | Record a download in the retrieval log |

