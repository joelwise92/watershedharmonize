# Write EML metadata for a harmonized watershed dataset

Builds Ecological Metadata Language (EML) metadata for the final files
and checks it against the EML schema. Almost everything comes from files
the package already makes:

## Usage

``` r
build_eml(
  dictionary_file,
  catalog_file,
  watershed_file,
  files,
  settings,
  crs = 5070,
  resolution_m = 10,
  changelog_file = NULL,
  out_file = "4_product/eml.xml"
)
```

## Arguments

- dictionary_file:

  Path to the data dictionary.

- catalog_file:

  Path to the layer catalog.

- watershed_file:

  Path to the watershed boundary (raw or harmonized).

- files:

  Named list of final file paths, named as in the data dictionary's
  `layer` column.

- settings:

  A YAML file path, or a list with `title`, `abstract`, `creator`
  (`given_name`, `sur_name`, `organization`, `email`), `keywords`,
  `intellectual_rights`, and `methods_overview`.

- crs:

  EPSG code of the output coordinate system, for the file descriptions.

- resolution_m:

  Cell size in meters, for the raster descriptions.

- changelog_file:

  Optional CSV of revisions with columns `revision`, `date` (YYYY-MM-DD;
  dates Excel rewrote as MM/DD/YYYY are accepted), `scope`, and
  `change`.

- out_file:

  Where to write the EML.

## Value

The path of the EML file.

## Details

- the data dictionary
  ([`build_data_dictionary()`](https://joelwise92.github.io/watershedharmonize/reference/build_data_dictionary.md)):
  attribute names, definitions, units, and data types;

- the layer catalog
  ([`build_layer_catalog()`](https://joelwise92.github.io/watershedharmonize/reference/build_layer_catalog.md)):
  source, version, retrieval date, checksum, and processing for each
  layer, which become the methods;

- the watershed boundary: name, states, and bounding box.

The rest (title, abstract, creator, keywords, license, and a methods
overview) comes from `settings`. Start from the template:
`file.copy(eml_settings_template(), "eml_settings.yml")`, then fill it
in.

Each final file becomes an EML `otherEntity` with its format, size, MD5
checksum, and attributes. Raster attributes declare the -9999 NoData
value, `dist_last_severity` lists its codes, and units outside EML's
standard list (such as the K-factor) are defined in the file. If
`changelog_file` is given, the dataset carries its revision number and
change history.

Needs the EML package (and yaml, to read settings from a file):
`install.packages(c("EML", "yaml"))`.

## Examples

``` r
if (FALSE) { # \dontrun{
build_eml("4_product/data_dictionary.csv", "4_product/layer_catalog.csv",
          ws_final, files = list(watershed_boundary = ws_final, dem = dem_final),
          settings = "eml_settings.yml")
} # }
```
