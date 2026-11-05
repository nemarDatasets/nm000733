VERDICT: FIX

# QA review: mendeley_8h3693r3rc (mendeley:8h3693r3rc), converter 4efc8a880f, near-native SNIRF copy path, no config

## Summary
The release (`Study_Materials.zip`) is a methods-paper bundle: R scripts, result tables and figures. Its data are 14
resting-state SNIRF files (`data/Subj33..Subj51/resting.snirf`). Its own DATA_SOURCE.md says the files are
redistributed from von Lühmann et al. (2020, doi:10.3389/fnins.2020.579353). The 8 converted files are exact copies
with dates reduced. But 6 of the 14 recordings are silently missing, and the README says "8 of 8". The tree also does
not credit the original data authors or the original dataset, and the task is `unknown` although every file is a
resting recording. These are three P1 findings. Two need config, one needs code or a re-run of the census measurement.

## Findings

### P1-1 Six of the 14 recordings are not converted; the README claims completeness
- Evidence: the zip has 14 distinct `resting.snirf` files (Subj33, 34, 36, 37, 38, 39, 40, 41, 43, 44, 46, 47, 49,
  51; 14 different CRC32 values, so they are not copies). The census record `measure3/rec/mendeley_8h3693r3rc.json`
  has `exts {'snirf': 14}` but only 8 `recordings` (Subj33, 34, 36, 37, 38, 44, 47, 51), and its errors list is empty.
  `select_recordings` (`convert.py:73-115`) only takes census-measured recordings, so Subj39, 40, 41, 43, 46 and 49
  are dropped. The README says "Recordings converted: 8 of 8 selected" and "files found by the census, by format:
  {'snirf': 8}". Both statements are false. DATA_SOURCE.md states "Fourteen participants (Subj33 through Subj51)".
  The census participant count of 8 is a result of this cap.
- Fix: N1 (re-run the census measurement for this record without the cap, or let `extra_files` add non-table
  recordings). Config: `subjects_expected` 14 (in proposal), so that the gate fails until all 14 are converted.
  Until then, `known_gaps` must name the 6 missing recordings.

### P1-2 Original data authors and dataset not credited
- Evidence: dataset_description `Authors` = ["Sobeh, Aial"] (the person who redistributed the files). Its
  `ReferencesAndLinks`/`SourceDatasets` give only the Mendeley DOI. The README "Known gaps" says "no associated paper
  identified". The release's DATA_SOURCE.md names the source dataset (von Lühmann, Li, Gilmore, Boas, Yücel 2020,
  Frontiers in Neuroscience 14:579353, doi:10.3389/fnins.2020.579353, hosted on NITRC) and asks users to cite it.
  The Name is the title of the methods paper, not a description of the recordings.
- Fix (config): `authors` (original authors, then the redistributor), `paper_doi` 10.3389/fnins.2020.579353,
  `name`, and a `known_gaps` line on provenance (in proposal). N2: put the original dataset in `SourceDatasets` /
  `ReferencesAndLinks` (no config key for an extra source).

### P1-3 Task label `unknown` for resting-state recordings
- Evidence: gate warning "task label unknown". Every file is `.../resting.snirf`. The release description says
  "fourteen resting-state fNIRS recordings". The census tasks/category ("Speech, Auditory perception") is wrong.
- Fix (config): `task` `rest`.

### P2-1 Licence of the recordings depends on the upstream terms
- Mendeley states CC-BY-4.0 for the bundle. DATA_SOURCE.md says the files are "redistributed under the dataset's
  original open-access terms" and asks users to "confirm the current license at the source (NITRC) before further
  redistribution". Keep `License` CC-BY-4.0, which is the licence the source states. A `known_gaps` line (in proposal)
  says the upstream terms govern. Authors to decide whether to check the NITRC licence before deposit.

### P2-2 Better source available: the original NITRC release
- This bundle is a partial copy of an existing open dataset. The upstream release (per DATA_SOURCE.md) also holds the
  synthetic-HRF recordings (`resting_hrf_*.snirf`). The census does not list that upstream dataset (only nitrc:1071,
  a different set of `rest*.snirf` files). The coordinator should decide whether to convert the upstream release
  instead of, or as well as, this copy. No duplicate on NEMAR was found in the census data (not checked against
  NEMAR itself).

