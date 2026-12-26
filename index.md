# watershedharmonize

Download public geospatial layers for a watershed in the lower 48 United
States (a 12-, 10-, or 8-digit hydrologic unit), record where each came
from, and put them on a common grid.

This package holds the functions from the [LRES 511 watershed
pipeline](https://github.com/joelwise92/lres511-watershed-pipeline). The
pipeline uses them for one study; this package lets any project use
them. It covers the watershed boundary, streams, roads (Forest Service,
Census, and BLM), land ownership, USGS stream gauges and discharge,
Annual NLCD land cover, gridMET and TerraClimate climate, MTBS fire
perimeters and burn severity, SNOTEL snow stations, NHD waterbodies, NWI
wetlands, National Inventory of Dams, USGS SGMC geology, Water Quality
Portal samples, soils, rainfall, forest structure, disturbance history,
and the elevation layer, plus terrain and stream metrics (curvature,
wetness index, height above nearest drainage, catchments,
morphometrics), the index of sediment connectivity, and the layer
catalog, data dictionary, and EML metadata.

## Install

``` r

install.packages("remotes")   # once, if you don't have it
remotes::install_github("joelwise92/watershedharmonize", build_vignettes = TRUE)
```

To install this exact release, use
`"joelwise92/watershedharmonize@v0.1.0"`. If R offers to update other
packages during the install, choosing “None” is fine.

On Windows, packages install as prebuilt binaries. On macOS and Linux,
`sf` and `terra` may build from source, which needs a compiler and the
GDAL, GEOS, and PROJ libraries.

## Example

For a full walk-through, including setup and metadata, see the [Getting
started
article](https://joelwise92.github.io/watershedharmonize/articles/watershedharmonize.html)
([`vignette("watershedharmonize")`](https://joelwise92.github.io/watershedharmonize/articles/watershedharmonize.md)
after installing with `build_vignettes = TRUE`).

``` r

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

Every download is recorded in a retrieval log
(`1_input/retrieval_log.csv` by default) with its source, version, date,
and MD5 checksum.

## Functions

| Function | What it does |
|----|----|
| [`find_huc12()`](https://joelwise92.github.io/watershedharmonize/reference/find_huc12.md) | The HUC12 that contains a point |
| [`get_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/get_watershed.md) | Download a HUC12, HUC10, or HUC8 boundary from the Watershed Boundary Dataset |
| [`harmonize_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_watershed.md) | Reproject the boundary to the output coordinate system |
| [`harmonize_attributes()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_attributes.md) | Rename and convert a vector layer’s attributes with a crosswalk |
| [`crosswalk_path()`](https://joelwise92.github.io/watershedharmonize/reference/crosswalk_path.md) | The package’s default crosswalk, to read or copy and edit |
| [`get_streams()`](https://joelwise92.github.io/watershedharmonize/reference/get_streams.md) | Download NHDPlus HR network flowlines, in tiles with retries |
| [`harmonize_streams()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_streams.md) | Clip the flowlines to the watershed in the output coordinate system |
| [`get_waterbodies()`](https://joelwise92.github.io/watershedharmonize/reference/get_waterbodies.md) | Download NHDPlus HR lakes, ponds, reservoirs, and wetlands touching a watershed |
| [`harmonize_waterbodies()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_waterbodies.md) | Clip them, add area inside the watershed and type names, and rename attributes |
| [`get_wetlands()`](https://joelwise92.github.io/watershedharmonize/reference/get_wetlands.md) | Download National Wetlands Inventory polygons touching a watershed |
| [`harmonize_wetlands()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_wetlands.md) | Clip them, add area inside the watershed, and decode Cowardin codes into named parts |
| [`get_dams()`](https://joelwise92.github.io/watershedharmonize/reference/get_dams.md) | Download National Inventory of Dams records in or near a watershed (owner types only, no names) |
| [`harmonize_dams()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_dams.md) | Reproject dams and convert heights, storage, areas, and discharge to metric |
| [`get_geology()`](https://joelwise92.github.io/watershedharmonize/reference/get_geology.md) | Download USGS State Geologic Map Compilation units touching a watershed |
| [`harmonize_geology()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_geology.md) | Clip units, merge each unit’s pieces, and add area and percent of the watershed |
| [`get_water_quality()`](https://joelwise92.github.io/watershedharmonize/reference/get_water_quality.md) | Find Water Quality Portal sites in a watershed and download their results (WQX 3.0, which has current USGS data) |
| [`harmonize_water_quality()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_water_quality.md) | Tidy results into one row per result, flag quality-control samples, and summarize by characteristic |
| [`get_roads()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads.md) | Download USFS National Forest System roads, in pages with retries |
| [`harmonize_roads()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_roads.md) | Clip the roads to the watershed in the output coordinate system |
| [`get_roads_tiger()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads_tiger.md) | Download Census TIGER/Line roads (all jurisdictions) for the counties a watershed touches |
| [`get_roads_blm()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads_blm.md) | Download BLM roads, primitive roads, and trails, in pages with retries |
| [`get_ownership()`](https://joelwise92.github.io/watershedharmonize/reference/get_ownership.md) | Download USGS PAD-US land ownership and management areas |
| [`harmonize_ownership()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_ownership.md) | Clip ownership to the watershed (uncovered ground = private or unknown) and grid the land manager |
| [`get_gauges()`](https://joelwise92.github.io/watershedharmonize/reference/get_gauges.md) | Find USGS stream gauges with daily discharge in or near a watershed |
| [`get_streamflow()`](https://joelwise92.github.io/watershedharmonize/reference/get_streamflow.md) | Download their daily discharge in one request |
| [`harmonize_gauges()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_gauges.md), [`harmonize_streamflow()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_streamflow.md) | Reproject gauges; convert discharge to m3/s |
| [`get_snotel()`](https://joelwise92.github.io/watershedharmonize/reference/get_snotel.md) | Find NRCS SNOTEL stations near a watershed and download their daily snow and weather records |
| [`harmonize_snotel()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_snotel.md) | Reproject the stations; combine their records in one table in metric units |
| [`snotel_elements_path()`](https://joelwise92.github.io/watershedharmonize/reference/snotel_elements_path.md) | The SNOTEL elements available, with their units and conversions |
| [`get_landcover()`](https://joelwise92.github.io/watershedharmonize/reference/get_landcover.md) | Download USGS Annual NLCD land cover or impervious surface for any years since 1985 |
| [`harmonize_landcover()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_landcover.md) | Put land cover on the common grid and tabulate class areas per year |
| [`get_climate()`](https://joelwise92.github.io/watershedharmonize/reference/get_climate.md) | Download daily gridMET or monthly TerraClimate climate for a box around a watershed |
| [`harmonize_climate()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_climate.md) | Watershed-average climate table, plus period-mean maps on the common grid |
| [`climate_variables_path()`](https://joelwise92.github.io/watershedharmonize/reference/climate_variables_path.md) | The climate variables available, with their units and defaults |
| [`get_fires()`](https://joelwise92.github.io/watershedharmonize/reference/get_fires.md) | Download MTBS perimeters of fires touching a watershed and each fire year’s burn severity |
| [`harmonize_fires()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_fires.md) | Clip perimeters (with area inside the watershed), grid labeled severity, and tabulate it by year |
| [`mtbs_severity_classes_path()`](https://joelwise92.github.io/watershedharmonize/reference/mtbs_severity_classes_path.md) | The MTBS burn severity class codes |
| [`get_soils()`](https://joelwise92.github.io/watershedharmonize/reference/get_soils.md) | Download SSURGO map unit polygons and horizon records from Soil Data Access |
| [`soil_k_by_mapunit()`](https://joelwise92.github.io/watershedharmonize/reference/soil_k_by_mapunit.md) | One K-factor per map unit: first horizon with a value, weighted by component percent |
| [`harmonize_soils()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_soils.md) | Grid whole-soil K, fine-earth K, and percent without K, masked to the watershed |
| [`get_precip()`](https://joelwise92.github.io/watershedharmonize/reference/get_precip.md) | Download NOAA Atlas 14 rainfall frequency grids for any return period and durations |
| [`harmonize_precip()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_precip.md) | Convert them to intensity (mm/hr) on the common grid, masked to the watershed |
| [`atlas14_volumes_path()`](https://joelwise92.github.io/watershedharmonize/reference/atlas14_volumes_path.md) | The table of Atlas 14 volumes and their download folders |
| [`get_forest()`](https://joelwise92.github.io/watershedharmonize/reference/get_forest.md) | Request LANDFIRE canopy cover and height (or other products) through rlandfire |
| [`harmonize_forest()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_forest.md) | Put them on the common grid with nearest neighbor, height in meters |
| [`get_disturbance()`](https://joelwise92.github.io/watershedharmonize/reference/get_disturbance.md) | Request LANDFIRE annual disturbance for a range of years, with each year’s code table |
| [`harmonize_disturbance()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_disturbance.md) | Last harvest, fire, and insect year, disturbance count, and last severity per cell |
| [`landfire_dist_products_path()`](https://joelwise92.github.io/watershedharmonize/reference/landfire_dist_products_path.md), [`dist_type_groups_path()`](https://joelwise92.github.io/watershedharmonize/reference/landfire_dist_products_path.md) | The disturbance lookup tables |
| [`get_dem()`](https://joelwise92.github.io/watershedharmonize/reference/get_dem.md) | Download the USGS 3DEP 1/3 arc-second DEM for a watershed, with each tile’s metadata |
| [`dem_tile_info()`](https://joelwise92.github.io/watershedharmonize/reference/dem_tile_info.md) | Source dates and vertical datum of a 3DEP tile |
| [`make_template()`](https://joelwise92.github.io/watershedharmonize/reference/make_template.md) | The common grid every layer is aligned to |
| [`harmonize_dem()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_dem.md) | Put the DEM on the common grid, masked to the watershed |
| [`huc12s_in()`](https://joelwise92.github.io/watershedharmonize/reference/huc12s_in.md) | Every HUC12 inside a HUC8 or HUC10 |
| [`build_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/build_watershed.md) | Every step for one watershed (HUC12, HUC10, or HUC8): all layers, metadata, and a map |
| [`check_services()`](https://joelwise92.github.io/watershedharmonize/reference/check_services.md) | Check that every data service is answering before a long build |
| [`cite_data()`](https://joelwise92.github.io/watershedharmonize/reference/cite_data.md) | Citations (text, Markdown, or BibTeX) for every dataset in a build |
| [`build_watersheds()`](https://joelwise92.github.io/watershedharmonize/reference/build_watersheds.md) | [`build_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/build_watershed.md) for many watersheds, in parallel if you like (`workers`), with a summary of what worked |
| [`plot_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/plot_watershed.md) | Map the watershed: elevation, hillshade, boundary, streams, and roads |
| [`terrain_layers()`](https://joelwise92.github.io/watershedharmonize/reference/terrain_layers.md) | Filled DEM, slope, D8 flow direction, and contributing area from the DEM |
| [`surface_layers()`](https://joelwise92.github.io/watershedharmonize/reference/surface_layers.md) | Aspect, and total, profile, and plan curvature |
| [`wetness_index()`](https://joelwise92.github.io/watershedharmonize/reference/wetness_index.md) | Topographic wetness index, from D-infinity or D8 flow |
| [`stream_distance_layers()`](https://joelwise92.github.io/watershedharmonize/reference/stream_distance_layers.md) | Height above nearest drainage (HAND) and flow-path distance to the stream |
| [`delineate_catchments()`](https://joelwise92.github.io/watershedharmonize/reference/delineate_catchments.md) | The catchment draining to any point (a gauge, a culvert, a sample site) |
| [`road_stream_crossings()`](https://joelwise92.github.io/watershedharmonize/reference/road_stream_crossings.md) | Points where roads cross streams, with road and stream attributes (flow class, order, drainage area) |
| [`road_density()`](https://joelwise92.github.io/watershedharmonize/reference/road_density.md) | Road density for the watershed and within set distances of streams, with crossings per km of stream |
| [`zonal_summary()`](https://joelwise92.github.io/watershedharmonize/reference/zonal_summary.md) | Summarize any rasters by watershed, stream buffer, or zone (land manager, geology, fire, your own polygons) |
| [`compare_watersheds()`](https://joelwise92.github.io/watershedharmonize/reference/compare_watersheds.md) | One row per watershed: morphometrics, road density and crossings, raster means, class and land manager percents |
| [`watershed_metrics()`](https://joelwise92.github.io/watershedharmonize/reference/watershed_metrics.md) | Area, relief, hypsometric integral, slope, shape ratios, and drainage density |
| [`rusle()`](https://joelwise92.github.io/watershedharmonize/reference/rusle.md) | RUSLE soil loss (R x K x LS x C x P) on the common grid, with each factor as its own raster |
| [`debris_flow_likelihood()`](https://joelwise92.github.io/watershedharmonize/reference/debris_flow_likelihood.md) | Post-fire debris-flow likelihood for each stream segment (USGS M1 model), with the rainfall for a 50 % likelihood |
| [`connectivity_index()`](https://joelwise92.github.io/watershedharmonize/reference/connectivity_index.md) | Index of sediment connectivity (Cavalli et al. 2013) to the stream network |
| [`cover_weight()`](https://joelwise92.github.io/watershedharmonize/reference/cover_weight.md), [`disturbance_weight()`](https://joelwise92.github.io/watershedharmonize/reference/disturbance_weight.md) | Weighting factors for the connectivity index, from canopy cover or from disturbance history with your own C-factor table |
| [`build_layer_catalog()`](https://joelwise92.github.io/watershedharmonize/reference/build_layer_catalog.md) | One row per layer: source, version, retrieval date, checksum, processing |
| [`build_data_dictionary()`](https://joelwise92.github.io/watershedharmonize/reference/build_data_dictionary.md) | One row per variable: units, description, actual range |
| [`build_eml()`](https://joelwise92.github.io/watershedharmonize/reference/build_eml.md) | Schema-valid EML metadata (needs the EML and yaml packages) |
| [`embed_metadata()`](https://joelwise92.github.io/watershedharmonize/reference/embed_metadata.md) | Write each layer’s description, units, and source into its GeoTIFF or GeoPackage |
| [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md) | Record a download in the retrieval log |
