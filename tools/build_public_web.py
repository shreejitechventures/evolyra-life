#!/usr/bin/env python3
"""Package the approved stable web app for a static HTTPS host."""
from pathlib import Path
from urllib.parse import urlsplit
import os
import shutil

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / 'public-web'
DEST = ROOT / 'dist'
OLD = 'https://evolyra-life-app.annualbard1024.chatgpt.site'
# Configure PUBLIC_ORIGIN to the verified production site URL. Never use a
# preview-specific URL as an indexable canonical website.
canonical = os.environ.get('PUBLIC_ORIGIN','').strip().rstrip('/')
fallback = os.environ.get('CF_PAGES_URL','').strip().rstrip('/') or os.environ.get('RENDER_EXTERNAL_URL','').strip().rstrip('/')
origin = canonical or fallback
if not origin:
    raise SystemExit('Set PUBLIC_ORIGIN to the actual HTTPS production origin, or build on the hosting platform.')
u = urlsplit(origin)
if u.scheme != 'https' or not u.hostname or u.username or u.password or u.path or u.query or u.fragment:
    raise SystemExit('PUBLIC_ORIGIN must be an HTTPS origin without a path, query, credentials or fragment.')
if DEST.exists():
    shutil.rmtree(DEST)
shutil.copytree(SRC,DEST)
for name in ['index.html','about.html','robots.txt','sitemap.xml','welcome.js']:
    p=DEST/name
    p.write_text(p.read_text().replace(OLD,origin))
# Keep preview or unconfigured deployments out of search indexes.
preview = not canonical or (os.environ.get('CF_PAGES_BRANCH','web-public') != 'web-public')
if preview:
    (DEST/'robots.txt').write_text('User-agent: *\nDisallow: /\n')
    for name in ['index.html','about.html','privacy.html']:
        p=DEST/name
        s=p.read_text()
        p.write_text(s.replace('</head>','<meta name="robots" content="noindex,nofollow"></head>',1))
    (DEST/'_headers').write_text('/*\n  X-Robots-Tag: noindex, nofollow\n')
# Preserve old access while new deployment is checked; no redirect or remote data.
required=['index.html','about.html','privacy.html','sw.js','manifest.webmanifest',
          'storage.js','diary.js','icon-192.png','icon-512.png','robots.txt','sitemap.xml']
assert all((DEST/p).is_file() for p in required)
print(f'Built {len(list(DEST.iterdir()))} stable static assets. Production SEO: {not preview}')
