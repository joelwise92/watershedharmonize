#' Write EML metadata for a harmonized watershed dataset
#'
#' Builds Ecological Metadata Language (EML) metadata for the final files and
#' checks it against the EML schema. Almost everything comes from files the
#' package already makes:
#'
#' * the data dictionary ([build_data_dictionary()]): attribute names,
#'   definitions, units, and data types;
#' * the layer catalog ([build_layer_catalog()]): source, version, retrieval
#'   date, checksum, and processing for each layer, which become the methods;
#' * the watershed boundary: name, states, and bounding box.
#'
#' The rest (title, abstract, creator, keywords, license, and a methods
#' overview) comes from `settings`. Start from the template:
#' `file.copy(eml_settings_template(), "eml_settings.yml")`, then fill it in.
#'
#' Each final file becomes an EML `otherEntity` with its format, size, MD5
#' checksum, and attributes. Raster attributes declare the -9999 NoData
#' value, `dist_last_severity` lists its codes, and units outside EML's
#' standard list (such as the K-factor) are defined in the file. If
#' `changelog_file` is given, the dataset carries its revision number and
#' change history.
#'
#' Needs the EML package (and yaml, to read settings from a file):
#' `install.packages(c("EML", "yaml"))`.
#'
#' @param dictionary_file Path to the data dictionary.
#' @param catalog_file Path to the layer catalog.
#' @param watershed_file Path to the watershed boundary (raw or harmonized).
#' @param files Named list of final file paths, named as in the data
#'   dictionary's `layer` column.
#' @param settings A YAML file path, or a list with `title`, `abstract`,
#'   `creator` (`given_name`, `sur_name`, `organization`, `email`), `keywords`,
#'   `intellectual_rights`, and `methods_overview`.
#' @param crs EPSG code of the output coordinate system, for the file
#'   descriptions.
#' @param resolution_m Cell size in meters, for the raster descriptions.
#' @param changelog_file Optional CSV of revisions with columns `revision`,
#'   `date` (YYYY-MM-DD; dates Excel rewrote as MM/DD/YYYY are accepted),
#'   `scope`, and `change`.
#' @param out_file Where to write the EML.
#'
#' @return The path of the EML file.
#'
#' @export
#' @examples
#' \dontrun{
#' build_eml("4_product/data_dictionary.csv", "4_product/layer_catalog.csv",
#'           ws_final, files = list(watershed_boundary = ws_final, dem = dem_final),
#'           settings = "eml_settings.yml")
#' }
build_eml <- function(dictionary_file, catalog_file, watershed_file, files, settings,
                      crs = 5070, resolution_m = 10, changelog_file = NULL,
                      out_file = "4_product/eml.xml") {
  if (!requireNamespace("EML", quietly = TRUE)) {
    stop("build_eml() needs the EML package: install.packages(\"EML\")", call. = FALSE)
  }
  settings <- read_eml_settings(settings)
  dict     <- utils::read.csv(dictionary_file, stringsAsFactors = FALSE)
  catalog  <- utils::read.csv(catalog_file, stringsAsFactors = FALSE)

  ws     <- sf::st_read(watershed_file, quiet = TRUE)
  bb     <- sf::st_bbox(sf::st_transform(ws, 4326))
  huc    <- ws$huc12[1]
  wname  <- first_column(ws, c("watershed_name", "name"))
  states <- first_column(ws, c("states"))

  changelog <- if (!is.null(changelog_file)) read_changelog(changelog_file) else NULL
  revision  <- if (is.null(changelog)) 1L else max(changelog$revision)

  make_entity <- function(layer, file) {
    is_raster <- grepl("\\.tif$", file)
    fmt <- if (is_raster) "GeoTIFF (cloud-optimized)" else
      if (grepl("\\.csv$", file)) "CSV" else "GeoPackage"
    list(
      entityName        = basename(file),
      entityDescription = paste0(if (is_raster) "Raster" else if (fmt == "CSV") "Table" else "Vector",
                                 " layer '", layer,
                                 "' for ", huc_label(huc), " ", huc, "; EPSG:", crs,
                                 if (is_raster) paste0("; ", resolution_m, " m grid") else ""),
      physical = list(
        objectName     = basename(file),
        size           = list(unit = "bytes", size = as.character(file.size(file))),
        authentication = list(method = "MD5", authentication = unname(tools::md5sum(file))),
        dataFormat     = list(externallyDefinedFormat = list(formatName = fmt))
      ),
      attributeList = eml_attributes(dict, layer, is_raster),
      entityType    = fmt
    )
  }

  # Methods: an overview, then one step per layer from the layer catalog
  how <- if ("functions" %in% names(catalog)) catalog$functions else catalog$scripts
  steps <- lapply(seq_len(nrow(catalog)), function(i) {
    list(description = list(para = paste0(
      catalog$layer[i], ": ", catalog$source[i], " (", catalog$source_url[i], "). ",
      "Version: ", catalog$version[i], ". Retrieved: ", catalog$retrieved[i], ". ",
      "Raw file MD5: ", catalog$source_md5[i], ". ",
      "Processing: ", catalog$processing[i], " ",
      "Functions: ", how[i], ".")))
  })
  overview <- paste0(trimws(settings$methods_overview), " Code version: ",
                     catalog$code_version[1], ".")
  methods <- list(methodStep = c(list(list(description = list(para = overview))), steps))

  maintenance <- list(description = list(para = paste0(
    "Revision ", revision, ". The dataset is rebuilt by rerunning the code",
    if (!is.null(changelog)) paste0("; each revision is logged in ", basename(changelog_file),
                                    " with its date and what changed"), ".")))
  if (!is.null(changelog)) {
    maintenance$changeHistory <- lapply(seq_len(nrow(changelog)), function(i) list(
      changeScope = changelog$scope[i],
      oldValue    = if (changelog$revision[i] <= 1) "none (first release)"
                    else paste("revision", changelog$revision[i] - 1),
      changeDate  = changelog$date[i],
      comment     = paste0("Revision ", changelog$revision[i], ": ", changelog$change[i])
    ))
  }

  creator <- list(
    individualName        = list(givenName = settings$creator$given_name,
                                 surName   = settings$creator$sur_name),
    organizationName      = settings$creator$organization,
    electronicMailAddress = settings$creator$email
  )

  dataset <- list(
    title              = paste0(trimws(settings$title), ": ", wname, " (", huc_label(huc), " ", huc, ")"),
    creator            = creator,
    pubDate            = format(Sys.Date()),
    abstract           = list(para = trimws(settings$abstract)),
    keywordSet         = list(list(keyword = as.list(unlist(settings$keywords)))),
    intellectualRights = list(para = trimws(settings$intellectual_rights)),
    coverage = list(geographicCoverage = list(
      geographicDescription = paste0(wname, " watershed (", huc_label(huc), " ", huc, ")",
                                     if (!is.na(states)) paste0(", ", states)),
      boundingCoordinates = list(
        westBoundingCoordinate  = as.character(round(bb[["xmin"]], 5)),
        eastBoundingCoordinate  = as.character(round(bb[["xmax"]], 5)),
        northBoundingCoordinate = as.character(round(bb[["ymax"]], 5)),
        southBoundingCoordinate = as.character(round(bb[["ymin"]], 5))
      )
    )),
    maintenance = maintenance,
    contact     = creator,
    methods     = methods,
    otherEntity = mapply(make_entity, names(files), unname(unlist(lapply(files, `[`, 1))),
                         SIMPLIFY = FALSE, USE.NAMES = FALSE)
  )

  eml <- list(
    packageId          = paste0("huc12-", huc, "-harmonized.", revision),
    system             = "local",
    dataset            = dataset,
    additionalMetadata = list(metadata = list(unitList = EML::set_unitList(eml_custom_units)))
  )

  dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
  EML::write_eml(eml, out_file)
  valid <- EML::eml_validate(out_file)
  if (!isTRUE(valid)) {
    stop("EML metadata did not validate:\n", paste(attr(valid, "errors"), collapse = "\n"),
         call. = FALSE)
  }
  out_file
}