### P3-1 Release contents not described
- R scripts (7), xlsx result tables (6), figures (3) and `.DS_Store`/`__MACOSX` files are listed only as counts.
  `not_converted_note` (in proposal). Each SNIRF carries 8 unnamed aux channels (`aux1..aux8`), copied unchanged.
  The upstream dataset is multimodal, so they are probably physiological/accelerometer signals, but their content
  was not verified.

### P3-2 Empty stim group named `1`
- Each SNIRF has `stim1` named `1` with no rows (census condition "1", 0 events). There is no events.tsv, which is
  correct (validator warning EVENTS_TSV_MISSING x8). An `events_note` (in proposal) avoids confusion.

## Checks performed
- BRIEF + addenda, packet, census row (line 294), census meta (DataCite description, related versions .1/.2), measure3
  record (8 recordings vs 14 snirf), zip listing with CRC32 for all 14 snirf files, DATA_SOURCE.md and README.md of
  the release.
- `convert.py` select_recordings (73-115) read to confirm only census-measured files are converted.
- h5py on all 8 output SNIRFs: metaDataTags hold only units (FrequencyUnit/TimeUnit `unknown` as in the source),
  LengthUnit mm, MeasurementDate day 01 (8/8), MeasurementTime and SubjectID = numeric label. Wavelengths 690/830,
  68 channels, 50 Hz (dt 0.02), time starts at 0. 2-D probe only, so optodes.tsv z = n/a and coordsystem unit n/a.
  Correct for a layout.
- Subject labels: source `SubjNN` -> `sub-NN` (census rule). These are the depositors' public codes, not identifying.
- Gate: validator 0 errors; round trip 8/8 exact (source vs re-read output); privacy 0 findings (0 tokens, nothing
  to check); MNE 8/8 (loadcheck).

## Not covered
- The licence of the upstream NITRC release was not checked (no network lookup made).
- The aux channel content was not inspected.
- It was not checked whether these 14 recordings are already on OpenNeuro/NEMAR under the upstream authors.

## PROPOSED_CONFIG
```json
{
  "task": "rest",
  "subjects_expected": 14,
  "subjects_evidence": "Release DATA_SOURCE.md: fourteen participants (Subj33 through Subj51), one resting.snirf each; the zip holds 14 distinct resting.snirf files.",
  "name": "Resting-state fNIRS recordings (von Lühmann et al. 2020), as redistributed with 'Phase-restricted wavelet detection of event-related fNIRS responses'",
  "authors": ["von Lühmann, Alexander", "Li, Xinge", "Gilmore, Natalie", "Boas, David A.", "Yücel, Meryem A.", "Sobeh, Aial"],
  "paper_doi": "10.3389/fnins.2020.579353",
  "license": "CC-BY-4.0",
  "events_note": "Resting-state recordings without events. Each SNIRF has one empty stim group named '1', kept as in the source; there are no events.tsv files.",
  "not_converted_note": "The release's R analysis scripts (code/), result tables (Result Tables/*.xlsx), figures (Figures/*.png), README.md / DATA_SOURCE.md and macOS metadata files are not included. The upstream synthetic-HRF recordings (resting_hrf_*.snirf) are not part of this release.",
  "known_gaps": [
    "Provenance: the release redistributes resting-state files of the open dataset by von Lühmann et al. (2020, doi:10.3389/fnins.2020.579353, NITRC); its DATA_SOURCE.md states they are redistributed under that dataset's original terms. Please cite the original dataset.",
    "The release holds 14 recordings (Subj33-Subj51); recordings of Subj39, Subj40, Subj41, Subj43, Subj46 and Subj49 are not yet converted in this copy (remove this line once all 14 are converted).",
    "Each SNIRF carries 8 unnamed auxiliary channels (aux1-aux8), copied unchanged; their content is not described in the release."
  ]
}
```

## NEEDS_CODE
- N1 (P1-1): the census measure record lists 8 of the 14 snirf files, with no error. Re-run the census measurement
  for mendeley:8h3693r3rc without the per-dataset recording cap. Better still, have `convert.py` compare `exts[fmt]`
  with the number of measured recordings and fail the gate (or report it in the README) when they differ.
- N2 (P1-2): add a config key for extra source datasets (DOI/URL) to go into `SourceDatasets` and
  `ReferencesAndLinks`, for third-party redistributions like this one.
