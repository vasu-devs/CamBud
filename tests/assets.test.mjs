import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { compositionCatalog, compositionFor, compositionOptions, project, shadowsSVG } from '../web/composition-core.js';
import { scenes } from '../web/core.js';

test('native and preview share exactly the same composition rules', async () => {
  assert.deepEqual(JSON.parse(await readFile(new URL('../ios/Resources/compositions.json', import.meta.url), 'utf8')), compositionCatalog);
});
test('all settings provide solo, pair and group layouts with exactly one shadow each', () => {
  for (const scene of scenes) for (let n=1;n<=6;n++) {
    const plan=compositionFor(scene,n);
    assert.equal(plan.people,n);assert.equal(plan.slots.length,n);assert.ok(plan.scenes.includes(scene));
    assert.equal((shadowsSVG(plan).match(/<path /g)||[]).length,n);
  }
});
test('silhouette joints, head and foot bounds fit inside the portrait viewport', () => {
  for (const plan of compositionCatalog.layouts) for (const slot of plan.slots) {
    assert.ok(slot.x-slot.width/2>=0 && slot.x+slot.width/2<=1);
    assert.ok(slot.foot-slot.height>=0 && slot.foot<=.92);
    const rig=compositionCatalog.rigs.find(r=>r.id===slot.rig);assert.ok(rig);
    assert.equal(Object.keys(rig.points).length,13);
    for(const p of Object.values(rig.points)){assert.ok(project(slot,p).every(v=>Number.isFinite(v)&&v>=0&&v<=1));}
    assert.ok(rig.points.nose[1]-.065>=0);
    assert.ok(Math.max(rig.points.leftAnkle[1],rig.points.rightAnkle[1])+.027<1);
  }
});

test('solo and group shadows preserve human proportions instead of stretching', () => {
  for (const plan of compositionCatalog.layouts) for (const s of plan.slots) {
    // The portrait viewport is 300×400; anatomy is authored at 200×400.
    assert.ok(Math.abs(s.width*300/200-s.height)<1e-9, `${plan.id} stretches a body`);
  }
  for (const rig of compositionCatalog.rigs) {
    const p=rig.points;
    const bodyHeight=Math.max(p.leftAnkle[1],p.rightAnkle[1])+.027-(p.nose[1]-.065);
    assert.ok(bodyHeight/.13>=6.5 && bodyHeight/.13<=8, `${rig.id} head/body ratio`);
    for(const side of ['left','right']){
      const length=(a,b)=>Math.hypot((p[a][0]-p[b][0])*.5,p[a][1]-p[b][1]);
      const thigh=length(side+'Hip',side+'Knee'),calf=length(side+'Knee',side+'Ankle');
      assert.ok(thigh/calf>.7 && thigh/calf<1.4, `${rig.id} leg proportions`);
    }
  }
});
test('scene and group changes generate distinct arrangements and alternatives retain count', () => {
  assert.notEqual(compositionFor('Beach',1).id,compositionFor('City',1).id);
  assert.notEqual(compositionFor('Beach',2).id,compositionFor('City',2).id);
  for(let n=1;n<=6;n++)for(let i=0;i<12;i++)assert.equal(compositionFor('City',n,i).slots.length,n);
  assert.equal(compositionFor(null,0).id,'solo-calm');
  assert.equal(compositionFor('City',9).people,6);
  assert.ok(compositionOptions('City',3).every(p=>p.people===3));
});
test('shadow rendering contains vector anatomy only, with no photographed people', () => {
  for(const plan of compositionCatalog.layouts){const svg=shadowsSVG(plan);assert.doesNotMatch(svg,/<image|\.png|NaN|undefined/);assert.match(svg,/<path/);}
});
test('StoreKit test catalog retains the existing photo plans', async () => {
 const config=JSON.parse(await readFile(new URL('../ios/Config/CamBud.storekit', import.meta.url),'utf8'));
 assert.deepEqual(config.products.map(p=>[p.productID,p.type]),[['com.cambud.photos.50','Consumable'],['com.cambud.photos.200','Consumable'],['com.cambud.pro.lifetime','NonConsumable']]);
});
test('private build remains manual and uses no hosted runner', async () => {
 const workflow=await readFile(new URL('../.github/workflows/ios-private.yml',import.meta.url),'utf8');
 assert.match(workflow,/workflow_dispatch:/);assert.doesNotMatch(workflow,/^\s+push:/m);assert.match(workflow,/runs-on: \[self-hosted, macOS, cambud-ios\]/);
});
