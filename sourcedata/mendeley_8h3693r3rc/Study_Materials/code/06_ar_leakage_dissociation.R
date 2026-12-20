# ==============================================================================
# 06_ar_leakage_dissociation.R
# Decisive test of WHY AR-prewhitened detection collapses under latency mismatch:
# leakage of the (mismatched) response into the AR noise estimate, versus a fixed
# attenuation by the whitening filter.
#
# For the CANONICAL detector we obtain the whitening filter four different ways,
# holding everything else fixed, and compare detection at a matched 5% FPR:
#   OLS      : no prewhitening (reference)
#   AR_resid : AR estimated from the model's OWN OLS residuals (the manuscript method).
#              Under template mismatch those residuals still contain the shifted
#              response, so the AR fit can absorb it and whitening cancels the signal.
#   AR_noise : AR estimated from the SIGNAL-FREE channel noise (oracle: the true noise
#              covariance). If the loss is leakage, this recovers sensitivity.
#   AR_fir   : AR estimated from the residuals of a flexible FIR fit, which are near
#              signal-free at every latency (a practical, near-unbiased estimate).
# All four use the same AIC Yule-Walker estimation; only the SOURCE of the residuals
# differs. If AR_noise and AR_fir recover toward OLS at a 4 s delay while AR_resid stays
# collapsed, the loss is signal leakage into the noise estimate, not fixed attenuation.
#
# DATA: same real recordings and injection as 02_realfnirs_detection.R (no wavelet, so
# this runs quickly). OUTPUT: Dissociation (sensitivity by variant x latency x SNR),
# Thresholds (per variant), and the raw runs.
# HOW TO RUN: set the working directory to Study_Materials and source this file.
# Keep QUICK = TRUE for a fast check; FALSE for the full run.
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
fir_bin_s       <- 2
latency_grid    <- c(0, 4, 8)
snr_grid        <- c(0.25, 0.5, 1)
target_fpr      <- 0.05
out_xlsx        <- "06_AR_Leakage_Dissociation.xlsx"

# ---------------- HELPERS ----------------
conv_open <- function(ev, k) stats::convolve(ev, rev(k), type = "open")[1:length(ev)]
ols_fit <- function(X, y){ XtX <- crossprod(X)
  XtXi <- tryCatch(solve(XtX), error = function(e) solve(XtX + diag(ncol(X)) * (1e-8 * mean(diag(XtX)))))
  b <- as.numeric(XtXi %*% crossprod(X, y)); r <- y - X %*% b; df <- length(y) - ncol(X); s2 <- sum(r^2) / max(df, 1)
  list(beta = b, V = s2 * XtXi, df = df) }
t_contrast <- function(f, cv){ if (is.null(f) || any(!is.finite(f$beta))) return(list(stat = NA, p = NA))
  est <- sum(cv * f$beta); se <- sqrt(as.numeric(t(cv) %*% f$V %*% cv)); tv <- est / se
  list(stat = tv, p = 2 * pt(abs(tv), f$df, lower.tail = FALSE)) }
# Estimate AR coefficients (AIC Yule-Walker), the same estimator the manuscript uses.
est_ar <- function(r, order_max){
  a <- tryCatch(ar(r, order.max = max(1, order_max), aic = TRUE, method = "yule-walker"), error = function(e) NULL)
  if (is.null(a) || length(a$ar) == 0) numeric(0) else a$ar }
# Apply the (1 - AR) whitening filter defined by phi to y and X, then refit by OLS.
whiten_apply <- function(y, X, phi){
  if (length(phi) == 0) return(ols_fit(X, y))
  flt <- function(z) as.numeric(stats::filter(z, c(1, -phi), method = "convolution", sides = 1))
  yw <- flt(y); Xw <- apply(X, 2, flt); ok <- stats::complete.cases(cbind(yw, Xw))
  ols_fit(Xw[ok, , drop = FALSE], yw[ok]) }
