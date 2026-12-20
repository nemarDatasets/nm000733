# ==============================================================================
# 01_simulation_latency_snr.R
# Simulation study: detection and latency robustness of a phase-restricted
# wavelet detector versus standard GLM-family detectors, on synthetic noise.
#
# WHAT THIS SCRIPT DOES (one sentence): it generates a single-channel time series
# (a known canonical HRF placed at "experimental" event onsets, embedded in
# realistic structured noise), sweeps the hemodynamic LATENCY and the SIGNAL-TO-
# NOISE RATIO, and for every (latency, SNR) cell repeats the simulation many
# times (Monte Carlo) to measure, for each detector, how often it detects the
# response and how accurately it recovers the response amplitude.
#
# METHODS COMPARED (all run on the SAME noisy series each repetition):
#   - canonical    : ordinary GLM with a fixed canonical HRF regressor (t-test)
#   - informed     : GLM with canonical + temporal-derivative basis (F-test)
#   - FIR          : finite-impulse-response GLM (fully flexible shape, F-test)
#   - wavelet      : phase-restricted continuous wavelet transform band power
#                    (the paper's HRF-agnostic detector)
#
# OUTPUTS (written to out_xlsx):
#   - Summary : per (method, latency, SNR): detection_rate (fraction of reps with
#               p<.05), amp_mean / amp_bias / amp_rmse (amplitude vs true peak=1),
#               amp_ci95 (95% CI half-width across reps), n (reps)
#   - RawRuns : every per-rep statistic (long format)
#   - TypeI   : false-positive rate per method on pure noise (no signal)
#   plus a PDF of detection-rate and amplitude-recovery curves.
#
# HOW TO RUN: open in R, install the three libraries below, then source the file.
#   Keep QUICK_TEST = TRUE for a fast sanity run; set FALSE to reproduce the
#   full published numbers (slower: many Monte Carlo reps over the full grid).
#
# INTERPRETATION NOTE: the t-statistic (1 df contrasts) and the F-statistic
# (multi-df) are NOT comparable in magnitude across methods, and a single run's
# significance near the latency "cancellation point" is unstable. Compare methods
# on DETECTION RATE and AMPLITUDE ERROR across many reps, not on raw t/F.
# ==============================================================================

rm(list = ls())                       # start from a clean workspace (reproducibility)
suppressMessages({
  library(biwavelet)   # wt(): continuous wavelet transform (the detector core)
  library(fmrihrf)     # HRF_SPMG1 (canonical HRF), HRF_SPMG2 (canonical+derivative), lag_hrf (shift HRF)
  library(openxlsx)    # write.xlsx(): multi-sheet Excel output
})

# ============================================================
# 0) CONFIG   (every tunable parameter lives here)
# ============================================================
fs               <- 10            # sampling rate (Hz). 10 Hz here; fNIRS acquisitions are similar.
dt               <- 1 / fs        # sampling period (s)
n_events         <- 30            # number of experimental events (and of control events)
event_spacing_s  <- 60            # time between consecutive experimental onsets (s)
first_event_s    <- 100           # onset of the first experimental event (s)
between_cond_s   <- 30            # control onset = experimental onset + this gap (s); = event_spacing/2 (midway)
hrf_dur_s        <- 32            # length of the HRF kernel (s); covers peak + undershoot
post_win_s       <- 24            # post-onset window used for band-power / event-average / FIR (s)
band             <- c(6, 30)      # wavelet PERIOD band kept for the detector (s); matches 02/03
phase_deg        <- 5             # phase-restriction half-window (degrees) around 0 (symmetric transients)
rho_ar           <- 0.4           # AR(1) coefficient of the autocorrelated noise component
fir_bin_s        <- 2             # FIR bin width (s)

latency_grid     <- 0:10          # ground-truth HRF delays to test (s). 0 = perfectly aligned.
snr_grid         <- c(0.5, 1, 2)  # signal-to-noise ratios: sd(clean signal) / sd(noise)
n_mc             <- 100           # Monte Carlo repetitions per (latency, SNR) cell (raise for tighter CIs)
do_wavelet       <- TRUE          # compute the wavelet detector (uses biwavelet; slow). FALSE skips it.
make_plots       <- TRUE          # write a PDF of summary curves
out_xlsx         <- "01_Method_Comparison_LatencySNR.xlsx"

QUICK_TEST       <- FALSE          # TRUE = fast sanity run (1 SNR, 5 reps). Set FALSE for full results.
if (QUICK_TEST) { snr_grid <- 1; n_mc <- 5 }

