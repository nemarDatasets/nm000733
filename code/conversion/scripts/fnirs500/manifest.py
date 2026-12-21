"""Part D: download manifest of VERIFIED_TS open datasets (no GATED, no DUPLICATE), sizes and streams.

    python3 manifest.py VERIFY_DIR OUT_DIR [--class CONTAINER_TO_PEEK] [--stream-prefix c-] [--verified-tsv PATH] [--stream-by-source]

OUT_DIR/manifest.jsonl (one row per dataset, files with url/size/checksum), OUT_DIR/manifest.tsv (summary, sorted by size).
streams: openneuro (S3), figshare, zenodo, osf, other. Files without a public URL are listed in `missing_url`.
"""
import csv
import glob
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(__file__))
from common import read_jsonl, PUBLIC_ROOT  # noqa: E402

V, OUT = sys.argv[1], sys.argv[2]
_a = sys.argv[3:]
CLS = _a[_a.index('--class') + 1] if '--class' in _a else 'VERIFIED_TS'
stream_PREFIX = _a[_a.index('--stream-prefix') + 1] if '--stream-prefix' in _a else ''
BY_SOURCE = '--stream-by-source' in _a
VTSV = _a[_a.index('--verified-tsv') + 1] if '--verified-tsv' in _a else os.path.join(V, 'verified.tsv')
os.makedirs(OUT, exist_ok=True)
lists = {}
for fn in sorted(glob.glob(os.path.join(V, 'lists', '*.jsonl'))):
    for r in read_jsonl(fn):
        old = lists.get(r['cid'])
        if old and old.get('via') == 'c_resolve' and old.get('files'):
            continue
        if old and old.get('files') and (not r.get('files') or (len(r['files']) < len(old['files']) and r.get('via') not in ('osf_children', 'c_resolve'))):
            continue
        lists[r['cid']] = r
cands = {c['cid']: c for c in read_jsonl(os.path.join(V, 'candidates.jsonl'))}
rows = [r for r in csv.DictReader(open(VTSV), delimiter='\t') if r['class'] == CLS]
STREAM = {'openneuro': 'openneuro', 'figshare': 'figshare', 'zenodo': 'zenodo', 'osf': 'osf'}
out, tsv = [], []
for r in rows:
    cid = r['cid']
    l = lists.get(cid) or {}
    files = l.get('files') if l.get('files') is not None else (cands.get(cid) or {}).get('files') or []
    src, rid = cid.split(':', 1)
    safe = re.sub(r'[^A-Za-z0-9._-]+', '_', rid)
    fl, missing = [], []
    for f in files:
        name = (f.get('name') or '').lstrip('/')
        if not name or name.endswith('/') or '..' in name.split('/'):
            continue
        url = f.get('url')
        if src == 'zenodo' and not url:
            url = f'https://zenodo.org/api/records/{l.get("resolved_id") or rid}/files/{name}/content'
        if not url:
            missing.append(name)
            continue
        fl.append({'name': name, 'url': url, 'size': f.get('size') if isinstance(f.get('size'), int) else None,
                   'checksum': f.get('checksum')})
    total = sum(f['size'] or 0 for f in fl)
    stream = stream_PREFIX + (src if BY_SOURCE else STREAM.get(src, 'other'))
    row = {'cid': cid, 'source': src, 'stream': stream, 'target_dir': os.path.join(PUBLIC_ROOT, 'data', src, safe), 'total_bytes': total,
           'n_files': len(fl), 'missing_url': missing[:50], 'n_missing_url': len(missing), 'title': r['title'],
           'license': r['license'], 'participants': r['participants'], 'gold': r['gold'], 'files': fl}
    out.append(row)
out.sort(key=lambda x: x['total_bytes'])
with open(os.path.join(OUT, 'manifest.jsonl'), 'w') as f:
    for row in out:
        if row['n_files']:
            f.write(json.dumps(row, ensure_ascii=False) + '\n')
with open(os.path.join(OUT, 'manifest.tsv'), 'w', newline='') as f:
    w = csv.writer(f, delimiter='\t', lineterminator='\n')
    w.writerow(['cid', 'stream', 'total_bytes', 'total_gb', 'n_files', 'n_missing_url', 'license', 'participants', 'gold', 'title'])
    cum = 0
    for row in out:
        cum += row['total_bytes']
        w.writerow([row['cid'], row['stream'], row['total_bytes'], round(row['total_bytes'] / 1e9, 3), row['n_files'],
                    row['n_missing_url'], row['license'], row['participants'], row['gold'], row['title'][:120]])
tot = sum(r['total_bytes'] for r in out)
cum, under = 0, 0
for r in out:
    cum += r['total_bytes']
    if cum <= 2e12:
        under += 1
summary = {'datasets': len(out), 'with_files': sum(1 for r in out if r['n_files']), 'total_bytes': tot,
           'total_tb': round(tot / 1e12, 3), 'datasets_within_2tb_smallest_first': under,
           'by_stream': {ln: {'n': sum(1 for r in out if r['stream'] == ln), 'tb': round(sum(r['total_bytes'] for r in out if r['stream'] == ln) / 1e12, 3)}
                       for ln in sorted({r['stream'] for r in out})},
           'files_missing_url': sum(r['n_missing_url'] for r in out)}
json.dump(summary, open(os.path.join(OUT, 'manifest_summary.json'), 'w'), indent=1)
print(json.dumps(summary, indent=1))
