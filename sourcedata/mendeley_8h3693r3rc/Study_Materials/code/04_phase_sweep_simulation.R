# ==============================================================================
# 04_phase_sweep_simulation.R
# Supplementary analysis: how sensitive is the phase-restricted wavelet detector to
# the phase-window half-width? (Reviewer request.)
#
# WHAT THIS DOES: the ablation (03_wavelet_ablation.R) shows the phase restriction is
# the detector's key mechanism. This script asks how much the choice of phase window
# matters, by sweeping the half-width over +/-2, +/-5, +/-10, and +/-20 degrees and
# reporting, for each, detection sensitivity at a matched 5% false-positive rate
# across injected latency and SNR. It compares ONLY across phase windows (there are
# no GLM comparators here) and produces a TABLE (no figure).
#
# DATA: none required. The series are SIMULATED exactly as in 01_simulation_latency_snr.R
# (a peak-normalized canonical HRF injected at experimental onsets in drift + 1/f +
# AR(1) noise). For each noisy series the continuous wavelet transform is computed
# ONCE; the four phase windows are then obtained by applying different phase masks to
# the same transform, so any difference is attributable to the window alone. Each
# phase window is calibrated to its own 5% false-positive rate from signal-free runs.
#
# OUTPUT (out_xlsx):
#   - PhaseSweep : per (phase window, SNR, latency), sensitivity at a matched 5% FPR
#   - Thresholds : per phase window, the calibrated 5% threshold and the nominal Type I rate
#   - SignalRuns / NullRuns : the raw per-run statistics
#
# HOW TO RUN: install the three libraries below and source this file. Keep
# QUICK = TRUE for a fast check; set FALSE for the full grid used in the supplement.
# ==============================================================================
rm(list = ls())
suppressMessages({ library(biwavelet); library(fmrihrf); library(openxlsx) })

# ---------------- CONFIG ----------------
fs              <- 10             # sampling rate (Hz); matches the simulation study
dt              <- 1 / fs
n_events        <- 30             # experimental (and control) events
event_spacing_s <- 60             # spacing between experimental onsets (s)
first_event_s   <- 100            # first experimental onset (s)
between_cond_s  <- 30             # control onset = experimental + 30 s (midpoint)
hrf_dur_s       <- 32             # HRF kernel length (s)
post_win_s      <- 24             # post-onset window for band power (s); < between_cond_s so windows do not overlap
band            <- c(6, 30)       # wavelet PERIOD band kept for the detector (s)
rho_ar          <- 0.4            # AR(1) coefficient of the composite noise
phase_grid      <- c(2, 5, 10, 20)    # phase-window half-widths to sweep (degrees)
latency_grid    <- c(0, 4, 8)     # injected HRF latencies (s)
snr_grid        <- c(0.1, 0.2, 0.3, 0.5)   # injected SNR = sd(clean signal)/sd(noise); low range where the phase window can matter (>= 0.5 saturates at ceiling with 30 events)
n_mc            <- 100            # Monte Carlo repetitions per (latency, SNR) cell
target_fpr      <- 0.05           # specificity at which sensitivity is compared
out_xlsx        <- "04_PhaseSweep_Simulation.xlsx"

QUICK           <- FALSE          # TRUE = fast sanity run (1 SNR, 10 reps)
if (QUICK) { snr_grid <- 0.2; n_mc <- 10 }

# ---------------- NOISE COMPONENTS (identical to 01_simulation_latency_snr.R) ----------------
pink_noise <- function(n){ z <- rnorm(n) + 1i*rnorm(n); Z <- fft(z); k <- 0:(n-1); k[1] <- 1
  as.numeric(scale(Re(fft(Z / sqrt(k), inverse = TRUE) / n))) }
lf_drift <- function(n, fs, cutoff_hz = 0.01){ win <- min(max(3L, round(fs / cutoff_hz)), n - 1)
  d <- stats::filter(rnorm(n), rep(1/win, win), sides = 2); d <- d[1:n]; d[is.na(d)] <- 0; as.numeric(scale(d)) }
ar1_noise <- function(n, rho = 0.3){ as.numeric(scale(as.numeric(stats::filter(rnorm(n), filter = rho, method = "recursive")))) }
draw_noise_unit <- function(n, fs, rho = 0.4, w_drift = 0.35, w_pink = 0.45, w_ar1 = 0.20){
  as.numeric(scale(w_drift*lf_drift(n, fs) + w_pink*pink_noise(n) + w_ar1*ar1_noise(n, rho))) }

# ---------------- HELPERS ----------------
conv_open   <- function(ev, k) stats::convolve(ev, rev(k), type = "open")[1:length(ev)]
impulse_vec <- function(onsets_s, N){ v <- numeric(N); idx <- round(onsets_s*fs) + 1; idx <- idx[idx >= 1 & idx <= N]; v[idx] <- 1; v }
mean_after_onsets <- function(time_vec, vec, onsets_s, win_s = post_win_s){
  sapply(onsets_s, function(on){ idx <- which(time_vec >= on & time_vec < (on + win_s))
    if (length(idx) == 0) NA_real_ else mean(vec[idx], na.rm = TRUE) }) }

