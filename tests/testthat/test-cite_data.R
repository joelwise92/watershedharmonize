write_catalog <- function(dir, layers, dates, name = "layer_catalog.csv") {
  f <- file.path(dir, name)
  utils::write.csv(data.frame(layer = layers, source = "x", retrieved = dates), f, row.names = FALSE)
  f
}

test_that("each cataloged dataset gets its citation, with the date retrieved", {
  dir <- withr::local_tempdir()
  f <- write_catalog(dir, c("watershed_boundary", "dem", "streams", "waterbodies", "ownership",
                            "climate_gridmet", "terrain"),
                     c("2026-12-15 21:47:32 MST", "2026-12-15", "2026-12-15", "2026-12-16",
                       "2026-12-15", "2026-12-20", "2026-12-21"))
  x <- cite_data(f)
  expect_match(x[1], "^U.S. Geological Survey, 2026, Watershed Boundary Dataset \\(WBD\\), https://www.usgs.gov/.*Accessed 2026-12-15\\.$")
  pad <- x[grepl("PAD-US", x)]
  expect_equal(pad, paste("U.S. Geological Survey (USGS) Gap Analysis Project (GAP), 2024, Protected Areas",
                          "Database of the United States (PAD-US) 4: U.S. Geological Survey data release,",
                          "https://doi.org/10.5066/P96WBCHS. Accessed 2026-12-15."))
  expect_true(any(grepl("^Abatzoglou, J. T., 2013, Development of gridded surface .*International Journal of Climatology, 33, 121-131, https://doi.org/10.1002/joc.3413", x)))
  # Streams and waterbodies share NHDPlus HR: one entry, latest access; plus the user guide
  nhd <- x[grepl("National Hydrography Dataset Plus High Resolution \\(NHDPlus HR\\), https", x)]
  expect_length(nhd, 1)
  expect_match(nhd, "Accessed 2026-12-16")
  moore <- x[grepl("Moore, R. B., McKay", x)]
  expect_match(moore, "Dewald, T. G., and Hayes, L., 2025")
  expect_false(grepl("Accessed", moore))               # a report: no access date
  expect_match(x[length(x)], "^Wise, J\\., .*R package version")
  expect_no_warning(cite_data(f))                      # derived layers need no citation
})

test_that("markdown links, BibTeX entries, files, and unknown layers", {
  dir <- withr::local_tempdir()
  f <- write_catalog(dir, c("landcover", "geology", "mystery"), c("2026-12-15", "2026-12-15", "2026-12-15"))
  expect_warning(md <- cite_data(f, format = "markdown", include_package = FALSE), "No citation is listed for: mystery")
  expect_match(md[1], "<https://doi.org/10.5066/P94UXNTS>")
  bib <- suppressWarnings(cite_data(f, format = "bibtex", out_file = file.path(dir, "refs.bib")))
  expect_match(bib[1], "^@misc\\{usgs_annual_nlcd,")
  expect_match(bib[1], "doi = \\{10.5066/P94UXNTS\\}")
  expect_match(bib[2], "^@techreport\\{horton2017_sgmc,")
  expect_match(bib[2], "author = \\{Horton, J. D. and San Juan, C. A. and Stoeser, D. B.\\}")
  expect_match(bib[3], "^@misc\\{wise_watershedharmonize")
  expect_true(file.exists(file.path(dir, "refs.bib")))
  # Several catalogs: one entry per dataset, latest retrieval
  g <- write_catalog(dir, "landcover", "2027-01-02", name = "c2.csv")
  y <- suppressWarnings(cite_data(c(f, g), include_package = FALSE))
  expect_match(y[grepl("Annual NLCD", y)], "Accessed 2027-01-02")
})

test_that("every layer that downloads data has a citation", {
  refs <- utils::read.csv(data_citations_path(), na.strings = c("", "NA"))
  expect_true(all(c("watershed_boundary", "dem", "streams", "roads", "roads_tiger", "roads_blm",
                    "ownership", "landcover", "soils", "precip", "forest", "disturbance", "gauges",
                    "streamflow", "climate_gridmet", "climate_terraclimate", "fire", "snotel",
                    "waterbodies", "wetlands", "dams", "geology", "water_quality") %in% refs$layer))
  expect_true(all(is.na(refs$doi) | grepl("^10\\.", refs$doi)))
  expect_true(all(!is.na(refs$doi) | grepl("^https://", refs$url)))
})
