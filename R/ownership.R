#' Download land ownership and management for a watershed
#'
#' Queries the USGS Protected Areas Database of the United States (PAD-US)
#' fee-manager web service for the areas that touch the watershed, and saves
#' them unchanged (NAD83, EPSG:4269). PAD-US maps public land and
#' voluntarily provided conservation land: who owns it, who manages it, its
#' designation, public access, and GAP protection status. It does not map
#' private parcels, so land it does not cover is treated as private or
#' unknown by [harmonize_ownership()].
#'
#' The layer used holds fee (owned) lands plus Department of Defense and
#' tribal areas, so management designations that overlap fee land are not
#' repeated. USGS recommends manager type rather than owner type for the
#' most complete picture of federal land.
#'
#' @inheritParams get_roads
#' @param layer_url Address of the PAD-US fee-manager feature layer.
#'
#' @return The path of the saved areas, `padus_fee_huc12_<HUC12>.gpkg`.
#'
#' @seealso [harmonize_ownership()].
#' @export
#' @examples
#' \dontrun{
#' own <- harmonize_ownership(get_ownership(ws_file), ws_file)
#' }
get_ownership <- function(watershed_file,
                          layer_url = paste0("https://services.arcgis.com/v01gqwM5QqNysAAi/",
                                             "ArcGIS/rest/services/Fee_Managers_PADUS/FeatureServer/0"),
                          attempts = 3, wait_s = 15, page_size = 2000,
                          out_dir = "1_input/ownership",
                          meta_dir = "1_input/source_metadata/ownership",
                          log_path = "1_input/retrieval_log.csv",
                          refresh = FALSE) {
  boundary <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- boundary$huc12[1]
  out_file <- file.path(out_dir, paste0("padus_fee_huc12_", huc, ".gpkg"))
  if (file.exists(out_file) && !refresh) {
    message("Using existing PAD-US download: ", out_file)
    return(out_file)
  }
  areas <- arcgis_features(layer_url, boundary, padus_fields, page_size = page_size,
                           attempts = attempts, wait_s = wait_s, order_field = "OBJECTID",
                           what = paste("PAD-US areas for HUC12", huc))
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  sf::st_write(areas, out_file, delete_dsn = TRUE, quiet = TRUE)

  download_metadata(c("padus_fee_managers_layer0.json" = paste0(layer_url, "?f=pjson")), meta_dir)
  log_retrieval(
    layer   = "ownership",
    source  = "USGS Protected Areas Database of the United States (PAD-US), fee managers web service",
    url     = layer_url,
    version = paste0("PAD-US service as of retrieval (see layer description in source metadata); ",
                     nrow(areas), " areas touching the watershed"),
    file    = out_file,
    log_path = log_path
  )
  out_file
}

