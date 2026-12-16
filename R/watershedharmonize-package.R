#' watershedharmonize: public geospatial data for HUC12 watersheds
#'
#' Download public geospatial layers for a 12-digit hydrologic unit (HUC12)
#' watershed, record where each came from, and put them on a common grid.
#'
#' Functions so far:
#' * [find_huc12()]: the HUC12 that contains a point.
#' * [get_watershed()], [harmonize_watershed()]: download a HUC12 boundary and reproject it.
#' * [harmonize_attributes()], [crosswalk_path()]: rename and convert a vector layer's attributes with a crosswalk.
#' * [connectivity_index()]: index of sediment connectivity to the stream network.
#' * [cover_weight()], [disturbance_weight()], [disturbance_weight_template()]: weighting factors for the connectivity index.
#' * [terrain_layers()]: filled DEM, slope, flow direction, and contributing area.
#' * [get_streams()], [harmonize_streams()]: download NHDPlus HR flowlines and clip them.
#' * [get_roads()], [harmonize_roads()]: download USFS National Forest System roads and clip them.
#' * [get_roads_tiger()], [get_roads_blm()]: Census and BLM roads, as separate layers.
#' * [get_ownership()], [harmonize_ownership()]: land ownership and management from PAD-US.
#' * [get_gauges()], [get_streamflow()], [harmonize_gauges()], [harmonize_streamflow()]: USGS gauges and daily discharge.
#' * [get_landcover()], [harmonize_landcover()], [nlcd_classes_path()]: USGS Annual NLCD land cover.
#' * [get_soils()], [harmonize_soils()]: download SSURGO soils and grid their K-factors.
#' * [soil_k_by_mapunit()]: one K-factor per map unit from component and horizon records.
#' * [get_precip()], [harmonize_precip()]: download NOAA Atlas 14 rainfall grids and convert them to intensity on the common grid.
#' * [atlas14_volumes_path()]: the table of Atlas 14 volumes and their download folders.
#' * [get_forest()], [harmonize_forest()]: download LANDFIRE canopy cover and height and grid them.
#' * [get_disturbance()], [harmonize_disturbance()]: download LANDFIRE annual disturbance and summarize it per cell.
#' * [landfire_dist_products_path()], [dist_type_groups_path()]: the disturbance lookup tables.
#' * [get_dem()]: download the 3DEP 10 m elevation model, with tile metadata.
#' * [harmonize_dem()]: put the DEM on the common grid, masked to the watershed.
#' * [make_template()]: the common grid itself, shared by every layer.
#' * [build_watershed()], [build_watersheds()], [huc12s_in()]: build everything for one watershed or many.
#' * [plot_watershed()]: a quick map of the watershed and its layers.
#' * [build_layer_catalog()], [build_data_dictionary()], [build_eml()]: the layer catalog, data dictionary, and EML metadata.
#' * [describe_layer()], [processing_notes()], [eml_settings_template()]: helpers for the metadata.
#' * [log_retrieval()]: the provenance record for each download.
#' * [dem_tile_info()]: source dates and vertical datum of a 3DEP tile.
#'
#' @keywords internal
"_PACKAGE"
