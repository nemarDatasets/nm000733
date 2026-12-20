# ==============================================================================
# 05_ar_order_check.R
# Sanity check (Reviewer request): is the collapse of the AR-prewhitened GLMs under
# latency mismatch an artifact of the AR ORDER SELECTION, or a genuine effect?
#
# WHY: in the real-data comparison (Table 4) the canonical GLM's sensitivity at a
# matched 5% false-positive rate falls sharply once autoregressive prewhitening is
# added under latency mismatch (about 0.89 without prewhitening to about 0.01 with it,
# at a 4 s delay and SNR 0.5). This script confirms the effect is not specific to the
# AIC-selected order: it reruns the AR-prewhitened canonical and informed detectors at
# fixed AR orders (1, 2, 5, 10, 20) and, for reference, with the data-driven AIC order
# and with no prewhitening (OLS), reporting sensitivity at a matched 5% false-positive
# rate for each. It also summarizes the AIC-selected orders.
#
# MECHANISM (for interpretation): at a mismatched latency the fitted canonical
# regressor is out of phase with the true response, so the OLS residuals still contain
# the (shifted) response. An AR model fit to those residuals partly absorbs that
# structure, and prewhitening then removes it from the data, which suppresses the
# response. If the collapse held only for one AIC-chosen order it would be an artifact;
# here it is shown to hold across a range of fixed orders.
#
# DATA: same real recordings and injection as 02_realfnirs_detection.R (no wavelet, so
# this runs much faster). OUTPUT: ARorderCheck (sensitivity by method x AR setting x
# latency x SNR), Thresholds, AICorders (selected-order summary), and the raw runs.
#
# HOW TO RUN: set the working directory to the Study_Materials folder and source this
# file. Keep QUICK = TRUE for a fast check; FALSE for the full run.
# ==============================================================================
rm(list = ls())
suppressMessages({ library(hdf5r); library(fmrihrf); library(openxlsx) })
Sys.setenv(HDF5_USE_FILE_LOCKING = "FALSE")

# ---------------- CONFIG (matches 02_realfnirs_detection.R) ----------------
data_root <- "data"
if (!dir.exists(data_root)) for (cand in c("data", file.path("..","data"), file.path("Study_Materials","data"), file.path("..","Study_Materials","data"))) if (dir.exists(cand)) { data_root <- cand; break }
snirf_paths     <- list.files(data_root, pattern = "resting\\.snirf$", recursive = TRUE, full.names = TRUE)
data_grp        <- "data1"
QUICK           <- FALSE
preprocess      <- "detrend"
event_spacing_s <- 30
between_cond_s  <- 15
edge_pad_s      <- 30
post_win_s      <- 24
latency_grid    <- c(0, 4, 8)
snr_grid        <- c(0.25, 0.5, 1)
target_fpr      <- 0.05
ar_fixed        <- c(1, 2, 5, 10, 20)      # fixed AR orders to test
out_xlsx        <- "05_AR_Order_Check.xlsx"

# ---------------- HELPERS ----------------
conv_open <- function(ev, k) stats::convolve(ev, rev(k), type = "open")[1:length(ev)]
ols_fit <- function(X, y){ XtX <- crossprod(X)
  XtXi <- tryCatch(solve(XtX), error = function(e) solve(XtX + diag(ncol(X)) * (1e-8 * mean(diag(XtX)))))
  b <- as.numeric(XtXi %*% crossprod(X, y)); r <- y - X %*% b; df <- length(y) - ncol(X); s2 <- sum(r^2) / max(df, 1)
  list(beta = b, V = s2 * XtXi, df = df) }
t_contrast <- function(f, cv){ if (is.null(f) || any(!is.finite(f$beta))) return(list(stat = NA, p = NA))
  est <- sum(cv * f$beta); se <- sqrt(as.numeric(t(cv) %*% f$V %*% cv)); tv <- est / se
  list(stat = tv, p = 2 * pt(abs(tv), f$df, lower.tail = FALSE)) }
F_contrast <- function(f, C){ if (is.null(f) || any(!is.finite(f$beta))) return(list(stat = NA, p = NA))
  Cb <- C %*% f$beta; M <- C %*% f$V %*% t(C); Mi <- tryCatch(solve(M), error = function(e) NULL); if (is.null(Mi)) return(list(stat = NA, p = NA))
  Fv <- as.numeric(t(Cb) %*% Mi %*% Cb) / nrow(C); list(stat = Fv, p = pf(Fv, nrow(C), f$df, lower.tail = FALSE)) }

