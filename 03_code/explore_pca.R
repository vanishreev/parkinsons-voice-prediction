# Exploratory analysis: principal components followed by simple classifiers.
#
# This script is separate from the project documents. It reads the training recordings
# and the saved folds, writes only to 04_results/exploratory, and changes nothing else.
# The test recordings are not opened.
#
# Run it with the working directory set to 03_code
# (RStudio: Session > Set Working Directory > To Source File Location).
#
# What it does: in each outer fold of each repeat, the features are standardized and the
# principal components are computed on the fitting participants only. Each classifier is
# then fitted on the first k components and scored on the held-out participants.
# The number of components k is not tuned inside the folds; every k is reported.
# The lowest error over k is therefore optimistic and is not comparable, as it stands,
# with the nested results of the main analysis.
# Only class-balanced weights are used here (not the class + gender weights).

library(MASS)        # lda
library(WeightSVM)   # wsvm, an SVM that accepts a weight per recording
library(ggplot2)

# ---- Data and folds -------------------------------------------------------------------

# Read the training recordings, the folds and the list of feature columns.
pd_train   <- readRDS("../02_data/processed/train_recordings.rds")
folds      <- readRDS("../02_data/processed/folds.rds")
dictionary <- read.csv("../02_data/processed/feature_dictionary.csv")

X    <- as.matrix(pd_train[dictionary$column[dictionary$role == "predictor"]])
y    <- pd_train$class
ids  <- pd_train$id
part <- folds$outer[order(folds$outer$id), ]
stopifnot(nrow(X) == 495, ncol(X) == 717, nrow(part) == 165, setequal(part$id, ids))

# Folder for the output of this script.
out_dir <- "../04_results/exploratory"
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

# Numbers of components to try.
k_values <- c(2, 5, 10, 20, 30, 50, 100)

# ---- Small helpers --------------------------------------------------------------------

# Standardize x with the mean and standard deviation of the reference recordings.
standardize_with <- function(x, reference) {
  spread <- apply(reference, 2, sd)
  spread[spread == 0] <- 1
  scale(x, center = colMeans(reference), scale = spread)
}

# Give each class the same total weight.
class_weights <- function(class) {
  w <- 1 / as.numeric(table(class)[as.character(class)])
  w / mean(w)
}

# The six metrics of the main analysis, from participant-level scores (above 0.5 means PD).
score_metrics <- function(class, score) {
  is_pd <- score > 0.5
  controls_error <- mean(is_pd[class == 0])
  pd_error       <- mean(!is_pd[class == 1])
  c(balanced_error    = (controls_error + pd_error) / 2,
    auc               = (mean(rank(score)[class == 1]) - (sum(class == 1) + 1) / 2) / sum(class == 0),
    controls_error    = controls_error,
    pd_error          = pd_error,
    accuracy          = mean(is_pd == (class == 1)),
    balanced_accuracy = 1 - (controls_error + pd_error) / 2)
}
metric_labels <- c(balanced_error = "Balanced error", auc = "ROC AUC",
                   controls_error = "Controls error", pd_error = "PD error",
                   accuracy = "Accuracy", balanced_accuracy = "Balanced accuracy")

# ---- Classifiers ----------------------------------------------------------------------
# Each takes the component scores of the fitting recordings (z_fit), their class (y_fit),
# their weights (w) and the scores of the new recordings (z_new). Each returns one value
# per new recording between 0 and 1, where a value above 0.5 means PD.

# Logistic regression without a penalty.
fit_logistic <- function(z_fit, y_fit, w, z_new) {
  fit <- suppressWarnings(glm(y ~ ., data = data.frame(y = y_fit, z_fit),
                              family = binomial, weights = w))
  suppressWarnings(predict(fit, newdata = data.frame(z_new), type = "response"))
}

# Gaussian naive Bayes with equal prior probabilities for the two classes.
# (Multinomial naive Bayes needs counts; component scores are continuous and can be negative.)
fit_naive_bayes <- function(z_fit, y_fit, w, z_new) {
  log_density <- function(class) {
    centre <- colMeans(z_fit[y_fit == class, , drop = FALSE])
    spread <- apply(z_fit[y_fit == class, , drop = FALSE], 2, sd)
    density <- dnorm(z_new, rep(centre, each = nrow(z_new)), rep(spread, each = nrow(z_new)),
                     log = TRUE)
    rowSums(matrix(density, nrow = nrow(z_new)))
  }
  plogis(log_density(1) - log_density(0))
}

