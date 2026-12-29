[![DOI](https://img.shields.io/badge/DOI-10.82901%2Fnemar.nm000733-blue)](https://doi.org/10.82901/nemar.nm000733)

# Phase-restricted wavelet detection of event-related fNIRS responses: calibrated and latency-robust detection under physiological noise (14-participant continuous resting-state fNIRS subset)

This deposit contains only continuous resting-state fNIRS recordings from 14 participants with no events.


[![Paper DOI](https://img.shields.io/badge/Paper%20DOI-10.3389%2Ffnins.2020.579353-blue)](https://doi.org/10.3389/fnins.2020.579353)

NEMAR BIDS-NIRS deposit containing 14 subjects and 14 continuous-wave SNIRF recordings (1.173 h total), with 68 channels per recording (34 source-detector pairs × 2 wavelengths), a verified sampling frequency of 50.0 Hz, 0 event markers, and 0 `*_events.tsv` tables. The source is the Mendeley Data Version 2 package "Phase-restricted wavelet detection of event-related fNIRS responses: calibrated and latency-robust detection under physiological noise" (https://doi.org/10.17632/8h3693r3rc.2). All raw resting-state SNIRF signal samples originate from NITRC Dataset I / `resting_state_1` by von Lühmann et al., 2020, doi:10.3389/fnins.2020.579353. Please cite both the original NITRC dataset and the Mendeley Data v2 redistribution.

## Original description (repository metadata, shortened)

Code and data to reproduce the analyses in "Phase-restricted wavelet detection of event-related fNIRS responses: calibrated and latency-robust detection under physiological noise." The bundle contains three fully commented R scripts and the fourteen resting-state fNIRS recordings used in the paper.

Note: the repository description above mentions three R scripts; the Version 2 package contains seven (`Study_Materials/code/01_simulation_latency_snr.R` to `07_worked_example.R`), available in the Mendeley Data v2 package.


## Citation and contact

Original resting-state fNIRS dataset (Dataset I / `resting_state_1`): von Lühmann, Alexander; Li, Xinge; Gilmore, Natalie; Boas, David A.; Yücel, Meryem A. (2020). "Open access multimodal fNIRS resting state dataset with and without synthetic hemodynamic responses" — Dataset I (`resting_state_1`, https://www.nitrc.org/frs/shownotes.php?release_id=4336). NITRC project `luhmann20synhrf`, https://www.nitrc.org/projects/luhmann20synhrf/ (project file list: https://www.nitrc.org/frs/?group_id=1453; primary data paper: https://doi.org/10.3389/fnins.2020.579353; NITRC declared licence: `BSD License`).

Redistributed study-materials bundle (separate citation and licence): Sobeh, Aial (2026). "Phase-restricted wavelet detection of event-related fNIRS responses: calibrated and latency-robust detection under physiological noise" (Version 2). Mendeley Data, https://doi.org/10.17632/8h3693r3rc.2 (https://data.mendeley.com/datasets/8h3693r3rc/2; licence: `CC-BY-4.0`). This deposit is a BIDS-NIRS conversion preserving all raw continuous-wave SNIRF signal samples.

## Source

- Input package converted (`SourceDatasets`, pinned Version 2): Sobeh, Aial (2026). "Phase-restricted wavelet detection of event-related fNIRS responses: calibrated and latency-robust detection under physiological noise", Mendeley Data, Version 2, https://doi.org/10.17632/8h3693r3rc.2 (https://data.mendeley.com/datasets/8h3693r3rc/2; DataCite creator: `Sobeh, Aial`; package licence: `CC-BY-4.0`).
- Original fNIRS recording repository (`ReferencesAndLinks`, cited in `Study_Materials/DATA_SOURCE.md`): von Lühmann, Alexander; Li, Xinge; Gilmore, Natalie; Boas, David A.; Yücel, Meryem A. (2020). "Open access multimodal fNIRS resting state dataset with and without synthetic hemodynamic responses" — Dataset I (`resting_state_1`, 14 participants, release notes https://www.nitrc.org/frs/shownotes.php?release_id=4336). NITRC project `luhmann20synhrf`, https://www.nitrc.org/projects/luhmann20synhrf/ (upstream project file list: https://www.nitrc.org/frs/?group_id=1453; original recording licence declared on NITRC: generic `BSD License`).
- Associated primary data paper: von Lühmann, A., Li, X., Gilmore, N., Boas, D. A., & Yücel, M. A. (2020). *Open Access Multimodal fNIRS Resting State Dataset With and Without Synthetic Hemodynamic Responses*. *Frontiers in Neuroscience*, 14, 579353, https://doi.org/10.3389/fnins.2020.579353 (article text `CC-BY-4.0`).
- Combined `Authors` in `dataset_description.json`: credits the five original NITRC fNIRS recording creators (`von Lühmann, Alexander`; `Li, Xinge`; `Gilmore, Natalie`; `Boas, David A.`; `Yücel, Meryem A.`) together with the Mendeley Data v2 bundle creator (`Sobeh, Aial`).

## Licence

- Separate upstream licences and retained original recording notice:
  1. **Original 14 resting-state fNIRS recordings — Dataset I / `resting_state_1` (NITRC `luhmann20synhrf`, von Lühmann et al., 2020):** As stated in Mendeley Data v2 (`Study_Materials/DATA_SOURCE.md`), the 14 empirical resting-state SNIRF recordings originate from Dataset I (`resting_state_1`, https://www.nitrc.org/frs/shownotes.php?release_id=4336) in the NITRC `luhmann20synhrf` file list (https://www.nitrc.org/frs/?group_id=1453) and remain governed by the generic **BSD License** declared on the NITRC project record (`https://www.nitrc.org/projects/luhmann20synhrf/`). The NITRC notice is reproduced below under "NITRC licence notice".
  2. **Mendeley Data v2 wavelet-detection bundle (`10.17632/8h3693r3rc.2`, Sobeh, 2026) and this converted BIDS deposit (`CC-BY-4.0`):** Separately, the Mendeley Data v2 study-materials package is licensed under **CC-BY-4.0** (`https://creativecommons.org/licenses/by/4.0/legalcode`), and this BIDS-NIRS conversion (SNIRF `MeasurementDate` set to the fixed placeholder `1985-01-01`, BIDS sidecars, and the 4-file `derivatives/neuralreport/` quality-control summary) is distributed under **CC-BY-4.0**. The machine-readable `License` in `dataset_description.json` is `CC-BY-4.0`, and the root `LICENSE` contains the official NEMAR CC-BY-4.0 legal text. The generic NITRC BSD notice is not part of either of those files; it is reproduced below for the 14 underlying recordings.
- Ethics approvals recorded in `dataset_description.json`: "The studies involving human participants were reviewed and approved by Boston University IRB." (doi:10.3389/fnins.2020.579353).

## Quality-control derivatives

- `derivatives/neuralreport/` contains the 4-file automated BIDS quality-control summary (`summary.json`, `report.html`, `dataset_description.json`, and `README.md`) generated across all 14 SNIRF recordings and tracked in regular Git.


## At a glance

- 14 participant(s); 14 SNIRF recording(s); task(s): rest; device (sidecar): TechEn CW6; sampling 50.0 Hz (all raw SNIRF signal samples preserved unchanged; details in Conversion below).

## Contents

- Recordings converted: 14 of 14 selected (SNIRF files in the release); subjects: 14; total duration: 1.173 h.
- Every recording has 68 channels (34 source-detector pairs × 2 wavelengths) sampled continuously at 50.0 Hz.
- The layout is: `LICENSE`; `dataset_description.json`; `participants.tsv`; `participants.json`; `README`; `CHANGES`; `code/`; 14 `sub-*/nirs/` recording directories; and `derivatives/neuralreport/` (4 QC files).
- There are no event tables: 0 event markers and 0 `*_events.tsv` files.
- fNIRS recording files found by the census, by format: {'snirf': 8, 'added_from_listing': 6}. Only the snirf files were converted.
- 6 snirf files missing from the census inventory (same name and size as another file but different content) were found in the archive listing and converted.
- Other files in the release, not converted (file type: count, from the census inventory): {'r': 7, 'xlsx': 6, 'ds_store': 5, 'png': 3, 'rhistory': 1}. They stay available from the source repository.
- The Mendeley Data v2 package's R analysis scripts, result tables, figures and documentation files are not part of this copy, and neither are the upstream NITRC synthetic-HRF recordings (`resting_hrf_*.snirf`), which are not part of Mendeley Data v2. The original source files are available from the source repositories listed above.
- Tasks (BIDS task labels): rest.
- Wavelengths (census, nm): 690; 830.
- Signal type (census): raw CW intensity (SNIRF dataType 1).
- BIDS channel types in the converted files: 68 `NIRSCWAMPLITUDE` channels per recording (34 source-detector pairs x 2 wavelengths; 952 total channel entries across all 14 recordings). `channels.tsv` units are `n/a` unless the SNIRF file states a `dataUnit`.

## Participants

- participants.tsv lists the 14 converted subjects. No per-subject demographic table was found in the release, so only participant_id is given.

## Conversion

Each recording's `MeasurementDate` and `MeasurementTime` metadata tags are set to the anonymized placeholders `1985-01-01` and `00:00:00` via value-by-value `w`-mode HDF5 rebuild.
- Subject labels: the 14 plain numeric participant codes of Dataset I (33, 34, 36, 37, 38, 39, 40, 41, 43, 44, 46, 47, 49, and 51) are preserved 1:1 as sub-33..sub-51 (no separate identity-mapping table is needed or bundled).
- No signal was filtered, resampled, cropped or rescaled. The conversion was checked by re-reading every output SNIRF and comparing samples, time vector and channel list with the source file (all equal), and by counting events independently in the source.
- 14 of 14 converted files open with mne.io.read_raw_snirf (MNE-Python).

## Known issues

- Shared upstream recordings: the 14 converted resting-state SNIRF recordings correspond to Dataset I (`resting_state_1`) of von Lühmann et al. (2020, https://www.nitrc.org/projects/luhmann20synhrf/, doi:10.3389/fnins.2020.579353), as bundled with the R wavelet-detection study materials in Mendeley Data v2 (https://doi.org/10.17632/8h3693r3rc.2).
- Paper/report check, placement.n_detectors: the paper states 12 long-separation and 2 short-separation detectors, 14 in total (doi:10.3389/fnins.2020.579353, Methods > Data Acquisition > DATASET I: Optode Array and Auxiliary Measurements > Optode array, paragraph 9); the deposited data show 20 detectors (`*_optodes.tsv`, identical in all 14 recordings). In the deposited channel list, 12 detectors (D4-D9, D15-D20) are paired with sources only at the long layout distance (30 layout units), matching the paper's 12 long-separation detectors, and 8 detectors (D1-D3, D10-D14) only at the short layout distance (8 layout units), where the paper describes 2 short-separation detectors. The release does not explain the difference. The data were kept as released (raw data are the reference).
- Paper/report check, placement.n_channels: the paper states 26 long-separation and 2 short-separation channels, 28 in total (doi:10.3389/fnins.2020.579353, Methods > Data Acquisition > DATASET I: Optode Array and Auxiliary Measurements > Optode array, paragraph 9); the deposited data show 34 source-detector pairs (`*_channels.tsv`, 68 channels at two wavelengths, identical in all 14 recordings): 26 pairs at the long layout distance, matching the paper's 26 long-separation channels, and 8 pairs at the short layout distance, where the paper describes 2 short-separation channels. The data were kept as released (raw data are the reference).
- Channels with little light: in `sub-33`, `S4_D10 690` and `S8_D14 690` stay below 1% of the recording's typical channel intensity and show no heartbeat; they are marked `bad`, with the reason in `channels.tsv`. `S7_D13 690` in `sub-36` and `S3_D8 690` in `sub-46` are as weak, but the heartbeat test does not work in those recordings, so they stay `good`; check them before use.
- Time unit: the SNIRF files of all 14 recordings declare the time unit 'unknown'. Read as seconds, their time axes give a sampling rate of 50 Hz; no evidence supports milliseconds, and the time axes can be read as seconds. Signal data were not changed.

## Optode positions

- The source files store a flat 2-D probe layout (z = 0 or 2-D arrays only). optodes.tsv gives x, y of that layout with z n/a; these are layout coordinates, not anatomical positions.
- Census position class: (c) 2D layout only.

## Events

- 0 event markers across all 14 recordings, and 0 `*_events.tsv` files in this deposit.
- All 14 recordings are continuous resting-state fNIRS (`task-rest`) with no task events or stimulus onset triggers.
- Each SNIRF file contains one empty `/nirs/stim1` group (`name` = `"1"`, with no onset/duration `data` matrix), preserved unchanged from the upstream source; accordingly, no `*_events.tsv` files exist.

## Known gaps

- Provenance: Mendeley Data v2 (`10.17632/8h3693r3rc.2`, `CC-BY-4.0`) redistributes the 14 Dataset I (`resting_state_1`, https://www.nitrc.org/frs/shownotes.php?release_id=4336) resting-state SNIRF files from von Lühmann et al. (2020, https://www.nitrc.org/projects/luhmann20synhrf/, project file list https://www.nitrc.org/frs/?group_id=1453, doi:10.3389/fnins.2020.579353), which remain under the generic `BSD License` declared on that NITRC project (reproduced below, separate from Mendeley Data v2's `CC-BY-4.0` licence in `LICENSE`). Please cite both the original NITRC Dataset I / `resting_state_1` release (and its 2020 paper) and Mendeley Data v2.
- Each SNIRF carries 8 unnamed auxiliary channels (aux1-aux8), copied unchanged; their content is not described in the release.

## Code and quality checks

- code/: the conversion code and inputs used for this copy (run.sh takes the downloaded source package as input), review and gate reports.
- code/processing/: one-command fNIRS processing (`python code/processing/fnirs_pipeline.py --config code/processing/config.py`), see code/processing/README.
- code/qc/: unit check OK; channel layout CONSISTENT, 0 outlier recordings.

## Paper and verification

- Paper: Alexander von Lühmann (first author) (2020). Open Access Multimodal fNIRS Resting State Dataset With and Without Synthetic Hemodynamic Responses. Frontiers in Neuroscience. https://doi.org/10.3389/fnins.2020.579353
- Association with this dataset: confirmed. The bundle contains 14 resting-state recordings from von Luehmann et al. (2020), represented by 14 participant folders with 1.173 h total, 50 Hz sampling, 8 sources, 20 detectors, 34 pairs, and the listed original and redistributed authors.
- Agrees (4): device.wavelengths_nm (690, 830); device.sampling_rate_hz (50); placement.n_sources (8); participants.n (14).
- Filled in from the paper (4): CapManufacturer = EasyCap in *_nirs.json (14 files) (doi:10.3389/fnins.2020.579353, Methods > Data Acquisition > DATASET I: Optode Array and Auxiliary Measurements > Optode array, paragraph 9); Manufacturer = TechEn in *_nirs.json (14 files) (doi:10.3389/fnins.2020.579353, Methods > Data Acquisition, paragraph 8); ManufacturersModelName = CW6 in *_nirs.json (14 files) (doi:10.3389/fnins.2020.579353, Methods > Data Acquisition, paragraph 8); EthicsApprovals = The studies involving human participants were reviewed and approved by Boston University IRB. in dataset_description.json (doi:10.3389/fnins.2020.579353, Ethics Statement, paragraph 36).
- Stated by the paper, not in the BIDS metadata of this deposit (documented in MATCH.md, not written into data or participant files) (9): placement.sd_distance_mm (30, 10); placement.regions (occipital lobe); device.short_separation (yes); device.n_short (2); device.short_distance_mm (10); participants.age_mean (21); participants.age_sd (2); participants.age_unit (years); participants.population (adults).
- Disagrees (2): placement.n_detectors: deposit 20 (12 long + 8 short layout distance), paper 14 (12 long + 2 short-separation); placement.n_channels: deposit 34 (26 long + 8 short layout distance), paper 28 (26 long + 2 short-separation). The data were kept; see Known issues.
- Ethics (paper): "The studies involving human participants were reviewed and approved by Boston University IRB." (doi:10.3389/fnins.2020.579353, Ethics Statement, paragraph 36); consent: "The participants provided their written informed consent to participate in this study.".

## NITRC licence notice

> Retained Original Recording License Notice (NITRC project luhmann20synhrf)
> Dataset: Open access multimodal fNIRS resting state dataset with and without synthetic hemodynamic responses — Dataset I (resting_state_1)
> Authors: Alexander von Lühmann, Xinge Li, Natalie Gilmore, David A. Boas, Meryem A. Yücel (2020)
> Project URL: https://www.nitrc.org/projects/luhmann20synhrf/
> File List URL: https://www.nitrc.org/frs/?group_id=1453
> Dataset I (resting_state_1) Release URL: https://www.nitrc.org/frs/shownotes.php?release_id=4336
> Declared NITRC License: BSD License (License > BSD/MIT-Style Open Source License > BSD License; NeuroLex: birnlex_2350)
> 
> BSD or BSD-style license: http://www.opensource.org/licenses/bsd-license.php
> 
> The BSD license is fairly permissive, placing few restrictions on the developer or user. As a developer, you may distribute source or binaries (with or without source code). As a tool user, you may modify and redistribute this tool or resource. If source code is distributed, a user may browse the source code to understand the tool's workings, modify the tool to better suit local needs, and share a modified version. If source code is not distributed, a user may still redistribute the tool as part of another package.