# Flexible AR prewhitening: fixed order (use_aic = FALSE) or AIC-selected (use_aic = TRUE).
# Returns the prewhitened data and design and the AR order actually used.
ar_prewhiten <- function(y, X, order_max, use_aic){
  b0 <- tryCatch(as.numeric(qr.solve(X, y)), error = function(e) NULL); if (is.null(b0)) return(NULL)
  r  <- as.numeric(y - X %*% b0)
  a  <- tryCatch(ar(r, order.max = max(1, order_max), aic = use_aic, method = "yule-walker"), error = function(e) NULL)
  phi <- if (is.null(a) || length(a$ar) == 0) numeric(0) else a$ar
  if (length(phi) == 0) return(list(y = y, X = X, order = 0))
  flt <- function(z) as.numeric(stats::filter(z, c(1, -phi), method = "convolution", sides = 1))
  yw <- flt(y); Xw <- apply(X, 2, flt)
  ok <- stats::complete.cases(cbind(yw, Xw)); list(y = yw[ok], X = Xw[ok, , drop = FALSE], order = length(phi)) }

read_snirf <- function(path, data_grp = "data1"){ f <- H5File$new(path, mode = "r"); on.exit(f$close_all())
  base <- paste0("nirs/", data_grp, "/"); Y <- f[[paste0(base, "dataTimeSeries")]][,]; tm <- as.numeric(f[[paste0(base, "time")]][])
  if (nrow(Y) != length(tm) && ncol(Y) == length(tm)) Y <- t(Y); list(Y = Y, time = tm, fs = 1 / median(diff(tm))) }

# ---------------- DISCOVER + fs-DEPENDENT PIECES ----------------
stopifnot(length(snirf_paths) >= 1)
if (QUICK) snirf_paths <- snirf_paths[1]
dat0 <- read_snirf(snirf_paths[1], data_grp); fs <- dat0$fs; dt <- 1 / fs; nch <- ncol(dat0$Y)
if (QUICK) { target_channels <- head(seq_len(nch), 8); n_offset <- 1 } else { target_channels <- unique(round(seq(1, nch, length.out = 16))); n_offset <- 2 }
ar_order_max <- round(fs)   # AIC cap (~1 s of lags), as in 02

t_hrf  <- seq(0, post_win_s + max(latency_grid) + 8, by = dt)
canon  <- HRF_SPMG1(t_hrf); canon <- canon / max(canon)
basisM <- HRF_SPMG2(t_hrf)
Cinf   <- rbind(c(0, 1, 0, -1, 0), c(0, 0, 1, 0, -1))
impulse_vec <- function(onsets_s, N){ v <- numeric(N); idx <- round(onsets_s * fs) + 1; idx <- idx[idx >= 1 & idx <= N]; v[idx] <- 1; v }
prep <- function(x){ x <- as.numeric(x); x[!is.finite(x)] <- mean(x[is.finite(x)])
  if (preprocess == "detrend") x <- residuals(lm(x ~ seq_along(x))); as.numeric(scale(x)) }
make_sched <- function(N, offset_s){ dur <- (N - 1) * dt
  e <- seq(edge_pad_s + offset_s, dur - edge_pad_s - post_win_s, by = event_spacing_s); cc <- e + between_cond_s; cc <- cc[cc < dur - post_win_s]
  n <- min(length(e), length(cc)); if (n < 4) return(NULL); list(exp = e[1:n], ctrl = cc[1:n]) }

# AR settings: OLS (no whitening), AIC (data-driven), then each fixed order.
settings <- c(
  list(list(name = "OLS(none)", whiten = FALSE, use_aic = FALSE, order_max = 0)),
  list(list(name = "AIC",       whiten = TRUE,  use_aic = TRUE,  order_max = ar_order_max)),
  lapply(ar_fixed, function(o) list(name = as.character(o), whiten = TRUE, use_aic = FALSE, order_max = o))
)

# Score canonical (t) and informed (F) detection on one series under one AR setting.
score_set <- function(y, exp_on, ctrl_on, st){
  N <- length(y); one <- rep(1, N)
  re  <- conv_open(impulse_vec(exp_on, N), canon);      rc  <- conv_open(impulse_vec(ctrl_on, N), canon)
  fe1 <- conv_open(impulse_vec(exp_on, N), basisM[,1]); fe2 <- conv_open(impulse_vec(exp_on, N), basisM[,2])
  fc1 <- conv_open(impulse_vec(ctrl_on, N), basisM[,1]); fc2 <- conv_open(impulse_vec(ctrl_on, N), basisM[,2])
  Xc <- cbind(one, re, rc); Xi <- cbind(one, fe1, fe2, fc1, fc2)
  if (!st$whiten) {
    dc <- t_contrast(ols_fit(Xc, y), c(0, 1, -1)); di <- F_contrast(ols_fit(Xi, y), Cinf); ord <- 0
  } else {
    pc <- ar_prewhiten(y, Xc, st$order_max, st$use_aic); pw <- ar_prewhiten(y, Xi, st$order_max, st$use_aic)
    dc <- if (is.null(pc)) list(stat = NA, p = NA) else t_contrast(ols_fit(pc$X, pc$y), c(0, 1, -1))
    di <- if (is.null(pw)) list(stat = NA, p = NA) else F_contrast(ols_fit(pw$X, pw$y), Cinf)
    ord <- if (is.null(pc)) NA else pc$order
  }
  rbind(data.frame(method = "canonical", ar = st$name, stat = dc$stat, p = dc$p, ar_used = ord, stringsAsFactors = FALSE),
        data.frame(method = "informed",  ar = st$name, stat = di$stat, p = di$p, ar_used = ord, stringsAsFactors = FALSE))
}

