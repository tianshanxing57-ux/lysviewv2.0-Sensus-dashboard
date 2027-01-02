#!/usr/bin/env python3
"""Lysview - renders the pictures of the car stage (qml/car3d, shown by qml/Stage.qml) from the 3D model in art/simulator.html.

  python art/stage3d.py [three.min.js]      a local copy of three.js r128, if the machine cannot reach the CDN

Needs `pip install playwright numpy pillow scipy imagequant` and `playwright install chromium`. Takes about 10 minutes."""
import asyncio, base64, io, json, os, shutil, sys

import imagequant
import numpy as np
from PIL import Image
from playwright.async_api import async_playwright
from scipy.ndimage import binary_dilation

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "qml", "car3d")

PAGE_JS = """
window.__init = () => {
  state.page = 'offline';                                   // stop the page's own loop from touching the scene
  threeRenderer.setPixelRatio(2); threeRenderer.setSize(700, 350, false);
  threeCamera.aspect = 2; threeCamera.updateProjectionMatrix();
  threeRenderer.setClearColor(0x000000, 0);
};
window.__cam = yaw => { const p = 0.17, d = 6.2, ty = 0.66;
  threeCamera.position.set(Math.cos(p)*Math.sin(yaw)*d, ty + Math.sin(p)*d, Math.cos(p)*Math.cos(yaw)*d); threeCamera.lookAt(0, ty, 0); };
window.__vis = (car, floor, flow) => { s60Root.visible = car;
  [s60FloorMesh, s60Ring1, s60Ring2].concat(threeScene.children.filter(o => o.type === 'LineSegments' || o === s60Particles)).forEach(o => { if (o) o.visible = floor; });
  s60FlowLines.forEach(m => m.visible = flow); };
window.__lamps = (drl, tail) => { if (s60DrlGlow) s60DrlGlow.opacity = drl; if (s60TailGlow) s60TailGlow.opacity = tail; };
window.__wheel = deg => s60WheelSpinners.forEach(w => { if (w.userData.base === undefined) w.userData.base = w.rotation.z; w.rotation.z = w.userData.base - deg*Math.PI/180*w.userData.dir; });
window.__flowOnly = (phase, color) => {                     // lines only, hidden where the car is in front of them
  const saved = [];
  s60Root.traverse(o => { if (!o.material) return; const m = o.material;
    if (o.isSprite || m.depthWrite === false) { saved.push([o, 'visible', o.visible]); o.visible = false; }
    else if (m.colorWrite) { saved.push([m, 'colorWrite', true]); m.colorWrite = false; } });
  __vis(true, false, true);
  s60FlowLines.forEach((f, i) => { const m = f.material; m.opacity = 0.95; m.blending = THREE.NormalBlending; m.color.setHex(color); m.map.offset.x = i*0.37 - phase; m.renderOrder = 8; m.needsUpdate = true; });
  threeRenderer.render(threeScene, threeCamera);
  const url = threeRenderer.domElement.toDataURL();
  saved.forEach(([o, k, v]) => o[k] = v);
  return url;
};
window.__snap = () => { threeRenderer.render(threeScene, threeCamera); return threeRenderer.domElement.toDataURL(); };
"""

def img(url, size=(700, 350)):
    im = Image.open(io.BytesIO(base64.b64decode(url.split(',')[1]))).convert('RGBA')
    return im.resize(size, Image.LANCZOS)                 # drawn at twice the size, for smooth edges


async def open_page(p):
    b = await p.chromium.launch(args=['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
    pg = await b.new_page(viewport={'width': 1440, 'height': 1100}); errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
    if len(sys.argv) > 1:
        await pg.route('**/three.min.js', lambda r: r.fulfill(path=sys.argv[1], content_type='application/javascript'))
    await pg.goto('file://' + os.path.join(HERE, 'simulator.html')); await pg.wait_for_timeout(6000)
    await pg.add_script_tag(content=PAGE_JS); await pg.evaluate('__init()')
    return b, pg, errs


N, FLOWS = 24, 6
AT = {}
shutil.rmtree(OUT, ignore_errors=True); os.makedirs(OUT)


def save(name, im, colors=256):
    a=np.array(im); a[a[...,3]<3]=0
    im=Image.fromarray(a,'RGBA'); box=im.getchannel('A').getbbox() or (0,0,1,1)
    cut=im.crop(box)
    try: cut=imagequant.quantize_pil_image(cut, dithering_level=1.0, max_colors=colors)
    except Exception: cut=cut.quantize(colors, method=Image.Quantize.FASTOCTREE)
    cut.save(f'{OUT}/{name}.png', optimize=True); AT[name]=[box[0],box[1]]
def diff(base, other):
    a,b=np.array(base).astype(int),np.array(other).astype(int)
    m=binary_dilation(np.abs(a-b).max(2)>10, iterations=1)
    o=np.array(other); o[~m]=0; return Image.fromarray(o,'RGBA')
async def main():
    async with async_playwright() as p:
        b,pg,errs=await open_page(p)
        ev=pg.evaluate
        async def snap(): return img(await ev('__snap()'))
        for t,day,color in (('n',False,0x9bc4e8),('d',True,0x1d5b96)):
            await ev(f"setCarDay({'true' if day else 'false'}); __init()")
            await ev('__vis(false,true,false); __cam(Math.PI/4)'); save('floor-'+t, await snap())
            for i in range(N):
                yaw=i*2*np.pi/N
                await ev(f'__vis(true,false,false); __cam({yaw}); __wheel(0); __lamps(1,1)')
                base=await snap(); save(f'c{t}{i}', base)
                for k,deg in ((1,24),(2,48)):
                    await ev(f'__wheel({deg})'); save(f'w{t}{i}_{k}', diff(base, await snap()))
                await ev('__wheel(0); __lamps(0.08,1)'); save(f'f{t}{i}', diff(base, await snap()))
                await ev('__lamps(1,0.08)'); save(f'r{t}{i}', diff(base, await snap()))
                await ev('__lamps(1,1)')
                for k in range(FLOWS):
                    url=await ev(f'(()=>{{const c=new THREE.Color({color}).convertSRGBToLinear(); return __flowOnly({k/FLOWS}, c.getHex())}})()')
                    save(f'a{t}{i}_{k}', img(url), 48)
                print(t,i,flush=True)
        print('errors',errs); await b.close()
    with open(OUT+'/frames.js','w') as f:
        f.write('// where each picture of the car belongs on the 700 x 350 stage. Made by art/stage3d.py\n.pragma library\nvar at = '+json.dumps(AT,separators=(',',':'))+'\n')
asyncio.run(main())