#' Path to the EML settings template
#'
#' A YAML file with the parts of the EML metadata that can't be worked out
#' from the data: title, abstract, creator, keywords, license, and a methods
#' overview. Copy it, replace every `[bracketed]` value, and pass the copy to
#' [build_eml()] as `settings`.
#'
#' @return The path of `eml_settings_template.yml` in the installed package.
#' @export
#' @examples
#' cat(readLines(eml_settings_template()), sep = "\n")
#' \dontrun{
#' file.copy(eml_settings_template(), "eml_settings.yml")
#' }
eml_settings_template <- function() {
  system.file("extdata", "eml_settings_template.yml", package = "watershedharmonize",
              mustWork = TRUE)
}

# Settings from a YAML path or a list; stops on missing parts or leftover
# [placeholders].
read_eml_settings <- function(settings) {
  if (is.character(settings) && length(settings) == 1) {
    if (!requireNamespace("yaml", quietly = TRUE)) {
      stop("Reading settings from a file needs the yaml package: install.packages(\"yaml\")",
           call. = FALSE)
    }
    settings <- yaml::read_yaml(settings)
  }
  need <- c("title", "abstract", "creator", "keywords", "intellectual_rights", "methods_overview")
  missing <- setdiff(need, names(settings))
  if (length(missing) > 0) {
    stop("EML settings are missing: ", paste(missing, collapse = ", "),
         ". See eml_settings_template().", call. = FALSE)
  }
  values <- unlist(settings)
  if (any(grepl("^\\s*\\[", values))) {
    stop("Fill in the [bracketed] values in the EML settings first: ",
         paste(names(values)[grepl("^\\s*\\[", values)], collapse = ", "), call. = FALSE)
  }
  settings
}