# ============================================================
# 1) HELPER FUNCTIONS
# ============================================================
# --- Noise components (each returns a length-n vector standardized to mean 0, SD 1) ---

# pink_noise(): scale-free "1/f" noise. Build white noise in the frequency domain,
# divide its spectrum by sqrt(frequency) so power ~ 1/f, invert back to time.
pink_noise <- function(n) {
  z <- rnorm(n) + 1i * rnorm(n); Z <- fft(z)            # complex white noise -> its spectrum
  k <- 0:(n - 1); k[1] <- 1                             # frequency index (avoid divide-by-zero at DC)
  x <- Re(fft(Z / sqrt(k), inverse = TRUE) / n)         # shape spectrum by 1/sqrt(f), inverse FFT
  as.numeric(scale(x))                                  # standardize to unit SD
}
# lf_drift(): slow baseline drift. Low-pass white noise with a long moving-average
# window (~1/cutoff seconds) to leave only slow fluctuations (scanner/physiology drift).
lf_drift <- function(n, fs, cutoff_hz = 0.01) {
  win <- min(max(3L, round(fs / cutoff_hz)), n - 1)     # moving-average length in samples
  d <- stats::filter(rnorm(n), rep(1 / win, win), sides = 2)  # centered moving average of white noise
  d <- d[1:n]; d[is.na(d)] <- 0                         # trim/clean filter edge NAs
  as.numeric(scale(d))
}
# ar1_noise(): short-range temporally autocorrelated noise via a first-order
# autoregressive recursion x[t] = rho*x[t-1] + e[t].
ar1_noise <- function(n, rho = 0.3) {
  a <- as.numeric(stats::filter(rnorm(n), filter = rho, method = "recursive"))
  as.numeric(scale(a))
}
# draw_noise_unit(): the composite noise = weighted sum of drift + pink + AR(1),
# standardized to unit SD. Drawn ONCE per Monte Carlo rep, then rescaled per SNR,
# so that within a rep the noise realization is identical across latencies/SNRs.
draw_noise_unit <- function(n, fs, rho = 0.4,
                            w_drift = 0.35, w_pink = 0.45, w_ar1 = 0.20) {
  raw <- w_drift * lf_drift(n, fs) + w_pink * pink_noise(n) + w_ar1 * ar1_noise(n, rho)
  as.numeric(scale(raw))
}

# conv_open(): linear (non-circular) convolution of an event train with an HRF
# kernel, truncated to the original length. Used to build BOLD-like regressors.
conv_open <- function(ev, k) stats::convolve(ev, rev(k), type = "open")[1:length(ev)]

# ols_fit(): manual ordinary least squares. Returns coefficients, the coefficient
# covariance V = sigma^2 (X'X)^-1, residual df, and R^2. Manual (rather than lm())
# so multi-column design matrices are handled transparently with no formula parsing.
ols_fit <- function(X, y) {
  XtXi <- tryCatch(solve(crossprod(X)), error = function(e) NULL)  # (X'X)^-1; NULL if singular
  if (is.null(XtXi)) return(NULL)
  beta  <- XtXi %*% crossprod(X, y)                    # OLS estimate (X'X)^-1 X'y
  resid <- y - X %*% beta                              # residuals
  dfres <- length(y) - ncol(X)                         # residual degrees of freedom
  s2    <- sum(resid^2) / dfres                        # residual variance estimate
  list(beta = as.numeric(beta), V = s2 * XtXi, df = dfres,
       r2 = 1 - sum(resid^2) / sum((y - mean(y))^2))
}
# t_contrast(): t-statistic and two-sided p for a linear contrast c'beta (1 df).
t_contrast <- function(f, cvec) {
  est <- sum(cvec * f$beta)                            # contrast estimate c'beta
  se  <- sqrt(as.numeric(t(cvec) %*% f$V %*% cvec))    # its standard error
  tv  <- est / se
  list(stat = tv, p = 2 * pt(abs(tv), f$df, lower.tail = FALSE), est = est)
}
# F_contrast(): omnibus F-statistic and p for a multi-row contrast matrix C
# (used for the informed-basis and FIR models, where "exp vs control" spans
# several basis regressors).
F_contrast <- function(f, C) {
  Cb <- C %*% f$beta
  M  <- C %*% f$V %*% t(C)
  Fv <- as.numeric(t(Cb) %*% solve(M) %*% Cb) / nrow(C)
  list(stat = Fv, p = pf(Fv, nrow(C), f$df, lower.tail = FALSE))
}

