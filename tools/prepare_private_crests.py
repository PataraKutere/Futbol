"""Fetch verifiable original public URLs only during a private, encrypted APK build.
No source images or resulting pack are committed. No runtime network.
"""
import base64, hashlib, io, json, pathlib, subprocess, sys
from PIL import Image
root=pathlib.Path(__file__).resolve().parents[1]
sources=json.loads((root/'tools/edo_private_crest_sources.json').read_text())
payload={'version':1,'crests':{}}
for key,item in sources.items():
    raw=subprocess.check_output(['curl','--fail','--location','--silent','--show-error','--retry','3','--max-time','30','--max-filesize','8000000','--user-agent','EDO Personal Offline Build/1.0',item['source']])
    if hashlib.sha256(raw).hexdigest()!=item['source_sha256']:
        raise SystemExit(f'Official source changed; refusing unverified image for {key}')
    with Image.open(io.BytesIO(raw)) as source:
        im=source.convert('RGBA')
    im.thumbnail((512,512),Image.Resampling.LANCZOS)
    output=io.BytesIO();im.save(output,format='PNG',optimize=True)
    blob=output.getvalue()
    if len(blob)>600*1024: raise SystemExit(f'Image too large: {key}')
    payload['crests'][key]={'png_base64':base64.b64encode(blob).decode('ascii'),'source_url':item['source'],'sha256':hashlib.sha256(blob).hexdigest()}
target=root/'assets/edo_private/crests.json'
target.parent.mkdir(parents=True,exist_ok=True)
target.write_text(json.dumps(payload,separators=(',',':'),ensure_ascii=False))
if len(payload['crests'])!=13 or target.stat().st_size>6*1024*1024: raise SystemExit('Private crest coverage/size mismatch')
print('EDO_PRIVATE_CRESTS',len(payload['crests']),'verified original sources; private export only')
