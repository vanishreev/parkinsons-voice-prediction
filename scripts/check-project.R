# Verify setup without reading participant records or executing analysis chunks.
if (!file.exists("_quarto.yml") || !file.exists("03_code/modeling.qmd")) {
  stop("Run this script from the repository root.")
}
packages <- c("glmnet", "grpnet", "WeightSVM", "flextable", "ggplot2",
              "MASS", "knitr", "rmarkdown")
missing <- packages[!vapply(packages, requireNamespace, logical(1L), quietly = TRUE)]
if (length(missing)) stop("Restore renv.lock first. Missing: ", paste(missing, collapse = ", "))
if (!file.exists("02_data/raw/pd_speech_features.csv")) {
  stop("Missing raw CSV. See 02_data/README.md.")
}

# Parse each R chunk without evaluating it.
sources <- c("03_code/prepdata.qmd", "03_code/eda.qmd",
             "03_code/modeling.qmd")
count <- 0L
for (path in sources) {
  lines <- readLines(path, warn = FALSE)
  inside <- FALSE
  code <- character()
  for (line in lines) {
    if (grepl("^```\\{r(?:[ ,}])", line, perl = TRUE)) {
      if (inside) stop("Unexpected nested R chunk: ", path)
      inside <- TRUE
      count <- count + 1L
    } else if (inside && grepl("^```[[:space:]]*$", line)) {
      inside <- FALSE
      code <- c(code, "")
    } else if (inside) code <- c(code, line)
  }
  if (inside) stop("Unclosed R chunk: ", path)
  invisible(parse(text = code))
}
invisible(parse("03_code/explore_pca.R"))
cat("Setup check passed:", count, "R chunks and the optional PCA script parsed.\n")
cat("Input path exists. No records were read and no models were fitted or scored.\n")