# The first of several possible columns that exists, or NA.
first_column <- function(x, cols) {
  col <- intersect(cols, names(x))[1]
  if (is.na(col)) NA_character_ else as.character(x[[col]][1])
}

# Revisions, sorted, with dates as YYYY-MM-DD; NULL if the file is missing or empty.
read_changelog <- function(changelog_file) {
  if (!file.exists(changelog_file)) return(NULL)
  # UTF-8-BOM handles files saved by Excel
  cl <- utils::read.csv(changelog_file, stringsAsFactors = FALSE, fileEncoding = "UTF-8-BOM")
  if (nrow(cl) == 0) return(NULL)
  # Excel rewrites 2026-10-21 as 10/21/2026 when it saves a CSV
  parse_date <- function(x) {
    for (f in c("%Y-%m-%d", "%m/%d/%Y")) {
      d <- as.Date(trimws(x), format = f)
      if (!is.na(d)) return(format(d, "%Y-%m-%d"))
    }
    NA_character_
  }
  cl$date <- vapply(as.character(cl$date), parse_date, character(1), USE.NAMES = FALSE)
  bad <- is.na(cl$date)
  if (any(bad)) {
    stop("Unreadable dates in ", changelog_file, " (use YYYY-MM-DD); check revision(s) ",
         paste(cl$revision[bad], collapse = ", "), call. = FALSE)
  }
  cl[order(cl$revision), ]
}