fir_design <- function(ev, nfir, binw){ on <- which(ev > 0); M <- matrix(0, length(ev), nfir)
  for (k in 0:(nfir - 1)) for (s in on){ i0 <- s + k*binw; i1 <- min(s + (k+1)*binw - 1, length(ev)); if (i0 <= length(ev)) M[i0:i1, k+1] <- 1 }; M }
read_snirf <- function(path, data_grp = "data1"){ f <- H5File$new(path, mode = "r"); on.exit(f$close_all())
  base <- paste0("nirs/", data_grp, "/"); Y <- f[[paste0(base, "dataTimeSeries")]][,]; tm <- as.numeric(f[[paste0(base, "time")]][])
  if (nrow(Y) != length(tm) && ncol(Y) == length(tm)) Y <- t(Y); list(Y = Y, time = tm, fs = 1 / median(diff(tm))) }

# ---------------- DISCOVER + fs-DEPENDENT PIECES ----------------
stopifnot(length(snirf_paths) >= 1)
if (QUICK) snirf_paths <- snirf_paths[1]
dat0 <- read_snirf(snirf_paths[1], data_grp); fs <- dat0$fs; dt <- 1 / fs; nch <- ncol(dat0$Y)
if (QUICK) { target_channels <- head(seq_len(nch), 8); n_offset <- 1 } else { target_channels <- unique(round(seq(1, nch, length.out = 16))); n_offset <- 2 }
ar_order_max <- round(fs)                                   # AIC cap (~1 s of lags), as in 02
binw <- round(fir_bin_s * fs); nfir <- floor(min(post_win_s, between_cond_s) / fir_bin_s)

t_hrf <- seq(0, post_win_s + max(latency_grid) + 8, by = dt)
canon <- HRF_SPMG1(t_hrf); canon <- canon / max(canon)
impulse_vec <- function(onsets_s, N){ v <- numeric(N); idx <- round(onsets_s * fs) + 1; idx <- idx[idx >= 1 & idx <= N]; v[idx] <- 1; v }
prep <- function(x){ x <- as.numeric(x); x[!is.finite(x)] <- mean(x[is.finite(x)])
  if (preprocess == "detrend") x <- residuals(lm(x ~ seq_along(x))); as.numeric(scale(x)) }
make_sched <- function(N, offset_s){ dur <- (N - 1) * dt
  e <- seq(edge_pad_s + offset_s, dur - edge_pad_s - post_win_s, by = event_spacing_s); cc <- e + between_cond_s; cc <- cc[cc < dur - post_win_s]
  n <- min(length(e), length(cc)); if (n < 4) return(NULL); list(exp = e[1:n], ctrl = cc[1:n]) }

# Canonical detection under four whitening sources, on one series.
# `noise` is the signal-free channel noise used for the AR_noise (oracle) estimate.
score_dissoc <- function(y, noise, exp_on, ctrl_on){
  N <- length(y); one <- rep(1, N); cvec <- c(0, 1, -1)
  re <- conv_open(impulse_vec(exp_on, N), canon); rc <- conv_open(impulse_vec(ctrl_on, N), canon)
  Xc <- cbind(one, re, rc)
  fols    <- ols_fit(Xc, y); d_ols <- t_contrast(fols, cvec)
  r_resid <- as.numeric(y - Xc %*% fols$beta)
  d_resid <- t_contrast(whiten_apply(y, Xc, est_ar(r_resid, ar_order_max)), cvec)   # biased under mismatch
  d_noise <- t_contrast(whiten_apply(y, Xc, est_ar(noise,   ar_order_max)), cvec)   # oracle: true noise
  FE <- fir_design(impulse_vec(exp_on, N), nfir, binw); FC <- fir_design(impulse_vec(ctrl_on, N), nfir, binw)
  Xf <- cbind(one, FE, FC); ffir <- ols_fit(Xf, y); r_fir <- as.numeric(y - Xf %*% ffir$beta)
  d_fir   <- t_contrast(whiten_apply(y, Xc, est_ar(r_fir, ar_order_max)), cvec)     # near-unbiased (FIR residuals)
  data.frame(variant = c("OLS", "AR_resid", "AR_noise", "AR_fir"),
             stat = c(d_ols$stat, d_resid$stat, d_noise$stat, d_fir$stat),
             p    = c(d_ols$p,    d_resid$p,    d_noise$p,    d_fir$p), stringsAsFactors = FALSE)
}

