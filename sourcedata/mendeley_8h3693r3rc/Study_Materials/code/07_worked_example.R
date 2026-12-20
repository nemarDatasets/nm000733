# ==============================================================================
# 07_worked_example.R
# A didactic "worked example" of the phase-restricted wavelet detector on a
# single simulated channel. It carries one synthetic recording through every
# stage of the analysis and plots how the signal looks at each step:
#   (A) the simulated channel: clean injected response + composite noise,
#       with experimental/control onsets and post-onset windows marked;
#   (B) the continuous wavelet power (scalogram), with the 6-30 s analysis
#       band and the cone of influence marked;
#   (C) the coefficients that survive the phase restriction (|phase| <= 5 deg),
#       the cone of influence, and the band -- i.e. what the detector keeps;
#   (D) the band-limited masked power the detector actually tests, with the
#       per-event averages over each post-onset window;
#   (E) the resulting experimental-vs-control contrast (paired t-test).
#
# This figure is illustrative, not an experiment: it uses a short recording
# with a few well-separated events so each stage is legible. The noise model
# (drift + 1/f + AR(1)) and the detector settings mirror the main analysis.
#
# REQUIRES: biwavelet.   RUN: source this file; it writes WorkedExample.png/pdf.
# ==============================================================================

suppressMessages(library(biwavelet))
set.seed(11)

# ---------------- CONFIG ----------------
fs          <- 10          # Hz (as in the simulation study)
dt          <- 1 / fs
exp_onsets  <- c(40, 100, 160, 220)      # s; well separated for legibility
ctrl_offset <- 30                         # s; control window follows each event
post_win_s  <- 20          # s; post-onset averaging window
latency_s   <- 2           # s; injected delay of the response (set 0 for aligned)
snr         <- 1.0         # sd(signal)/sd(noise)
band        <- c(6, 30)    # s; analysis period band
phase_tol   <- 5 * pi / 180  # +/- 5 degrees, in radians
Tdur        <- max(exp_onsets) + ctrl_offset + post_win_s + 20
ctrl_onsets <- exp_onsets + ctrl_offset
tt          <- seq(0, Tdur, by = dt)
N           <- length(tt)

# ---------------- SIGNAL: canonical HRF (SPM double-gamma) ----------------
spm_hrf <- function(t, a1 = 6, a2 = 16, b1 = 1, b2 = 1, c = 1/6) {
  g <- function(t, a, b) ifelse(t < 0, 0, (b^a) * t^(a - 1) * exp(-b * t) / gamma(a))
  h <- g(t, a1, b1) - c * g(t, a2, b2)
  h / max(h)                              # peak-normalized
}
t_ker <- seq(0, 32, by = dt)
kernel <- spm_hrf(t_ker - latency_s)      # delay the kernel by latency_s
kernel[t_ker < latency_s] <- 0

impulse <- function(onsets) { v <- numeric(N); v[round(onsets * fs) + 1] <- 1; v }
clean   <- convolve(impulse(exp_onsets), rev(kernel), type = "open")[1:N]  # exp only

# ---------------- NOISE: drift + 1/f + AR(1), as in the study ----------------
colored <- function(n, beta) {            # beta=2 ~ drift(brown), beta=1 ~ pink(1/f)
  W <- fft(rnorm(n)); k <- seq_len(n) - 1
  f <- pmin(k, n - k); f[1] <- 1
  Re(fft(W / f^(beta / 2), inverse = TRUE)) / n
}
z <- function(x) as.numeric(scale(x))
drift <- z(colored(N, 2))
pink  <- z(colored(N, 1))
ar1   <- z(as.numeric(stats::filter(rnorm(N), 0.4, method = "recursive")))
noise <- z(0.35 * drift + 0.45 * pink + 0.20 * ar1)

y <- clean + noise * (sd(clean) / snr)    # inject at target SNR

# ---------------- WAVELET TRANSFORM (complex Morlet) ----------------
wv   <- wt(cbind(tt, y), mother = "morlet", do.sig = FALSE)
pw   <- wv$power.corr                      # bias-corrected power [scale x time]
ph   <- Arg(wv$wave)                        # instantaneous phase (rad) from coefficients
per  <- wv$period                          # period (s) per scale
coi  <- wv$coi                             # cone of influence (period units) per time

# ---------------- MASKS: band, phase, cone of influence ----------------
in_band  <- per >= band[1] & per <= band[2]
phase_ok <- abs(ph) <= phase_tol
coi_ok   <- outer(per, coi, FUN = function(p, c) p <= c)   # keep period <= coi
masked   <- pw * phase_ok * coi_ok
masked[!in_band, ] <- 0                                    # zero out-of-band scales

# band-limited detector series: mean surviving power over the band
detector <- colMeans(masked[in_band, , drop = FALSE])

# ---------------- PER-EVENT CONTRAST ----------------
win_mean <- function(onset) mean(detector[tt >= onset & tt < onset + post_win_s])
exp_val  <- sapply(exp_onsets,  win_mean)
ctrl_val <- sapply(ctrl_onsets, win_mean)
tt_test  <- t.test(exp_val, ctrl_val, paired = TRUE)

# ==============================================================================
# PLOT: 5 stacked panels (A-D share the time axis; E is the contrast)
# ==============================================================================
pal <- hcl.colors(120, "Inferno")
xr  <- range(tt)
shade_windows <- function(onsets, col) for (o in onsets)
  rect(o, par("usr")[3], o + post_win_s, par("usr")[4], col = col, border = NA)

