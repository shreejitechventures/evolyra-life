from pathlib import Path
from urllib.parse import urlsplit
import os,shutil
root=Path(__file__).resolve().parents[1]
src=root/'company-site'; dest=root/'dist'
def valid(value):
    u=urlsplit(value)
    if u.scheme!='https' or not u.hostname or u.username or u.password or u.path or u.query or u.fragment:
        raise SystemExit('Invalid HTTPS origin')
    return value
public=os.environ.get('COMPANY_ORIGIN','').rstrip('/')
origin=valid(public or os.environ.get('CF_PAGES_URL','').rstrip('/'))
product=valid(os.environ.get('EVOLYRA_URL','https://evolyra-life-app.annualbard1024.chatgpt.site').rstrip('/'))
if dest.exists():shutil.rmtree(dest)
shutil.copytree(src,dest)
preview=not public or os.environ.get('CF_PAGES_BRANCH','company-web')!='company-web'
for name in ['index.html','privacy.html']:
    p=dest/name
    s=p.read_text().replace('__COMPANY_ORIGIN__',origin).replace('__EVOLYRA_URL__',product)
    if preview:s=s.replace('</head>','<meta name="robots" content="noindex,nofollow"></head>')
    p.write_text(s)
(dest/'robots.txt').write_text('User-agent: *\nDisallow: /\n' if preview else f'User-agent: *\nAllow: /\nSitemap: {origin}/sitemap.xml\n')
(dest/'sitemap.xml').write_text(f'<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"><url><loc>{origin}/</loc></url><url><loc>{origin}/privacy.html</loc></url></urlset>')
if preview:(dest/'_headers').write_text('/*\n  X-Robots-Tag: noindex, nofollow\n')
print('Company site packaged',len(list(dest.iterdir())),'files.')
