# Package index

## Build whole watersheds

One call per watershed (HUC12, HUC10, or HUC8), or many at once.

- [`build_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/build_watershed.md)
  : Build the full dataset for one watershed
- [`build_watersheds()`](https://joelwise92.github.io/watershedharmonize/reference/build_watersheds.md)
  : Build the full dataset for many watersheds
- [`find_huc12()`](https://joelwise92.github.io/watershedharmonize/reference/find_huc12.md)
  : Find the HUC12 watershed that contains a point
- [`huc12s_in()`](https://joelwise92.github.io/watershedharmonize/reference/huc12s_in.md)
  : The HUC12 watersheds inside a larger hydrologic unit
- [`plot_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/plot_watershed.md)
  : Map a watershed and its layers

## Boundary, grid, and elevation

- [`get_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/get_watershed.md)
  : Download a watershed boundary (HUC12, or a whole HUC10 or HUC8)
- [`harmonize_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_watershed.md)
  : Reproject a watershed boundary to the output coordinate system
- [`make_template()`](https://joelwise92.github.io/watershedharmonize/reference/make_template.md)
  : Build the common grid for a watershed
- [`get_dem()`](https://joelwise92.github.io/watershedharmonize/reference/get_dem.md)
  : Download the 3DEP 10 m elevation model for a watershed
- [`dem_tile_info()`](https://joelwise92.github.io/watershedharmonize/reference/dem_tile_info.md)
  : Source dates and vertical datum of a 3DEP tile
- [`harmonize_dem()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_dem.md)
  : Put a DEM on the common grid

## Streams, water, and snow

- [`get_streams()`](https://joelwise92.github.io/watershedharmonize/reference/get_streams.md)
  : Download NHDPlus HR stream flowlines for a watershed
- [`harmonize_streams()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_streams.md)
  : Clip stream flowlines to the watershed in the output coordinate
  system
- [`get_gauges()`](https://joelwise92.github.io/watershedharmonize/reference/get_gauges.md)
  : Find USGS stream gauges with daily discharge
- [`harmonize_gauges()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_gauges.md)
  : Reproject gauges and rename their attributes
- [`get_streamflow()`](https://joelwise92.github.io/watershedharmonize/reference/get_streamflow.md)
  : Download daily discharge for gauges
- [`harmonize_streamflow()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_streamflow.md)
  : Convert daily discharge to m3/s
- [`get_waterbodies()`](https://joelwise92.github.io/watershedharmonize/reference/get_waterbodies.md)
  : Download NHDPlus HR waterbodies for a watershed
- [`harmonize_waterbodies()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_waterbodies.md)
  : Clip waterbodies to the watershed and rename their attributes
- [`get_wetlands()`](https://joelwise92.github.io/watershedharmonize/reference/get_wetlands.md)
  : Download National Wetlands Inventory wetlands for a watershed
- [`harmonize_wetlands()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_wetlands.md)
  : Clip wetlands to the watershed and decode their Cowardin codes
- [`get_dams()`](https://joelwise92.github.io/watershedharmonize/reference/get_dams.md)
  : Download National Inventory of Dams records for a watershed
- [`harmonize_dams()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_dams.md)
  : Reproject dams and convert their attributes to metric units
- [`get_water_quality()`](https://joelwise92.github.io/watershedharmonize/reference/get_water_quality.md)
  : Download Water Quality Portal sites and results for a watershed
- [`harmonize_water_quality()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_water_quality.md)
  : Tidy Water Quality Portal sites and results
- [`get_snotel()`](https://joelwise92.github.io/watershedharmonize/reference/get_snotel.md)
  : Download SNOTEL stations and daily data near a watershed
- [`harmonize_snotel()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_snotel.md)
  : Reproject SNOTEL stations and tabulate their daily data in metric
  units

## Climate and precipitation

- [`get_climate()`](https://joelwise92.github.io/watershedharmonize/reference/get_climate.md)
  : Download gridMET or TerraClimate climate for a watershed
- [`harmonize_climate()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_climate.md)
  : Summarize climate for a watershed and map period means
- [`get_precip()`](https://joelwise92.github.io/watershedharmonize/reference/get_precip.md)
  : Download NOAA Atlas 14 rainfall frequency grids for a watershed
- [`harmonize_precip()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_precip.md)
  : Put Atlas 14 rainfall grids on the common grid as intensity

## Soils, geology, and land cover

- [`get_soils()`](https://joelwise92.github.io/watershedharmonize/reference/get_soils.md)
  : Download SSURGO soils for a watershed
- [`harmonize_soils()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_soils.md)
  : Put soil K-factors on the common grid
- [`soil_k_by_mapunit()`](https://joelwise92.github.io/watershedharmonize/reference/soil_k_by_mapunit.md)
  : Soil erodibility (K-factor) for each map unit
- [`get_geology()`](https://joelwise92.github.io/watershedharmonize/reference/get_geology.md)
  : Download USGS State Geologic Map Compilation units for a watershed
- [`harmonize_geology()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_geology.md)
  : Clip geologic units to the watershed and merge their pieces
- [`get_landcover()`](https://joelwise92.github.io/watershedharmonize/reference/get_landcover.md)
  : Download Annual NLCD land cover for a watershed
- [`harmonize_landcover()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_landcover.md)
  : Put Annual NLCD on the common grid and tabulate land cover
- [`get_forest()`](https://joelwise92.github.io/watershedharmonize/reference/get_forest.md)
  : Download LANDFIRE forest structure for a watershed
- [`harmonize_forest()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_forest.md)
  : Put LANDFIRE forest structure on the common grid

## Fire and disturbance

- [`get_fires()`](https://joelwise92.github.io/watershedharmonize/reference/get_fires.md)
  : Download MTBS fire perimeters and burn severity for a watershed
- [`harmonize_fires()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_fires.md)
  : Clip fire perimeters, grid burn severity, and tabulate it
- [`get_disturbance()`](https://joelwise92.github.io/watershedharmonize/reference/get_disturbance.md)
  : Download LANDFIRE annual disturbance history for a watershed
- [`harmonize_disturbance()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_disturbance.md)
  : Summarize disturbance history per cell on the common grid

## Roads and land ownership

- [`get_roads()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads.md)
  : Download USFS National Forest System roads for a watershed
- [`get_roads_tiger()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads_tiger.md)
  : Download Census TIGER/Line roads for a watershed
- [`get_roads_blm()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads_blm.md)
  : Download BLM roads for a watershed
- [`harmonize_roads()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_roads.md)
  : Clip roads to the watershed in the output coordinate system
- [`road_stream_crossings()`](https://joelwise92.github.io/watershedharmonize/reference/road_stream_crossings.md)
  : Find where roads cross streams
- [`road_density()`](https://joelwise92.github.io/watershedharmonize/reference/road_density.md)
  : Road density for a watershed and near its streams
- [`get_ownership()`](https://joelwise92.github.io/watershedharmonize/reference/get_ownership.md)
  : Download land ownership and management for a watershed
- [`harmonize_ownership()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_ownership.md)
  : Clip land ownership to the watershed and put it on the common grid

## Terrain and stream metrics

- [`terrain_layers()`](https://joelwise92.github.io/watershedharmonize/reference/terrain_layers.md)
  : Terrain and flow-routing layers from the DEM
- [`surface_layers()`](https://joelwise92.github.io/watershedharmonize/reference/surface_layers.md)
  : Aspect and curvature from a DEM
- [`wetness_index()`](https://joelwise92.github.io/watershedharmonize/reference/wetness_index.md)
  : Topographic wetness index
- [`stream_distance_layers()`](https://joelwise92.github.io/watershedharmonize/reference/stream_distance_layers.md)
  : Height above nearest drainage and flow distance to stream
- [`delineate_catchments()`](https://joelwise92.github.io/watershedharmonize/reference/delineate_catchments.md)
  : Delineate the catchment upstream of any point
- [`watershed_metrics()`](https://joelwise92.github.io/watershedharmonize/reference/watershed_metrics.md)
  : Watershed morphometrics

## Summaries

- [`zonal_summary()`](https://joelwise92.github.io/watershedharmonize/reference/zonal_summary.md)
  : Summarize rasters by watershed, stream buffer, or zone
- [`compare_watersheds()`](https://joelwise92.github.io/watershedharmonize/reference/compare_watersheds.md)
  : Compare watersheds side by side

## Models

- [`rusle()`](https://joelwise92.github.io/watershedharmonize/reference/rusle.md)
  : Soil loss with the Revised Universal Soil Loss Equation (RUSLE)
- [`rusle_r_from_precip()`](https://joelwise92.github.io/watershedharmonize/reference/rusle_r_from_precip.md)
  : Rainfall erosivity (R-factor) from annual precipitation
- [`rusle_c_template()`](https://joelwise92.github.io/watershedharmonize/reference/rusle_c_template.md)
  : Starting C-factor values for NLCD land cover classes
- [`debris_flow_likelihood()`](https://joelwise92.github.io/watershedharmonize/reference/debris_flow_likelihood.md)
  : Post-fire debris-flow likelihood (USGS M1 model)

## Sediment connectivity

- [`connectivity_index()`](https://joelwise92.github.io/watershedharmonize/reference/connectivity_index.md)
  : Index of sediment connectivity
- [`cover_weight()`](https://joelwise92.github.io/watershedharmonize/reference/cover_weight.md)
  : Connectivity weight from canopy cover
- [`disturbance_weight()`](https://joelwise92.github.io/watershedharmonize/reference/disturbance_weight.md)
  : Connectivity weight from disturbance history
- [`disturbance_weight_template()`](https://joelwise92.github.io/watershedharmonize/reference/disturbance_weight_template.md)
  : Path to the disturbance weight template

## Metadata

- [`harmonize_attributes()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_attributes.md)
  : Rename and convert a vector layer's attributes with a crosswalk
- [`describe_layer()`](https://joelwise92.github.io/watershedharmonize/reference/describe_layer.md)
  : Describe a raster or vector file
- [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md)
  : Record a download in the retrieval log
- [`processing_notes()`](https://joelwise92.github.io/watershedharmonize/reference/processing_notes.md)
  : How each layer is processed
- [`build_layer_catalog()`](https://joelwise92.github.io/watershedharmonize/reference/build_layer_catalog.md)
  : Build the layer catalog
- [`build_data_dictionary()`](https://joelwise92.github.io/watershedharmonize/reference/build_data_dictionary.md)
  : Build the data dictionary
- [`build_eml()`](https://joelwise92.github.io/watershedharmonize/reference/build_eml.md)
  : Write EML metadata for a harmonized watershed dataset
- [`embed_metadata()`](https://joelwise92.github.io/watershedharmonize/reference/embed_metadata.md)
  : Write metadata into the data files themselves
- [`eml_settings_template()`](https://joelwise92.github.io/watershedharmonize/reference/eml_settings_template.md)
  : Path to the EML settings template

## Utilities

- [`check_services()`](https://joelwise92.github.io/watershedharmonize/reference/check_services.md)
  : Check that the data services are up
- [`cite_data()`](https://joelwise92.github.io/watershedharmonize/reference/cite_data.md)
  : Citations for the data in a build

## Lookup tables shipped with the package

- [`atlas14_volumes_path()`](https://joelwise92.github.io/watershedharmonize/reference/atlas14_volumes_path.md)
  : Path to the table of NOAA Atlas 14 volumes
- [`climate_variables_path()`](https://joelwise92.github.io/watershedharmonize/reference/climate_variables_path.md)
  : Path to the climate variable table
- [`crosswalk_path()`](https://joelwise92.github.io/watershedharmonize/reference/crosswalk_path.md)
  : Path to the package's default attribute crosswalk
- [`data_citations_path()`](https://joelwise92.github.io/watershedharmonize/reference/data_citations_path.md)
  : Path to the table of data citations
- [`landfire_dist_products_path()`](https://joelwise92.github.io/watershedharmonize/reference/landfire_dist_products_path.md)
  [`dist_type_groups_path()`](https://joelwise92.github.io/watershedharmonize/reference/landfire_dist_products_path.md)
  : Paths to the disturbance lookup tables
- [`mtbs_severity_classes_path()`](https://joelwise92.github.io/watershedharmonize/reference/mtbs_severity_classes_path.md)
  : Path to the MTBS burn severity class table
- [`nhd_waterbody_types_path()`](https://joelwise92.github.io/watershedharmonize/reference/nhd_waterbody_types_path.md)
  : Path to the NHD waterbody feature type table
- [`nlcd_classes_path()`](https://joelwise92.github.io/watershedharmonize/reference/nlcd_classes_path.md)
  : Path to the NLCD land cover class table
- [`nwi_codes_path()`](https://joelwise92.github.io/watershedharmonize/reference/nwi_codes_path.md)
  : Path to the NWI Cowardin code table
- [`snotel_elements_path()`](https://joelwise92.github.io/watershedharmonize/reference/snotel_elements_path.md)
  : Path to the SNOTEL element table