# mean_after_onsets(): average a time series over the window [onset, onset+win)
# for each onset; returns one value per onset (used for the wavelet detector's
# per-event band power).
mean_after_onsets <- function(time_vec, vec, onsets_s, win_s = post_win_s) {
  sapply(onsets_s, function(on) {
    idx <- which(time_vec >= on & time_vec < (on + win_s))
    if (length(idx) == 0) return(NA_real_)
    mean(vec[idx], na.rm = TRUE)
  })
}
# impulse_vec(): build a 0/1 event train of length N with 1s at the given onsets.
impulse_vec <- function(onsets_s, N) {
  v <- numeric(N); idx <- round(onsets_s * fs) + 1; idx <- idx[idx >= 1 & idx <= N]; v[idx] <- 1; v  # +1: t=0 maps to sample 1 (matches 02/03)
}
# fir_design(): finite-impulse-response design matrix. Column k is a 0/1 boxcar
# covering the k-th post-onset time bin (width binw samples) after every event,
# so the GLM can estimate an arbitrary response shape with no HRF assumption.
fir_design <- function(ev, nfir, binw) {
  on <- which(ev > 0); M <- matrix(0, length(ev), nfir)
  for (k in 0:(nfir - 1)) for (s in on) {
    i0 <- s + k * binw; i1 <- min(s + (k + 1) * binw - 1, length(ev))
    if (i0 <= length(ev)) M[i0:i1, k + 1] <- 1
  }
  M
}

# run_wavelet_power(): the phase-restricted wavelet detector. Compute the complex
# Morlet CWT, then keep only coefficients that are (a) within +/- phase_deg of zero
# phase (symmetric, transient-like) and (b) inside
# the cone of influence (edge-safe). Average the surviving power over the HRF period
# band to get a band-limited power time series.
run_wavelet_power <- function(y, t) {
  wt_res <- wt(cbind(t, y), dt = dt, max.scale = 100, mother = "morlet",
               sig.level = 0.95, sig.test = 0, do.sig = TRUE)
  power  <- wt_res$power.corr                          # bias-corrected wavelet power
  ph     <- Arg(wt_res$wave) * 180 / pi                # instantaneous phase (degrees)
  m      <- (ph >= -phase_deg) & (ph <= phase_deg)     # phase mask: near-zero phase only
  coi_m  <- outer(wt_res$period, wt_res$coi, FUN = "<=") # cone-of-influence mask (period <= COI)
  masked <- power * m * coi_m                      # keep power only where all masks pass
  bidx   <- which(wt_res$period >= band[1] & wt_res$period <= band[2])  # rows in the HRF period band
  colMeans(masked[bidx, , drop = FALSE], na.rm = TRUE) # average over the band -> time series
}



# ============================================================
# 2) PRECOMPUTE   (event schedule and the fixed regressors)
# ============================================================
exp_on  <- seq(first_event_s, by = event_spacing_s, length.out = n_events)  # experimental onsets (s)
ctrl_on <- exp_on + between_cond_s                                          # control onsets (s)
T_total <- event_spacing_s * n_events + 200                                 # total duration (s); +200 s pad
N       <- as.integer(T_total * fs)                                         # total samples
t       <- seq(0, by = dt, length.out = N)                                  # time axis (s)

t_hrf      <- seq(0, hrf_dur_s, by = dt)                       # HRF time grid
canon      <- HRF_SPMG1(t_hrf); canon <- canon / max(canon)    # canonical HRF, PEAK-NORMALIZED so the
                                                               #   fitted amplitude beta ~ the true peak (=1)
basisM     <- HRF_SPMG2(t_hrf)                                 # 2-column basis: [canonical, temporal derivative]
exp_imp    <- impulse_vec(exp_on,  N)                          # experimental event train
ctrl_imp   <- impulse_vec(ctrl_on, N)                          # control event train

# Fixed regressors that do not depend on the noise or the injected latency
# (so they are built once, not inside the Monte Carlo loop):
rexp_c  <- conv_open(exp_imp,  canon);      rctrl_c <- conv_open(ctrl_imp, canon)   # canonical regressors
rexp_b1 <- conv_open(exp_imp,  basisM[, 1]); rexp_b2 <- conv_open(exp_imp,  basisM[, 2])  # informed (exp)
rctrl_b1<- conv_open(ctrl_imp, basisM[, 1]); rctrl_b2<- conv_open(ctrl_imp, basisM[, 2])  # informed (ctrl)
binw <- round(fir_bin_s * fs); nfir <- floor(post_win_s / fir_bin_s)                # FIR bin width / count
Fexp <- fir_design(exp_imp, nfir, binw); Fctrl <- fir_design(ctrl_imp, nfir, binw)  # FIR designs

