# Write metadata into the data files themselves

Copies each layer's description, units, source, retrieval date,
processing, and package version into its GeoTIFF and GeoPackage files,
so a file copied on its own still says what it is. GIS software shows
these items: in QGIS under Layer Properties \> Information, in ArcGIS
Pro under Properties \> Source \> Raster Information, and in R with
`terra::describe(file)` or `sf::gdal_utils("info", file)`.

## Usage

``` r
embed_metadata(
  files,
  catalog_file = NULL,
  crosswalk_file = crosswalk_path(),
  code_version = NA_character_
)
```

## Arguments

- files:

  Named list of harmonized files, as given to
  [`build_data_dictionary()`](https://joelwise92.github.io/watershedharmonize/reference/build_data_dictionary.md):
  names are crosswalk layers.

- catalog_file:

  Optional layer catalog from
  [`build_layer_catalog()`](https://joelwise92.github.io/watershedharmonize/reference/build_layer_catalog.md),
  for the source items. Files not in the catalog (such as derived
  terrain layers) get the description, units, and package version only.

- crosswalk_file:

  The crosswalk holding descriptions and units.

- code_version:

  Text identifying the code that made the files, such as a git commit,
  added to the package version.

## Value

The paths of the files written, invisibly.

## Details

Rasters get the standard TIFF tags `TIFFTAG_IMAGEDESCRIPTION` (what the
values are, with units) and `TIFFTAG_SOFTWARE`, plus `variable`,
`units`, and the source items below. GeoPackages get the description in
the layer's `gpkg_contents` entry and one `variable_<name>` item per
column ("units; description"), plus the source items. Source items, when
the layer is in the layer catalog: `source`, `source_url`,
`source_version`, `retrieved`, `processing`, and `functions`. CSV tables
are left alone; the data dictionary describes them.

Each file is rewritten in place (a GeoTIFF stays a cloud-optimized
GeoTIFF, with its band statistics computed in full). On Windows a file
that is open in R or a GIS cannot be replaced: close it, or remove the R
objects that read it, first.

## Examples

``` r
if (FALSE) { # \dontrun{
embed_metadata(list(slope = "4_product/data/slope_100301030801_10m.tif"))
terra::describe("4_product/data/slope_100301030801_10m.tif")
} # }
```
