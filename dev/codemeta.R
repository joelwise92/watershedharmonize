# Writes codemeta.json (software metadata read by Zenodo, Software Heritage,
# and other indexes) from DESCRIPTION. Run from the package folder after
# changing the version, description, or dependencies:
#   source("dev/codemeta.R")
d <- read.dcf("DESCRIPTION")[1, ]
deps <- function(field) {
  if (is.na(d[field])) return(list())
  x <- trimws(strsplit(gsub("\n", " ", d[field]), ",")[[1]])
  x <- x[nzchar(x)]
  lapply(x, function(p) {
    name <- sub("\\s*\\(.*$", "", p)
    ver  <- if (grepl("\\(", p)) sub(".*\\((.*)\\).*", "\\1", p) else NULL
    c(list("@type" = "SoftwareApplication", identifier = name, name = name,
           provider = list("@type" = "Organization",
                           name = "Comprehensive R Archive Network (CRAN)",
                           url = "https://cran.r-project.org")),
      if (!is.null(ver)) list(version = ver))
  })
}
author <- eval(parse(text = d["Authors@R"]))
urls <- trimws(strsplit(d["URL"], ",")[[1]])
meta <- list(
  "@context" = "https://doi.org/10.5063/schema/codemeta-2.0",
  "@type" = "SoftwareSourceCode",
  identifier = d[["Package"]],
  name = paste0(d[["Package"]], ": ", d[["Title"]]),
  description = gsub("\\s+", " ", d[["Description"]]),
  version = d[["Version"]],
  license = "https://spdx.org/licenses/MIT",
  codeRepository = urls[grepl("github.com", urls)][1],
  url = urls[1],
  issueTracker = d[["BugReports"]],
  programmingLanguage = list("@type" = "ComputerLanguage", name = "R",
                             url = "https://r-project.org"),
  runtimePlatform = if (!is.na(d["Depends"])) paste0("R ", sub(".*R \\(([^)]*)\\).*", "\\1",
                                                              d[["Depends"]])) else "R",
  author = lapply(author, function(a) list("@type" = "Person", givenName = a$given,
                                           familyName = a$family, email = a$email)),
  maintainer = lapply(author[vapply(author, function(a) "cre" %in% a$role, logical(1))],
                      function(a) list("@type" = "Person", givenName = a$given,
                                       familyName = a$family, email = a$email)),
  keywords = c("hydrology", "watershed", "geospatial", "harmonization", "terrain",
               "sediment connectivity", "wildfire", "EML", "metadata",
               "reproducible research", "R"),
  developmentStatus = "https://www.repostatus.org/#active",
  softwareRequirements = deps("Imports"),
  softwareSuggestions = deps("Suggests"),
  dateModified = format(Sys.Date())
)
jsonlite::write_json(meta, "codemeta.json", auto_unbox = TRUE, pretty = TRUE)
message("Wrote codemeta.json for version ", d[["Version"]])