draw_all <- function() {
layout(matrix(1:5, ncol = 1), heights = c(1.05, 1.15, 1.15, 1.0, 1.05))

# ---- (A) simulated channel ----
par(mar = c(3.2, 4.6, 2.4, 1.2))
plot(tt, y, type = "n", xlim = xr, xlab = "", ylab = "Amplitude (z)",
     main = "(A) Simulated channel: injected response + composite noise", las = 1)
shade_windows(exp_onsets,  rgb(0.12, 0.45, 0.75, 0.10))
shade_windows(ctrl_onsets, rgb(0.55, 0.55, 0.55, 0.10))
abline(v = exp_onsets,  col = "#1F4E79", lwd = 1.4)
abline(v = ctrl_onsets, col = "#888888", lwd = 1.2, lty = 2)
lines(tt, y, col = "#333333", lwd = 1.0)
lines(tt, clean, col = "#C0392B", lwd = 2.2)
legend("topright", bty = "n", cex = 0.85, lwd = c(2.2, 1.0, 1.4, 1.2),
       lty = c(1, 1, 1, 2), col = c("#C0392B", "#333333", "#1F4E79", "#888888"),
       legend = c("clean injected response", "response + noise (observed)",
                  "experimental onset", "control onset"))

# ---- (B) wavelet power scalogram ----
par(mar = c(3.2, 4.6, 2.4, 1.2))
ly <- log2(per)
image(tt, ly, t(pw), col = pal, xlim = xr, ylab = "Period (s)", xlab = "",
      yaxt = "n", main = "(B) Wavelet power (scalogram)")
axis(2, at = log2(c(2, 4, 8, 16, 32, 64)), labels = c(2, 4, 8, 16, 32, 64), las = 1)
abline(h = log2(band), col = "white", lty = 2, lwd = 1.3)          # analysis band
lines(tt, log2(coi), col = "white", lwd = 1.6)                     # cone of influence
polygon(c(tt, rev(tt)), c(log2(coi), rep(max(ly), N)),
        col = rgb(1, 1, 1, 0.28), border = NA)                     # COI (excluded)
abline(v = exp_onsets, col = "white", lwd = 0.8)
mtext("dashed = 6-30 s band; shaded = cone of influence", side = 3, line = -1.1,
      adj = 0.02, cex = 0.62, col = "white")

# ---- (C) coefficients surviving the phase restriction ----
par(mar = c(3.2, 4.6, 2.4, 1.2))
image(tt, ly, t(masked), col = pal, xlim = xr, ylab = "Period (s)", xlab = "",
      yaxt = "n",
      main = "(C) Surviving coefficients (|phase| <= 5 deg, in band, in COI)")
axis(2, at = log2(c(2, 4, 8, 16, 32, 64)), labels = c(2, 4, 8, 16, 32, 64), las = 1)
abline(h = log2(band), col = "white", lty = 2, lwd = 1.1)
abline(v = exp_onsets,  col = "#1F4E79", lwd = 1.0)
abline(v = ctrl_onsets, col = "#888888", lwd = 1.0, lty = 2)

# ---- (D) band-limited detector power ----
par(mar = c(3.2, 4.6, 2.4, 1.2))
plot(tt, detector, type = "n", xlim = xr, xlab = "", ylab = "Masked band power",
     main = "(D) Detector series: band-limited surviving power", las = 1)
shade_windows(exp_onsets,  rgb(0.12, 0.45, 0.75, 0.12))
shade_windows(ctrl_onsets, rgb(0.55, 0.55, 0.55, 0.12))
lines(tt, detector, col = "#7D3C98", lwd = 1.8)
abline(v = exp_onsets,  col = "#1F4E79", lwd = 1.0)
abline(v = ctrl_onsets, col = "#888888", lwd = 1.0, lty = 2)
segments(exp_onsets,  exp_val,  exp_onsets  + post_win_s, exp_val,  col = "#1F4E79", lwd = 3)
segments(ctrl_onsets, ctrl_val, ctrl_onsets + post_win_s, ctrl_val, col = "#555555", lwd = 3)
legend("topright", bty = "n", cex = 0.85, pch = c(19, 17),
       col = c("#1F4E79", "#888888"),
       legend = c("experimental window mean", "control window mean"))

# ---- (E) experimental vs control contrast ----
par(mar = c(3.6, 4.6, 2.4, 1.2))
ylim <- range(c(exp_val, ctrl_val)) * c(0.9, 1.12)
plot(1, type = "n", xlim = c(0.6, 2.4), ylim = ylim, xaxt = "n",
     xlab = "", ylab = "Mean band power",
     main = "(E) Event-wise contrast (paired t-test)")
axis(1, at = c(1, 2), labels = c("Experimental", "Control"))
segments(1, exp_val, 2, ctrl_val, col = "#BBBBBB", lwd = 1.2)
points(rep(1, length(exp_val)),  exp_val,  pch = 19, col = "#1F4E79", cex = 1.4)
points(rep(2, length(ctrl_val)), ctrl_val, pch = 17, col = "#888888", cex = 1.4)
segments(0.85, mean(exp_val), 1.15, mean(exp_val),  col = "#1F4E79", lwd = 3)
segments(1.85, mean(ctrl_val), 2.15, mean(ctrl_val), col = "#555555", lwd = 3)
legend("topright", bty = "n", cex = 0.9,
       legend = sprintf("t(%d) = %.2f,  p = %.3f",
                        tt_test$parameter, tt_test$statistic, tt_test$p.value))
}  # end draw_all

# render a raster copy (for quick viewing) and a vector copy (for the manuscript)
png("WorkedExample.png", width = 2200, height = 2600, res = 260); draw_all(); dev.off()
pdf("WorkedExample.pdf", width = 8.5, height = 10);               draw_all(); dev.off()

cat(sprintf("Worked example: %d events | t = %.2f, p = %.4g | wrote WorkedExample.png/pdf\n",
            length(exp_onsets), tt_test$statistic, tt_test$p.value))