# Contrast matrices for the multi-regressor (omnibus F) models:
C_inf <- rbind(c(0, 1, 0, -1, 0), c(0, 0, 1, 0, -1))  # informed: (exp canon = ctrl canon) AND (exp deriv = ctrl deriv)
C_fir <- matrix(0, nfir, 1 + 2 * nfir)                # FIR: every exp bin = matching control bin
for (k in 1:nfir) { C_fir[k, 1 + k] <- 1; C_fir[k, 1 + nfir + k] <- -1 }

# score_methods(): run every detector on one noisy series y and return a data frame
# with one row per method (detection statistic, p-value, detected flag, recovered
# amplitude, and amplitude error vs the true peak of 1).
score_methods <- function(y, mc, lat, snr) {
  one <- rep(1, N); out <- list()
  rec <- function(method, stat, p, amp) data.frame(
    mc = mc, latency = lat, snr = snr, method = method,
    stat = stat, p = p, detected = as.integer(is.finite(p) && p < 0.05),
    amp = amp, amp_err = amp - 1, stringsAsFactors = FALSE)

  # canonical-only GLM: fixed-template regressor; contrast exp - control (1 df t).
  f <- ols_fit(cbind(one, rexp_c, rctrl_c), y)
  d <- t_contrast(f, c(0, 1, -1)); out[["canonical"]] <- rec("canonical", d$stat, d$p, f$beta[2])

  # informed-basis GLM: canonical + temporal derivative per condition. Detection is
  # the omnibus F over both basis functions; amplitude is the peak of the fitted
  # response reconstructed from the experimental basis coefficients.
  fi <- ols_fit(cbind(one, rexp_b1, rexp_b2, rctrl_b1, rctrl_b2), y)
  Fi <- F_contrast(fi, C_inf)
  amp_i <- max(basisM %*% fi$beta[c(2, 3)])
  out[["informed"]] <- rec("informed", Fi$stat, Fi$p, amp_i)

  # FIR GLM: flexible per-bin response; detection = omnibus F over all bins;
  # amplitude = peak of the estimated experimental response (max over bins).
  ff <- ols_fit(cbind(one, Fexp, Fctrl), y)
  Ff <- F_contrast(ff, C_fir)
  out[["FIR"]] <- rec("FIR", Ff$stat, Ff$p, max(ff$beta[2:(1 + nfir)]))

  # wavelet band power (computed once for the detector)
  avg_ts <- if (do_wavelet) run_wavelet_power(y, t) else NULL
  if (do_wavelet) {
    # wavelet DETECTOR: paired t comparing mean band power in the post-onset window
    # for experimental vs control events. (No amplitude is defined for this detector.)
    ep <- mean_after_onsets(t, avg_ts, exp_on); cp <- mean_after_onsets(t, avg_ts, ctrl_on)
    ok <- is.finite(ep) & is.finite(cp)
    tw <- if (sum(ok) > 1) t.test(ep[ok], cp[ok], paired = TRUE) else list(statistic = NA, p.value = NA)
    out[["wavelet"]] <- rec("wavelet", unname(tw$statistic), tw$p.value, NA_real_)
  }
  do.call(rbind, out)
}

# ============================================================
# 3) MAIN SWEEP:  Monte Carlo  x  latency  x  SNR
# ============================================================
cat(sprintf("Running %d MC x %d latencies x %d SNR (wavelet=%s)...\n",
            n_mc, length(latency_grid), length(snr_grid), do_wavelet))
rows <- list(); ri <- 0
for (m in 1:n_mc) {
  set.seed(m)                                  # reproducible; fixes the noise draw for rep m
  raw <- draw_noise_unit(N, fs, rho_ar)        # unit-SD composite noise (same across lat/SNR within rep m)
  for (lat in latency_grid) {
    lk  <- lag_hrf(HRF_SPMG1, lag = lat); k <- lk(t_hrf); k <- k / max(k)  # canonical HRF delayed by `lat` s
    sig <- conv_open(exp_imp, k)               # clean signal: peak-normalized -> true peak amplitude = 1
    sds <- sd(sig)
    for (snr in snr_grid) {
      y <- sig + raw * (sds / snr)             # scale noise so sd(signal)/sd(noise) = snr
      ri <- ri + 1; rows[[ri]] <- score_methods(y, m, lat, snr)
    }
  }
  cat(sprintf("  rep %d/%d done\n", m, n_mc))
}
raw_rows <- do.call(rbind, rows)               # all per-rep results stacked (long format)