# Units used in the data dictionary, mapped to EML unit names. Units not in
# EML's standard dictionary are defined in eml_custom_units.
eml_unit_map <- c(
  "m"                       = "meter",
  "km"                      = "kilometer",
  "km2"                     = "squareKilometer",
  "m/m"                     = "meterPerMeter",
  "degrees"                 = "degree",
  "km/km2"                  = "kilometerPerSquareKilometer",
  "1/m"                     = "reciprocalMeter",
  "mm/hr"                   = "millimeterPerHour",
  "m3/s"                    = "cubicMetersPerSecond",
  "m3"                      = "cubicMeter",
  "%"                       = "percent",
  "minute"                  = "minute",
  "year"                    = "nominalYear",
  "mm"                      = "millimeter",
  "cm"                      = "centimeter",
  "mm/yr"                   = "millimeterPerYear",
  "degC"                    = "celsius",
  "kg/kg"                   = "kilogramPerKilogram",
  "W/m2"                    = "wattPerMeterSquared",
  "m/s"                     = "metersPerSecond",
  "kPa"                     = "kilopascal",
  "K-factor (US customary)" = "kFactorUSCustomary",
  "MJ mm/ha/h/yr"           = "rusleErosivitySI",
  "t ha h/(ha MJ mm)"       = "rusleErodibilitySI",
  "t/ha/yr"                 = "tonnePerHectarePerYear"
)

eml_custom_units <- data.frame(
  id             = c("squareKilometer", "meterPerMeter", "millimeterPerHour",
                     "percent", "kFactorUSCustomary", "cubicMetersPerSecond",
                     "millimeterPerYear", "kilogramPerKilogram", "wattPerMeterSquared",
                     "kilometerPerSquareKilometer", "reciprocalMeter", "rusleErosivitySI",
                     "rusleErodibilitySI", "tonnePerHectarePerYear"),
  unitType       = c("area", "dimensionless", "speed", "dimensionless", "dimensionless",
                     "volumetricRate", "speed", "dimensionless", "irradiance",
                     "lengthPerArea", "lengthReciprocal", "dimensionless", "dimensionless",
                     "arealMassDensityRate"),
  parentSI       = c("squareMeter", "dimensionless", "metersPerSecond", "dimensionless",
                     "dimensionless", "cubicMetersPerSecond", "metersPerSecond",
                     "dimensionless", "wattPerMeterSquared", "perMeter", "perMeter",
                     "dimensionless", "dimensionless", "kilogramsPerSquareMeterPerSecond"),
  multiplierToSI = c("1000000", "1", "0.0000002777778", "0.01", "1", "1",
                     "0.00000000003168809", "1", "1", "0.001", "1", "1", "1",
                     "0.000003168809"),
  description    = c("square kilometer",
                     "meters of elevation change per meter of distance",
                     "millimeters per hour",
                     "percent",
                     paste("soil erodibility K-factor in US customary units",
                           "(ton acre hour per hundred acre foot ton-force inch);",
                           "listed as dimensionless only for EML unit typing"),
                     "cubic meters per second",
                     "millimeters per year (here, mean annual total)",
                     "kilograms of water vapor per kilogram of moist air",
                     "watts per square meter",
                     "kilometers of stream per square kilometer of watershed",
                     "per meter (surface curvature)",
                     paste("RUSLE rainfall erosivity in metric units (megajoule millimeter",
                           "per hectare per hour per year); listed as dimensionless only",
                           "for EML unit typing"),
                     paste("RUSLE soil erodibility in metric units (tonne hectare hour per",
                           "hectare megajoule millimeter); listed as dimensionless only for",
                           "EML unit typing"),
                     "metric tonnes of soil per hectare per year"),
  stringsAsFactors = FALSE
)

# Coded variables: each code and its definition, written as an enumerated
# domain instead of a number with units.
eml_code_lists <- rbind(data.frame(
  attributeName = "dist_last_severity",
  code          = c("0", "1", "2", "3"),
  definition    = c(
    paste("No severity class: disturbed, but the LANDFIRE SEVERITY label is not a",
          "severity class (e.g. No Severity, Increased Green, blank)"),
    paste("Low: LANDFIRE SEVERITY label beginning with Low or Unburned",
          "(e.g. Low, Low-Medium, Unburned/Low)"),
    paste("Medium: LANDFIRE SEVERITY label beginning with Medium or Moderate",
          "(e.g. Medium, Medium-High, Moderate, Moderate-Low, Moderate-High)"),
    "High: LANDFIRE SEVERITY label beginning with High"),
  stringsAsFactors = FALSE
), data.frame(
  attributeName = "flow_direction_d8",
  code          = c("0", "1", "2", "4", "8", "16", "32", "64", "128"),
  definition    = c("Flow leaves the watershed (outlet on the boundary)", "East", "Southeast",
                    "South", "Southwest", "West", "Northwest", "North", "Northeast"),
  stringsAsFactors = FALSE
))