# Linear discriminant analysis with equal prior probabilities.
fit_lda <- function(z_fit, y_fit, w, z_new) {
  fit <- lda(z_fit, grouping = factor(y_fit, levels = c(0, 1)), prior = c(0.5, 0.5))
  predict(fit, z_new)$posterior[, "1"]
}

# Support vector machine. The decision value is oriented so that positive means PD.
fit_svm <- function(kernel, cost, scale) {
  function(z_fit, y_fit, w, z_new) {
    fit <- wsvm(z_fit, factor(y_fit, levels = c(0, 1)), weight = w,
                type = "C-classification", kernel = kernel, cost = cost, scale = scale)
    label <- predict(fit, z_new, decision.values = TRUE)
    value <- attr(label, "decision.values")
    stopifnot(ncol(value) == 1, colnames(value) %in% c("1/0", "0/1"))
    if (colnames(value) == "0/1") value <- -value
    plogis(value[, 1])
  }
}

# k nearest neighbours with class-weighted votes, so the larger class does not dominate.
fit_knn <- function(neighbours) {
  function(z_fit, y_fit, w, z_new) {
    # Squared distance from every new recording (rows) to every fitting recording (columns).
    distance <- outer(rowSums(z_new^2), rowSums(z_fit^2), "+") - 2 * z_new %*% t(z_fit)
    apply(distance, 1, function(d) {
      nearest <- order(d)[seq_len(neighbours)]
      sum(w[nearest] * y_fit[nearest]) / sum(w[nearest])
    })
  }
}

classifiers <- list(
  "Logistic regression"          = fit_logistic,
  "Gaussian naive Bayes"         = fit_naive_bayes,
  "Linear discriminant analysis" = fit_lda,
  "Linear SVM, cost 0.001"       = fit_svm("linear", 0.001, scale = FALSE),
  "Linear SVM, cost 0.01"        = fit_svm("linear", 0.01,  scale = FALSE),
  "Linear SVM, cost 0.1"         = fit_svm("linear", 0.1,   scale = FALSE),
  "Radial SVM, cost 1"           = fit_svm("radial", 1,     scale = TRUE),
  "Nearest neighbours, 5"        = fit_knn(5),
  "Nearest neighbours, 15"       = fit_knn(15)
)

# ---- Cross-validation -----------------------------------------------------------------

# One row per repeat, outer fold, classifier and number of components.
started <- Sys.time()
fold_results <- do.call(rbind, lapply(1:3, function(r) {
  fold_of_part <- part[[paste0("outer_r", r)]]
  do.call(rbind, lapply(1:5, function(fold) {

    # Recordings of the fitting participants and of the held-out participants.
    held_ids <- part$id[fold_of_part == fold]
    fit_rows <- which(!ids %in% held_ids)
    new_rows <- which(ids %in% held_ids)

    # Standardize and compute the components on the fitting recordings only.
    x_fit <- standardize_with(X[fit_rows, ], X[fit_rows, ])
    x_new <- standardize_with(X[new_rows, ], X[fit_rows, ])
    pca   <- prcomp(x_fit, center = FALSE, scale. = FALSE, rank. = max(k_values))
    z_fit_all <- pca$x
    z_new_all <- x_new %*% pca$rotation

    y_fit <- y[fit_rows]
    w     <- class_weights(y_fit)
    truth <- part$class[match(sort(unique(ids[new_rows])), part$id)]
    stopifnot(!anyNA(truth), all(truth %in% c(0, 1)))

    do.call(rbind, lapply(k_values, function(k) {
      z_fit <- z_fit_all[, 1:k, drop = FALSE]
      z_new <- z_new_all[, 1:k, drop = FALSE]
      do.call(rbind, lapply(names(classifiers), function(name) {
        # Score the recordings, average per participant, compute the metrics.
        score <- classifiers[[name]](z_fit, y_fit, w, z_new)
        score <- tapply(as.numeric(score), ids[new_rows], mean)
        stopifnot(length(score) == length(truth), !anyNA(score))
        data.frame(repeat_id = r, outer_fold = fold, classifier = name, components = k,
                   t(score_metrics(truth, score)))
      }))
    }))
  }))
}))
cat("Run time:", round(as.numeric(difftime(Sys.time(), started, units = "mins")), 1), "minutes\n")

# ---- Summary --------------------------------------------------------------------------

# Every classifier must have one result per repeat, fold and number of components.
stopifnot(nrow(fold_results) == 3 * 5 * length(k_values) * length(classifiers))

