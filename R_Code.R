#!/usr/bin/env Rscript
# Longitudinal symptom network analysis using binary Ising models.
# Usage: Rscript R_Code.R --input data.csv --output results --periods T1,T2
# Input must contain one row per patient-period and binary symptom columns.

options(stringsAsFactors = FALSE)

parse_args <- function(args) {
  out <- list(input = NULL, output = "results", periods = "T1,T2,T3,T4,T5,T6",
              sheet = "R_data", boots = 1000L, cores = 1L)
  i <- 1L
  while (i <= length(args)) {
    key <- sub("^--", "", args[[i]])
    if (i == length(args)) stop("Missing value for --", key, call. = FALSE)
    val <- args[[i + 1L]]
    if (!key %in% names(out)) stop("Unknown option: --", key, call. = FALSE)
    out[[key]] <- val
    i <- i + 2L
  }
  if (is.null(out$input)) stop("Provide --input <CSV-or-XLSX-file>.", call. = FALSE)
  out$boots <- as.integer(out$boots)
  out$cores <- as.integer(out$cores)
  if (is.na(out$boots) || out$boots < 1L) stop("--boots must be a positive integer.", call. = FALSE)
  if (is.na(out$cores) || out$cores < 1L) stop("--cores must be a positive integer.", call. = FALSE)
  out$periods <- trimws(strsplit(out$periods, ",", fixed = TRUE)[[1]])
  out
}

needed <- c("IsingFit", "bootnet", "qgraph", "igraph", "readxl", "RColorBrewer")
missing <- needed[!vapply(needed, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing)) stop("Install required packages first: install.packages(c(",
                          paste(sprintf("'%s'", missing), collapse = ", "), "))", call. = FALSE)
invisible(lapply(needed, library, character.only = TRUE))

read_input <- function(path, sheet) {
  if (!file.exists(path)) stop("Input file does not exist: ", path, call. = FALSE)
  ext <- tolower(tools::file_ext(path))
  if (ext == "csv") return(utils::read.csv(path, check.names = FALSE))
  if (ext %in% c("xlsx", "xls")) return(as.data.frame(readxl::read_excel(path, sheet = sheet)))
  stop("Input must be .csv, .xlsx, or .xls.", call. = FALSE)
}

run_period <- function(dat, period, output_dir, boots, cores) {
  period_dir <- file.path(output_dir, period)
  dir.create(period_dir, recursive = TRUE, showWarnings = FALSE)
  if ("period" %in% names(dat)) dat <- dat[dat$period == period, , drop = FALSE]
  if (nrow(dat) < 2L) stop(period, ": fewer than two observations after period filtering.")
  # Retain numeric symptom columns only; metadata columns should be named explicitly
  # and removed before analysis. All retained observations must be binary.
  is_num <- vapply(dat, is.numeric, logical(1))
  x <- dat[, is_num, drop = FALSE]
  if (ncol(x) < 2L) stop(period, ": need at least two numeric symptom columns.")
  if (anyNA(x)) stop(period, ": missing values found; apply and report a documented policy first.")
  if (!all(vapply(x, function(z) all(z %in% c(0, 1)), logical(1))))
    stop(period, ": symptom columns must contain only 0/1 values.")
  keep <- vapply(x, function(z) length(unique(z)) > 1L, logical(1))
  if (any(!keep)) warning(period, ": removing constant symptom columns: ", paste(names(x)[!keep], collapse = ", "))
  x <- x[, keep, drop = FALSE]
  if (ncol(x) < 2L) stop(period, ": fewer than two non-constant symptom columns remain.")

  net <- bootnet::estimateNetwork(x, default = "IsingFit", tuning = 0.5)
  w <- bootnet::getWmat(net)
  utils::write.csv(w, file.path(period_dir, "adjacency_matrix.csv"), row.names = TRUE)
  cent <- qgraph::centrality_auto(w)$node.centrality
  utils::write.csv(cent, file.path(period_dir, "centrality.csv"), row.names = TRUE)

  # Walktrap uses non-negative edge weights; retain the absolute Ising weights
  # for community detection and keep the signed weights in the adjacency export.
  community_graph <- igraph::graph_from_adjacency_matrix(abs(w), mode = "undirected",
                                                          weighted = TRUE, diag = FALSE)
  community_fit <- igraph::cluster_walktrap(community_graph, weights = igraph::E(community_graph)$weight)
  membership <- data.frame(symptom = colnames(w), community = igraph::membership(community_fit))
  utils::write.csv(membership, file.path(period_dir, "communities.csv"), row.names = FALSE)

  grDevices::png(file.path(period_dir, "network.png"), width = 1800, height = 1400, res = 180)
  qgraph::qgraph(w, layout = "spring", labels = colnames(w), theme = "colorblind")
  grDevices::dev.off()
  grDevices::png(file.path(period_dir, "centrality.png"), width = 1800, height = 1400, res = 180)
  qgraph::centralityPlot(net, include = c("Strength", "Betweenness", "Closeness"), orderBy = "Strength")
  grDevices::dev.off()
  grDevices::png(file.path(period_dir, "communities.png"), width = 1800, height = 1400, res = 180)
  qgraph::qgraph(w, layout = "spring", labels = colnames(w), groups = split(membership$symptom, membership$community),
                 color = RColorBrewer::brewer.pal(max(3L, min(8L, length(unique(membership$community)))), "Set2"))
  grDevices::dev.off()

  if (boots > 0L) {
    nonparam <- bootnet::bootnet(net, nBoots = boots, type = "nonparametric", nCores = cores)
    utils::write.csv(nonparam$bootTable, file.path(period_dir, "edge_bootstrap.csv"), row.names = FALSE)
    utils::write.csv(nonparam$sampleTable, file.path(period_dir, "sample_estimates.csv"), row.names = FALSE)
    case <- bootnet::bootnet(net, nBoots = boots, type = "case", statistics = c("strength", "betweenness", "closeness"), nCores = cores)
    capture.output(bootnet::corStability(case), file = file.path(period_dir, "centrality_stability.txt"))
  }
  message("Finished ", period, " (n=", nrow(x), ", symptoms=", ncol(x), ")")
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
input_data <- read_input(args$input, args$sheet)
dir.create(args$output, recursive = TRUE, showWarnings = FALSE)
for (period in args$periods) run_period(input_data, period, args$output, args$boots, args$cores)
