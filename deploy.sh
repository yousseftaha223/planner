#!/bin/bash
# شغّله من root الريبو (المجلد اللي فيه index.html و sw.js).
# بيبني planner.html من /workspace/build (مصادر البيلد هناك، مش في الريبو)،
# بيحدّث index.html، بيرفع رقم كاش الـservice worker، وبعدها push.
# الاستخدام:  bash deploy.sh
set -e
REPO="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="${BUILD_DIR:-/workspace/build}"
cd "$BUILD_DIR"
python3 build.py app
TAG=$(date +%y%m%d-%H%M)
cp /downloads/planner.html /workspace/planner.html
python3 /tmp/inject.py >/dev/null
cd "$REPO"
cp /workspace/planner.html index.html
python3 - "$TAG" <<'PY'
import sys
tag=sys.argv[1]
sw="""const C='yt-%s';
const ASSETS=['./','./index.html','./manifest.webmanifest','./icon-180.png','./icon-192.png','./icon-512.png'];
self.addEventListener('install',e=>{e.waitUntil(caches.open(C).then(c=>c.addAll(ASSETS)).then(()=>self.skipWaiting()).catch(()=>self.skipWaiting()));});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k!==C).map(k=>caches.delete(k)))).then(()=>self.clients.claim()));});
self.addEventListener('message',e=>{if(e.data==='SKIP_WAITING')self.skipWaiting();});
self.addEventListener('fetch',e=>{
  if(e.request.method!=='GET')return;
  let u;try{u=new URL(e.request.url);}catch(_){return;}
  if(u.origin!==location.origin)return;
  if(e.request.mode==='navigate'){
    e.respondWith(fetch(e.request,{cache:'no-store'}).then(r=>{const cp=r.clone();caches.open(C).then(c=>c.put('./index.html',cp)).catch(()=>{});return r;})
      .catch(()=>caches.match('./index.html').then(r=>r||fetch(e.request))));
    return;
  }
  e.respondWith(fetch(e.request).then(r=>{const cp=r.clone();caches.open(C).then(c=>c.put(e.request,cp)).catch(()=>{});return r;})
    .catch(()=>caches.match(e.request)));
});
"""%tag
open('sw.js','w').write(sw)
print('sw cache','yt-'+tag)
PY
git add -A
git commit -q -m "deploy $TAG: build + bump SW cache + push" || echo "nothing to commit"
git push origin main
echo "PUSHED $TAG"