# Mean and standard error of every metric for each classifier and number of components.
# The mean is over the 15 folds. The standard error is computed within each repeat
# (five folds) and averaged over the three repeats, as in the main analysis.
summary_table <- do.call(rbind, lapply(
  split(fold_results, list(fold_results$classifier, fold_results$components), drop = TRUE),
  function(g) {
    means <- sapply(names(metric_labels), function(m) mean(g[[m]]))
    ses   <- sapply(names(metric_labels), function(m) mean(tapply(g[[m]], g$repeat_id, sd)) / sqrt(5))
    data.frame(classifier = g$classifier[1], components = g$components[1],
               t(means), t(setNames(ses, paste0(names(metric_labels), "_se"))))
  }))
summary_table <- summary_table[order(summary_table$balanced_error), ]
rownames(summary_table) <- NULL

# Table A: balanced error of every classifier (rows) at every number of components (columns).
grid_table <- round(tapply(summary_table$balanced_error,
                           list(summary_table$classifier, summary_table$components), mean), 3)
grid_table <- grid_table[names(classifiers), ]

# Table B: all six metrics as "mean (standard error)", one row per classifier and number of
# components, ordered by balanced error.
all_metrics <- data.frame(
  Rank = seq_len(nrow(summary_table)),
  Classifier = summary_table$classifier,
  Components = summary_table$components,
  sapply(names(metric_labels), function(m)
    sprintf("%.3f (%.3f)", summary_table[[m]], summary_table[[paste0(m, "_se")]])))
names(all_metrics)[-(1:3)] <- metric_labels

# Table C: Table B restricted to the best number of components of each classifier.
best_metrics <- all_metrics[!duplicated(all_metrics$Classifier), ]

# Share of the variance held by the first k components, on all training recordings.
variance <- prcomp(standardize_with(X, X), center = FALSE)$sdev^2
variance_table <- data.frame(Components = k_values,
                             "Share of variance" = round(cumsum(variance)[k_values] / sum(variance), 3),
                             check.names = FALSE)

# Print everything in one place, and save the same text to a file.
show_results <- function() {
  cat("\n================ PCA EXPLORATION: RESULTS ================\n")
  cat("Mean over 15 outer folds (3 repeats x 5 folds). Standard error in brackets.\n")
  cat("Reference from the main analysis: lasso on all features, balanced error 0.218.\n")
  cat("\n--- Share of variance in the first k components ---\n")
  print(variance_table, row.names = FALSE)
  cat("\n--- Table A. Balanced error: classifier (rows) by number of components (columns) ---\n")
  print(grid_table)
  cat("\n--- Table C. Each classifier at its best number of components, all metrics ---\n")
  print(best_metrics, row.names = FALSE, right = FALSE)
  cat("\n--- Table B. Every classifier and number of components, all metrics ---\n")
  print(all_metrics, row.names = FALSE, right = FALSE)
}
old_width <- options(width = 200)
show_results()
sink(file.path(out_dir, "pca_results.txt")); show_results(); sink()
options(old_width)

write.csv(fold_results, file.path(out_dir, "pca_fold_results.csv"), row.names = FALSE)
write.csv(all_metrics,  file.path(out_dir, "pca_all_metrics.csv"),  row.names = FALSE)
write.csv(best_metrics, file.path(out_dir, "pca_best_metrics.csv"), row.names = FALSE)

# ---- Plot -----------------------------------------------------------------------------

# Balanced error against the number of components, one panel per classifier.
# The dashed line is the lasso from the main analysis (0.218), for orientation only.
plot_pca <- ggplot(summary_table, aes(components, balanced_error)) +
  geom_hline(yintercept = 0.218, linetype = "dashed", colour = "grey40") +
  geom_errorbar(aes(ymin = balanced_error - balanced_error_se,
                    ymax = balanced_error + balanced_error_se),
                width = 0, colour = "grey60") +
  geom_line(colour = "#2166AC") +
  geom_point(colour = "#2166AC") +
  scale_x_log10(breaks = k_values) +
  facet_wrap(~ factor(classifier, levels = names(classifiers))) +
  labs(x = "Number of principal components (log scale)", y = "Balanced error",
       title = "Exploratory: classifiers on principal components",
       subtitle = "Mean over 15 outer folds with one standard error. Dashed line: lasso on all features (0.218).") +
  theme_minimal(base_size = 12)

ggsave(file.path(out_dir, "pca_balanced_error.png"), plot_pca, width = 11, height = 8, dpi = 150)
print(plot_pca)