# ---------------- SWEEP: null + signal, all AR settings in one pass ----------------
cat("AR-order check (canonical and informed, across fixed AR orders)...\n")
sig_rows <- list(); null_rows <- list(); si <- 0; ni <- 0
for (sp in snirf_paths) {
  dat <- read_snirf(sp, data_grp); subj <- basename(dirname(sp))
  if (abs(dat$fs - fs) > 1e-6) next
  for (ch in target_channels) {
    if (ch > ncol(dat$Y)) next
    raw0 <- prep(dat$Y[, ch]); N <- length(raw0)
    for (off in seq_len(n_offset)) {
      set.seed(ch * 100 + off); sch <- make_sched(N, runif(1, 0, event_spacing_s)); if (is.null(sch)) next
      for (st in settings) {                                # NULL: noise only
        r <- score_set(raw0, sch$exp, sch$ctrl, st); ni <- ni + 1; null_rows[[ni]] <- r
      }
      for (lat in latency_grid) {                           # SIGNAL
        lk <- lag_hrf(HRF_SPMG1, lag = lat); k <- lk(t_hrf); k <- k / max(k)
        sig <- conv_open(impulse_vec(sch$exp, N), k); sds <- sd(sig)
        for (snr in snr_grid) {
          y <- sig + raw0 * (sds / snr)
          for (st in settings) {
            r <- score_set(y, sch$exp, sch$ctrl, st); r$latency <- lat; r$snr <- snr
            si <- si + 1; sig_rows[[si]] <- r
          }
        }
      }
    }
  }
  cat(sprintf("  %s\n", subj))
}
sig_df <- do.call(rbind, sig_rows); null_df <- do.call(rbind, null_rows)

# ---------------- CALIBRATE (per method x AR setting) + SENSITIVITY ----------------
thr   <- aggregate(stat ~ method + ar, null_df, function(v) as.numeric(quantile(v, 1 - target_fpr, na.rm = TRUE)))
names(thr)[3] <- "calib_threshold"
typeI <- aggregate(p ~ method + ar, null_df, function(v) mean(v < 0.05, na.rm = TRUE)); names(typeI)[3] <- "typeI_nominal"
thr <- merge(thr, typeI, by = c("method", "ar"))
sig_df <- merge(sig_df, thr[, c("method", "ar", "calib_threshold")], by = c("method", "ar"))
sig_df$hit <- as.integer(sig_df$stat > sig_df$calib_threshold)
sens <- aggregate(hit ~ method + ar + latency + snr, sig_df, mean); names(sens)[5] <- "sensitivity_at_5pct_FPR"

lv <- c("OLS(none)", "AIC", "1", "2", "5", "10", "20")
sens$ar <- factor(sens$ar, levels = lv); sens <- sens[order(sens$method, sens$ar, sens$snr, sens$latency), ]; sens$ar <- as.character(sens$ar)
thr$ar  <- factor(thr$ar, levels = lv);  thr  <- thr[order(thr$method, thr$ar), ]; thr$ar <- as.character(thr$ar)

# AIC-selected AR order distribution (canonical)
aic_ord <- sig_df$ar_used[sig_df$ar == "AIC" & sig_df$method == "canonical"]
aic_summary <- data.frame(mean = mean(aic_ord, na.rm = TRUE), median = median(aic_ord, na.rm = TRUE),
                          min = min(aic_ord, na.rm = TRUE), max = max(aic_ord, na.rm = TRUE), n = sum(!is.na(aic_ord)))

# ---------------- OUTPUT ----------------
write.xlsx(list(ARorderCheck = sens, Thresholds = thr, AICorders = aic_summary, SignalRuns = sig_df, NullRuns = null_df),
           file = out_xlsx, rowNames = FALSE)
cat("\nWrote:", out_xlsx, "\n\nAIC-selected AR order (canonical):\n"); print(aic_summary, row.names = FALSE)
cat("\nSensitivity at a MATCHED 5% FPR, canonical, by AR setting (rows: none/AIC/fixed orders):\n")
print(sens[sens$method == "canonical", c("ar", "snr", "latency", "sensitivity_at_5pct_FPR")], row.names = FALSE)
cat("\nSame for the informed basis:\n")
print(sens[sens$method == "informed", c("ar", "snr", "latency", "sensitivity_at_5pct_FPR")], row.names = FALSE)