# ---- aggregate across reps: detection rate, amplitude bias/RMSE, 95% CI ----
keys <- unique(raw_rows[, c("latency", "snr", "method")])
summ <- do.call(rbind, lapply(1:nrow(keys), function(j) {
  s <- raw_rows[raw_rows$latency == keys$latency[j] & raw_rows$snr == keys$snr[j] &
                  raw_rows$method == keys$method[j], ]
  amp <- s$amp[is.finite(s$amp)]
  data.frame(
    latency = keys$latency[j], snr = keys$snr[j], method = keys$method[j],
    detection_rate = mean(s$detected, na.rm = TRUE),                 # fraction of reps with p<.05
    amp_mean = if (length(amp)) mean(amp) else NA,                   # mean recovered amplitude (true = 1)
    amp_bias = if (length(amp)) mean(amp) - 1 else NA,               # mean bias
    amp_rmse = if (length(amp)) sqrt(mean((amp - 1)^2)) else NA,     # root-mean-square error
    amp_ci95 = if (length(amp) > 1) 1.96 * sd(amp) / sqrt(length(amp)) else NA,  # 95% CI half-width
    n = nrow(s), stringsAsFactors = FALSE)
}))
summ <- summ[order(summ$method, summ$snr, summ$latency), ]

# ============================================================
# 4) TYPE I ERROR   (pure noise, no injected signal -> false-positive rate)
# ============================================================
# Run every detector on noise-only series; the detection rate here is the empirical
# false-positive rate (should be near the nominal 0.05 if a method is well calibrated).
null_rows <- list(); ni <- 0
for (m in 1:n_mc) {
  set.seed(10000 + m)                          # different seeds from the signal sweep
  y <- draw_noise_unit(N, fs, rho_ar)          # noise only, no signal
  ni <- ni + 1; null_rows[[ni]] <- score_methods(y, m, NA, NA)
}
null_raw <- do.call(rbind, null_rows)
typeI <- aggregate(detected ~ method, data = null_raw, FUN = mean)
names(typeI)[2] <- "false_positive_rate"

# ============================================================
# 5) OUTPUT
# ============================================================
write.xlsx(list(Summary = summ, RawRuns = raw_rows, TypeI = typeI),
           file = out_xlsx, rowNames = FALSE)
cat("\nWrote:", out_xlsx, "\n\nType I error (target 0.05):\n"); print(typeI)

# sanity print: at latency 0 the aligned detectors should detect strongly and
# recover amplitude near 1.
cat("\nSanity @ latency 0:\n")
print(summ[summ$latency == 0, c("method","snr","detection_rate","amp_mean","amp_rmse")])

# ---- optional plots: detection rate and amplitude recovery vs latency, per SNR ----
if (make_plots) tryCatch({
  pdf("Method_Comparison_plots.pdf", width = 9, height = 4)
  for (sn in snr_grid) {
    sub <- summ[summ$snr == sn, ]; meths <- unique(sub$method)
    op <- par(mfrow = c(1, 2), mar = c(4,4,3,1))
    plot(NA, xlim = range(latency_grid), ylim = c(0,1), xlab = "latency (s)",
         ylab = "detection rate", main = sprintf("Detection rate (SNR=%.2g)", sn))
    abline(h = 0.05, lty = 3, col = "grey")                          # nominal alpha reference line
    for (i in seq_along(meths)) { d <- sub[sub$method==meths[i],]; d<-d[order(d$latency),]
      lines(d$latency, d$detection_rate, type="b", col=i, pch=i) }
    legend("bottomleft", legend=meths, col=seq_along(meths), pch=seq_along(meths), bty="n", cex=.7)
    plot(NA, xlim = range(latency_grid), ylim = c(-0.4,1.2), xlab = "latency (s)",
         ylab = "estimated amplitude (true = 1)", main = sprintf("Amplitude recovery (SNR=%.2g)", sn))
    abline(h = 1, lty = 3, col = "grey")                            # true amplitude reference line
    for (i in seq_along(meths)) { d <- sub[sub$method==meths[i] & is.finite(sub$amp_mean),]; d<-d[order(d$latency),]
      if (nrow(d)) lines(d$latency, d$amp_mean, type="b", col=i, pch=i) }
    legend("bottomleft", legend=meths, col=seq_along(meths), pch=seq_along(meths), bty="n", cex=.7)
    par(op)
  }
  dev.off(); cat("Wrote: Method_Comparison_plots.pdf\n")
}, error = function(e) message("plotting skipped: ", conditionMessage(e)))