#' Clip land ownership to the watershed and put it on the common grid
#'
#' Makes two products from the PAD-US areas of [get_ownership()]:
#'
#' * **A vector layer** clipped to the watershed, with attributes renamed by
#'   the crosswalk (layer `"ownership"`). Ground that PAD-US does not cover
#'   becomes one polygon labeled "Private or unknown", so the layer covers
#'   the whole watershed.
#' * **A raster** on the common grid (see [make_template()]) coding each cell
#'   by land manager name, with 0 for private or unknown, plus a legend table
#'   with each code's manager name, manager type, and area. The raster carries
#'   the manager names too (in a companion `.tif.aux.xml` file), so maps label
#'   managers by name; keep that file with the GeoTIFF. Each cell takes
#'   the area under its center; where PAD-US areas overlap, fee land wins over
#'   other categories.
#'
#' PAD-US codes are kept as published (for example manager type `FED`, `STAT`,
#' `LOC`; manager name `USFS`, `BLM`, `SLB` for state land board); the PAD-US
#' data standard defines them.
#'
#' @param ownership_file Path from [get_ownership()].
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param crs EPSG code of the output coordinate system.
#' @param resolution_m Cell size in meters.
#' @param clip_dir Folder for the clipped areas before renaming.
#' @param out_dir Folder for the final products.
#'
#' @return A named vector of three paths: `ownership` (vector,
#'   `ownership_<HUC12>.gpkg`), `ownership_manager` (raster,
#'   `ownership_manager_<HUC12>_<resolution>m.tif`), and `legend`
#'   (`ownership_legend_<HUC12>.csv`).
#'
#' @export
#' @examples
#' \dontrun{
#' own <- harmonize_ownership(get_ownership(ws_file), ws_file)
#' read.csv(own[["legend"]])
#' }
harmonize_ownership <- function(ownership_file, watershed_file, crs = 5070, resolution_m = 10,
                                clip_dir = "3_incremental/clipped",
                                out_dir = "4_product/data") {
  ws   <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), crs)
  huc  <- ws$huc12[1]
  ws_g <- sf::st_union(sf::st_make_valid(sf::st_geometry(ws)))
  pad  <- sf::st_transform(sf::st_read(ownership_file, quiet = TRUE), crs)
  pad  <- standard_areas(sf::st_make_valid(pad), crs)

  # Clip to the watershed, keeping polygons only
  if (nrow(pad) > 0) {
    pad <- suppressWarnings(sf::st_intersection(pad, ws_g))
    pad <- suppressWarnings(sf::st_collection_extract(pad, "POLYGON"))
    pad <- standard_areas(pad, crs)
  }

  # Ground PAD-US does not cover becomes one "Private or unknown" polygon
  rest <- if (nrow(pad) > 0) suppressWarnings(sf::st_difference(ws_g, sf::st_union(pad))) else ws_g
  if (length(rest) > 0 && sum(as.numeric(sf::st_area(rest))) > 1) {
    label <- "Private or unknown"
    gap <- as.data.frame(lapply(padus_fields$character, function(f) NA_character_),
                         col.names = padus_fields$character)
    gap$GIS_Acres <- NA_real_
    gap$FeatClass <- "None"; gap$Category <- "None"
    gap[c("Own_Type", "Own_Name", "Mang_Type", "Mang_Name")] <- label
    gap <- sf::st_sf(gap, geometry = sf::st_sfc(sf::st_union(rest), crs = crs))
    pad <- rbind(pad, gap)
  }

  dir.create(clip_dir, recursive = TRUE, showWarnings = FALSE)
  clipped <- file.path(clip_dir, paste0("ownership_", huc, ".gpkg"))
  sf::st_write(pad, clipped, delete_dsn = TRUE, quiet = TRUE)
  vector_out <- harmonize_attributes(clipped, "ownership", out_dir = out_dir)

  # Raster of manager names: 0 private or unknown, then 1, 2, ... by name
  names_found <- sort(setdiff(unique(pad$Mang_Name), c(NA, "Private or unknown")))
  pad$code <- ifelse(pad$Mang_Name %in% names_found, match(pad$Mang_Name, names_found), 0L)
  pad$code[is.na(pad$code)] <- 0L
  # Rasterize fee land and everything else separately, then let fee land
  # cover the rest where areas overlap (explicit, whatever terra's own
  # overlap rule is)
  template <- make_template(ws, crs, resolution_m)
  burn <- function(x) {
    if (nrow(x) == 0) return(terra::init(template, NA))
    terra::rasterize(terra::vect(x), template, field = "code")
  }
  is_fee <- !is.na(pad$FeatClass) & pad$FeatClass == "Fee"
  r <- terra::cover(burn(pad[is_fee, ]), burn(pad[!is_fee, ]))
  r <- terra::mask(r, terra::vect(ws))
  names(r) <- "ownership_manager"
  counts <- terra::freq(r)   # before labels are attached, so values are codes

  # Store manager names with the codes, so maps and GIS programs show names.
  # They are kept in a companion file (.tif.aux.xml) next to the GeoTIFF.
  levels(r) <- data.frame(value = c(0L, seq_along(names_found)),
                          manager = c("Private or unknown", names_found))
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  raster_out <- file.path(out_dir, paste0("ownership_manager_", huc, "_", resolution_m, "m.tif"))
  terra::writeRaster(r, raster_out, filetype = "COG", datatype = "INT2S", NAflag = -9999,
                     overwrite = TRUE)

  legend <- data.frame(code = c(0L, seq_along(names_found)),
                       manager_name = c("Private or unknown", names_found))
  legend$manager_type <- vapply(legend$manager_name, function(n) {
    if (n == "Private or unknown") return(n)
    t <- unique(pad$Mang_Type[pad$Mang_Name == n]); paste(t[!is.na(t)], collapse = "; ")
  }, character(1))
  legend$area_km2 <- round(counts$count[match(legend$code, counts$value)] * resolution_m^2 / 1e6, 3)
  legend$area_km2[is.na(legend$area_km2)] <- 0
  legend_out <- file.path(out_dir, paste0("ownership_legend_", huc, ".csv"))
  utils::write.csv(legend, legend_out, row.names = FALSE)

  c(ownership = vector_out, ownership_manager = raster_out, legend = legend_out)
}

# PAD-US areas with exactly the requested fields and a geometry column named
# "geometry", so pieces from different steps can be combined.
standard_areas <- function(x, crs) {
  fields <- c(padus_fields$character, padus_fields$numeric)
  d <- sf::st_drop_geometry(x)
  for (f in setdiff(fields, names(d))) {
    d[[f]] <- if (f %in% padus_fields$numeric) rep(NA_real_, nrow(d)) else rep(NA_character_, nrow(d))
  }
  sf::st_sf(d[, fields, drop = FALSE], geometry = sf::st_geometry(x), crs = crs)
}

# Fields requested from PAD-US (names as the live service returns them,
# checked December 2026).
padus_fields <- list(
  numeric   = c("GIS_Acres"),
  character = c("FeatClass", "Category", "Own_Type", "Own_Name", "Loc_Own", "Mang_Type",
                "Mang_Name", "Loc_Mang", "Des_Tp", "Unit_Nm", "Pub_Access", "GAP_Sts", "Src_Date")
)