# ---------------- SWEEP: null + signal ----------------
cat("AR leakage dissociation (canonical; four whitening sources)...\n")
sig_rows <- list(); null_rows <- list(); si <- 0; ni <- 0
for (sp in snirf_paths) {
  dat <- read_snirf(sp, data_grp); subj <- basename(dirname(sp))
  if (abs(dat$fs - fs) > 1e-6) next
  for (ch in target_channels) {
    if (ch > ncol(dat$Y)) next
    raw0 <- prep(dat$Y[, ch]); N <- length(raw0)
    for (off in seq_len(n_offset)) {
      set.seed(ch * 100 + off); sch <- make_sched(N, runif(1, 0, event_spacing_s)); if (is.null(sch)) next
      r <- score_dissoc(raw0, raw0, sch$exp, sch$ctrl); ni <- ni + 1; null_rows[[ni]] <- r   # NULL (noise only)
      for (lat in latency_grid) {
        lk <- lag_hrf(HRF_SPMG1, lag = lat); k <- lk(t_hrf); k <- k / max(k)
        sig <- conv_open(impulse_vec(sch$exp, N), k); sds <- sd(sig)
        for (snr in snr_grid) {
          y <- sig + raw0 * (sds / snr)
          r <- score_dissoc(y, raw0, sch$exp, sch$ctrl); r$latency <- lat; r$snr <- snr
          si <- si + 1; sig_rows[[si]] <- r
        }
      }
    }
  }
  cat(sprintf("  %s\n", subj))
}
sig_df <- do.call(rbind, sig_rows); null_df <- do.call(rbind, null_rows)

# ---------------- CALIBRATE (per variant) + SENSITIVITY ----------------
thr <- aggregate(stat ~ variant, null_df, function(v) as.numeric(quantile(v, 1 - target_fpr, na.rm = TRUE)))
names(thr)[2] <- "calib_threshold"
typeI <- aggregate(p ~ variant, null_df, function(v) mean(v < 0.05, na.rm = TRUE)); names(typeI)[2] <- "typeI_nominal"
thr <- merge(thr, typeI, by = "variant")
sig_df <- merge(sig_df, thr[, c("variant", "calib_threshold")], by = "variant")
sig_df$hit <- as.integer(sig_df$stat > sig_df$calib_threshold)
sens <- aggregate(hit ~ variant + latency + snr, sig_df, mean); names(sens)[4] <- "sensitivity_at_5pct_FPR"
lv <- c("OLS", "AR_resid", "AR_noise", "AR_fir")
sens$variant <- factor(sens$variant, levels = lv); sens <- sens[order(sens$variant, sens$snr, sens$latency), ]; sens$variant <- as.character(sens$variant)
thr$variant  <- factor(thr$variant, levels = lv);  thr  <- thr[order(thr$variant), ]; thr$variant <- as.character(thr$variant)

# ---------------- OUTPUT ----------------
write.xlsx(list(Dissociation = sens, Thresholds = thr, SignalRuns = sig_df, NullRuns = null_df),
           file = out_xlsx, rowNames = FALSE)
cat("\nWrote:", out_xlsx, "\n\nType I per whitening source (target 0.05):\n"); print(thr, row.names = FALSE)
cat("\nCanonical sensitivity at a MATCHED 5% FPR, by whitening source:\n")
print(sens[, c("variant", "snr", "latency", "sensitivity_at_5pct_FPR")], row.names = FALSE)