# Compute the CWT ONCE, then return a band-limited power series for EACH phase window.
# do.sig = FALSE because only power, phase, period, and the cone of influence are used
# (the significance field is not part of the adopted detector). max.scale = 40 covers
# the 6 to 30 s band; the paired-t detector statistic is invariant to the power
# normalization, so this matches the simulation-study detector.
run_phase_variants <- function(y, t){
  wt_res <- wt(cbind(t, y), dt = dt, max.scale = 40, mother = "morlet", do.sig = FALSE)
  power  <- wt_res$power.corr
  ph     <- Arg(wt_res$wave) * 180 / pi
  coi_m  <- outer(wt_res$period, wt_res$coi, FUN = "<=")
  bidx   <- which(wt_res$period >= band[1] & wt_res$period <= band[2])
  setNames(lapply(phase_grid, function(pd){
    m <- (ph >= -pd) & (ph <= pd)
    colMeans((power * m * coi_m)[bidx, , drop = FALSE], na.rm = TRUE)
  }), paste0("phase", phase_grid))
}

# Detector statistic (paired t of post-onset band power, experimental vs control) for
# every phase window, on one series.
score_phase <- function(y, t, exp_on, ctrl_on){
  vars <- run_phase_variants(y, t)
  do.call(rbind, lapply(seq_along(phase_grid), function(i){
    a  <- vars[[i]]
    ep <- mean_after_onsets(t, a, exp_on); cp <- mean_after_onsets(t, a, ctrl_on)
    ok <- is.finite(ep) & is.finite(cp)
    tw <- if (sum(ok) > 1) t.test(ep[ok], cp[ok], paired = TRUE) else list(statistic = NA, p.value = NA)
    data.frame(phase_deg = phase_grid[i], stat = unname(tw$statistic), p = tw$p.value)
  }))
}

# ---------------- PRECOMPUTE schedule ----------------
exp_on  <- seq(first_event_s, by = event_spacing_s, length.out = n_events)
ctrl_on <- exp_on + between_cond_s
T_total <- event_spacing_s * n_events + 200
N       <- as.integer(T_total * fs)
t       <- seq(0, by = dt, length.out = N)
t_hrf   <- seq(0, hrf_dur_s, by = dt)
exp_imp <- impulse_vec(exp_on, N)

# ---------------- SIGNAL SWEEP: reps x latency x SNR (phase windows scored together) ----------------
cat(sprintf("Phase sweep: %d reps x %d latencies x %d SNR x %d phase windows...\n",
            n_mc, length(latency_grid), length(snr_grid), length(phase_grid)))
sig_rows <- list(); ri <- 0
for (m in 1:n_mc) {
  set.seed(m); raw <- draw_noise_unit(N, fs, rho_ar)      # noise fixed across lat/SNR within a rep
  for (lat in latency_grid) {
    lk <- lag_hrf(HRF_SPMG1, lag = lat); k <- lk(t_hrf); k <- k / max(k)  # canonical HRF delayed by `lat`
    sig <- conv_open(exp_imp, k); sds <- sd(sig)           # peak-normalized clean signal
    for (snr in snr_grid) {
      y <- sig + raw * (sds / snr)                         # signal + noise scaled to the target SNR
      r <- score_phase(y, t, exp_on, ctrl_on); r$latency <- lat; r$snr <- snr
      ri <- ri + 1; sig_rows[[ri]] <- r
    }
  }
  cat(sprintf("  rep %d/%d\n", m, n_mc))
}
sig_df <- do.call(rbind, sig_rows)

# ---------------- NULL SWEEP: signal-free noise ----------------
cat("Null sweep...\n"); null_rows <- list()
for (m in 1:n_mc) {
  set.seed(10000 + m); y <- draw_noise_unit(N, fs, rho_ar)
  null_rows[[m]] <- score_phase(y, t, exp_on, ctrl_on)
}
null_df <- do.call(rbind, null_rows)

# ---------------- CALIBRATE (each phase window to its own 5% FPR) + SUMMARIZE ----------------
thr_tab <- data.frame(
  phase_deg       = phase_grid,
  calib_threshold = sapply(phase_grid, function(pd) as.numeric(quantile(null_df$stat[null_df$phase_deg == pd], 1 - target_fpr, na.rm = TRUE))),
  typeI_nominal   = sapply(phase_grid, function(pd) mean(null_df$p[null_df$phase_deg == pd] < 0.05, na.rm = TRUE)),
  stringsAsFactors = FALSE)

sig_df <- merge(sig_df, thr_tab[, c("phase_deg", "calib_threshold")], by = "phase_deg")
sig_df$hit <- as.integer(sig_df$stat > sig_df$calib_threshold)
sens <- aggregate(hit ~ phase_deg + latency + snr, sig_df, mean)
names(sens)[4] <- "sensitivity_at_5pct_FPR"
sens <- sens[order(sens$phase_deg, sens$snr, sens$latency), ]

# ---------------- OUTPUT ----------------
write.xlsx(list(PhaseSweep = sens, Thresholds = thr_tab, SignalRuns = sig_df, NullRuns = null_df),
           file = out_xlsx, rowNames = FALSE)
cat("\nWrote:", out_xlsx, "\n\nNominal Type I per phase window (target 0.05):\n"); print(thr_tab, row.names = FALSE)
cat("\nSensitivity at a MATCHED 5% FPR, by phase window:\n")
print(sens[, c("phase_deg", "snr", "latency", "sensitivity_at_5pct_FPR")], row.names = FALSE)
