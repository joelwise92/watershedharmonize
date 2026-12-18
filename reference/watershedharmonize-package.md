# watershedharmonize: public geospatial data for HUC12 watersheds

Download public geospatial layers for a 12-digit hydrologic unit (HUC12)
watershed, record where each came from, and put them on a common grid.

## Details

Functions so far:

- [`find_huc12()`](https://joelwise92.github.io/watershedharmonize/reference/find_huc12.md):
  the HUC12 that contains a point.

- [`get_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/get_watershed.md),
  [`harmonize_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_watershed.md):
  download a HUC12 boundary and reproject it.

- [`harmonize_attributes()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_attributes.md),
  [`crosswalk_path()`](https://joelwise92.github.io/watershedharmonize/reference/crosswalk_path.md):
  rename and convert a vector layer's attributes with a crosswalk.

- [`connectivity_index()`](https://joelwise92.github.io/watershedharmonize/reference/connectivity_index.md):
  index of sediment connectivity to the stream network.

- [`cover_weight()`](https://joelwise92.github.io/watershedharmonize/reference/cover_weight.md),
  [`disturbance_weight()`](https://joelwise92.github.io/watershedharmonize/reference/disturbance_weight.md),
  [`disturbance_weight_template()`](https://joelwise92.github.io/watershedharmonize/reference/disturbance_weight_template.md):
  weighting factors for the connectivity index.

- [`terrain_layers()`](https://joelwise92.github.io/watershedharmonize/reference/terrain_layers.md):
  filled DEM, slope, flow direction, and contributing area.

- [`get_streams()`](https://joelwise92.github.io/watershedharmonize/reference/get_streams.md),
  [`harmonize_streams()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_streams.md):
  download NHDPlus HR flowlines and clip them.

- [`get_roads()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads.md),
  [`harmonize_roads()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_roads.md):
  download USFS National Forest System roads and clip them.

- [`get_roads_tiger()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads_tiger.md),
  [`get_roads_blm()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads_blm.md):
  Census and BLM roads, as separate layers.

- [`get_ownership()`](https://joelwise92.github.io/watershedharmonize/reference/get_ownership.md),
  [`harmonize_ownership()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_ownership.md):
  land ownership and management from PAD-US.

- [`get_gauges()`](https://joelwise92.github.io/watershedharmonize/reference/get_gauges.md),
  [`get_streamflow()`](https://joelwise92.github.io/watershedharmonize/reference/get_streamflow.md),
  [`harmonize_gauges()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_gauges.md),
  [`harmonize_streamflow()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_streamflow.md):
  USGS gauges and daily discharge.

- [`get_landcover()`](https://joelwise92.github.io/watershedharmonize/reference/get_landcover.md),
  [`harmonize_landcover()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_landcover.md),
  [`nlcd_classes_path()`](https://joelwise92.github.io/watershedharmonize/reference/nlcd_classes_path.md):
  USGS Annual NLCD land cover.

- [`get_soils()`](https://joelwise92.github.io/watershedharmonize/reference/get_soils.md),
  [`harmonize_soils()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_soils.md):
  download SSURGO soils and grid their K-factors.

- [`soil_k_by_mapunit()`](https://joelwise92.github.io/watershedharmonize/reference/soil_k_by_mapunit.md):
  one K-factor per map unit from component and horizon records.

- [`get_precip()`](https://joelwise92.github.io/watershedharmonize/reference/get_precip.md),
  [`harmonize_precip()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_precip.md):
  download NOAA Atlas 14 rainfall grids and convert them to intensity on
  the common grid.

- [`atlas14_volumes_path()`](https://joelwise92.github.io/watershedharmonize/reference/atlas14_volumes_path.md):
  the table of Atlas 14 volumes and their download folders.

- [`get_forest()`](https://joelwise92.github.io/watershedharmonize/reference/get_forest.md),
  [`harmonize_forest()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_forest.md):
  download LANDFIRE canopy cover and height and grid them.

- [`get_disturbance()`](https://joelwise92.github.io/watershedharmonize/reference/get_disturbance.md),
  [`harmonize_disturbance()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_disturbance.md):
  download LANDFIRE annual disturbance and summarize it per cell.

- [`landfire_dist_products_path()`](https://joelwise92.github.io/watershedharmonize/reference/landfire_dist_products_path.md),
  [`dist_type_groups_path()`](https://joelwise92.github.io/watershedharmonize/reference/landfire_dist_products_path.md):
  the disturbance lookup tables.

- [`get_dem()`](https://joelwise92.github.io/watershedharmonize/reference/get_dem.md):
  download the 3DEP 10 m elevation model, with tile metadata.

- [`harmonize_dem()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_dem.md):
  put the DEM on the common grid, masked to the watershed.

- [`make_template()`](https://joelwise92.github.io/watershedharmonize/reference/make_template.md):
  the common grid itself, shared by every layer.

- [`build_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/build_watershed.md),
  [`build_watersheds()`](https://joelwise92.github.io/watershedharmonize/reference/build_watersheds.md),
  [`huc12s_in()`](https://joelwise92.github.io/watershedharmonize/reference/huc12s_in.md):
  build everything for one watershed or many.

- [`plot_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/plot_watershed.md):
  a quick map of the watershed and its layers.

- [`build_layer_catalog()`](https://joelwise92.github.io/watershedharmonize/reference/build_layer_catalog.md),
  [`build_data_dictionary()`](https://joelwise92.github.io/watershedharmonize/reference/build_data_dictionary.md),
  [`build_eml()`](https://joelwise92.github.io/watershedharmonize/reference/build_eml.md):
  the layer catalog, data dictionary, and EML metadata.

- [`describe_layer()`](https://joelwise92.github.io/watershedharmonize/reference/describe_layer.md),
  [`processing_notes()`](https://joelwise92.github.io/watershedharmonize/reference/processing_notes.md),
  [`eml_settings_template()`](https://joelwise92.github.io/watershedharmonize/reference/eml_settings_template.md):
  helpers for the metadata.

- [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md):
  the provenance record for each download.

- [`dem_tile_info()`](https://joelwise92.github.io/watershedharmonize/reference/dem_tile_info.md):
  source dates and vertical datum of a 3DEP tile.

## See also

Useful links:

- <https://github.com/joelwise92/watershedharmonize>

- Report bugs at
  <https://github.com/joelwise92/watershedharmonize/issues>

## Author

**Maintainer**: Joel Wise <joel.wise@student.montana.edu>

Authors:

- Joel Wise <joel.wise@student.montana.edu>
