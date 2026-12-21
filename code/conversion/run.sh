#!/usr/bin/env bash
# Re-run the BIDS conversion of mendeley_8h3693r3rc from sourcedata/mendeley_8h3693r3rc/ (converter commit 911207ec88).
# usage: bash code/conversion/run.sh <release_upload root (this dataset)> <new output dir> [work dir]
# Needs python 3.12 with code/conversion/requirements.txt. The converter reads the census record of the release
# (code/conversion/inputs/); reproduce.py points it at sourcedata/mendeley_8h3693r3rc/ instead of the release path
# (<WORK_DIR> Archives are staged (extracted) into the work dir. Output is a new BIDS tree; compare with this one.
set -euo pipefail
ROOT=$(cd "$1" && pwd); OUT=$2; WORK=${3:-$(mktemp -d)}
HERE=$ROOT/code/conversion
cd "$HERE/scripts"
python "$HERE/reproduce.py" --id mendeley_8h3693r3rc --source "$ROOT/sourcedata/mendeley_8h3693r3rc" --inputs "$HERE/inputs" \
  --out "$OUT" --work "$WORK" --config "nemar_bids/configs/mendeley_8h3693r3rc.json" --commit 911207ec88
