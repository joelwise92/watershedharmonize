# Path to the EML settings template

A YAML file with the parts of the EML metadata that can't be worked out
from the data: title, abstract, creator, keywords, license, and a
methods overview. Copy it, replace every `[bracketed]` value, and pass
the copy to
[`build_eml()`](https://joelwise92.github.io/watershedharmonize/reference/build_eml.md)
as `settings`.

## Usage

``` r
eml_settings_template()
```

## Value

The path of `eml_settings_template.yml` in the installed package.

## Examples

``` r
cat(readLines(eml_settings_template()), sep = "\n")
#> # Settings for the EML metadata written by watershedharmonize::build_eml().
#> # Everything else in the metadata comes from the data dictionary, the layer
#> # catalog, and the files themselves. Replace every [bracketed] value.
#> 
#> title: "[Short title of the dataset]"
#> 
#> abstract: >
#>   [What the dataset contains, where it came from, and what it is for.
#>   A few sentences.]
#> 
#> creator:
#>   given_name: "[Given name]"
#>   sur_name: "[Family name]"
#>   organization: "[Organization]"
#>   email: "[you@example.edu]"
#> 
#> keywords:
#>   - watershed
#>   - data harmonization
#> 
#> intellectual_rights: >
#>   [License for the dataset, such as CC BY 4.0. Source data from USGS, NRCS,
#>   NOAA, LANDFIRE, and the USDA Forest Service are public domain.]
#> 
#> methods_overview: >
#>   Each layer was downloaded by script with the watershedharmonize R package,
#>   saved unchanged with its source metadata, and logged with its source,
#>   version, and retrieval date. Layers were then reprojected to a common
#>   coordinate reference system, resampled to a common grid, masked to the
#>   watershed, and harmonized to consistent attribute names, units, and NoData
#>   values using a documented crosswalk. The steps below describe each layer.
if (FALSE) { # \dontrun{
file.copy(eml_settings_template(), "eml_settings.yml")
} # }
```