# The EML attribute table for one layer, from the data dictionary.
eml_attribute_table <- function(dict, layer, is_raster) {
  d <- dict[dict$layer == layer, ]
  if (nrow(d) == 0) stop("No data dictionary rows for layer ", layer, call. = FALSE)
  d$units[is.na(d$units)] <- ""
  # Identifiers and codes are labels, not quantities, even when stored as
  # numbers (e.g. nhdplus_id, hydro_seq, feature_code): describe them as text
  is_id    <- grepl("(_id|_seq|_code)$", d$variable)
  # NLCD land cover years get the 16 class codes
  lc_vars <- d$variable[grepl("^land_cover_[0-9]{4}$", d$variable)]
  code_lists <- eml_code_lists
  if (length(lc_vars) > 0) {
    cl <- utils::read.csv(nlcd_classes_path())
    code_lists <- rbind(code_lists, do.call(rbind, lapply(lc_vars, function(v)
      data.frame(attributeName = v, code = as.character(cl$code), definition = cl$class,
                 stringsAsFactors = FALSE))))
  }
  # MTBS burn severity years get the severity classes
  fire_vars <- d$variable[grepl("^fire_severity_[0-9]{4}$", d$variable)]
  if (length(fire_vars) > 0) {
    fc <- utils::read.csv(mtbs_severity_classes_path())
    code_lists <- rbind(code_lists, do.call(rbind, lapply(fire_vars, function(v)
      data.frame(attributeName = v, code = as.character(fc$code), definition = fc$description,
                 stringsAsFactors = FALSE))))
  }
  is_coded <- d$variable %in% code_lists$attributeName
  cls  <- ifelse(is_coded, "factor",
                 ifelse(d$data_type == "character" | is_id, "character",
                        ifelse(d$data_type == "Date", "Date", "numeric")))
  unit <- ifelse(cls != "numeric", NA,
                 ifelse(d$units == "", "dimensionless", unname(eml_unit_map[d$units])))
  missing_unit <- cls == "numeric" & is.na(unit)
  if (any(missing_unit)) {
    stop("No EML unit for: ", paste(unique(d$units[missing_unit]), collapse = ", "),
         call. = FALSE)
  }
  attrs <- data.frame(
    attributeName       = d$variable,
    attributeDefinition = d$description,
    unit                = unit,
    numberType          = ifelse(cls == "numeric",
                                 ifelse(d$data_type == "integer", "integer", "real"), NA),
    formatString        = ifelse(cls == "Date", "YYYY-MM-DD", NA),
    definition          = ifelse(cls == "character", d$description, NA),
    stringsAsFactors    = FALSE
  )
  # Rasters store NoData as -9999 (vector layers use true NULLs instead)
  if (is_raster) {
    attrs$missingValueCode            <- "-9999"
    attrs$missingValueCodeExplanation <- paste("NoData: cell outside the watershed",
                                               "boundary or no source value")
  }
  list(attrs = attrs, cls = cls,
       codes = code_lists[code_lists$attributeName %in% d$variable, ])
}

# The EML attributeList for one layer.
eml_attributes <- function(dict, layer, is_raster) {
  t <- eml_attribute_table(dict, layer, is_raster)
  # EML warns about every unit not in its standard dictionary. Those units
  # are defined in eml_custom_units, so that reminder is muffled; any other
  # warning still shows.
  withCallingHandlers(
    EML::set_attributes(t$attrs, factors = if (nrow(t$codes) > 0) t$codes else NULL,
                        col_classes = t$cls),
    warning = function(w) {
      if (grepl("not a recognized standard unit", conditionMessage(w))) {
        invokeRestart("muffleWarning")
      }
    }
  )
}
