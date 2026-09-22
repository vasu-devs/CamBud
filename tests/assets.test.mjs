import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { poses } from '../web/poses.js';

test('all eight human references are packaged identically for iPhone and browser', async () => {
  assert.equal(poses.length, 8);
  for (const pose of poses) {
    const web = await readFile(new URL(`../web/assets/poses/${pose.asset}.png`, import.meta.url));
    const native = await readFile(new URL(`../ios/Resources/Assets.xcassets/${pose.asset}.imageset/${pose.asset}.png`, import.meta.url));
    assert.ok(web.equals(native));
    assert.equal(web.readUInt32BE(16), 1024); assert.equal(web.readUInt32BE(20), 1536);
    assert.equal(web[25], 6, 'RGBA transparency required');
    assert.equal(Object.keys(pose.targets).length, 13);
    assert.ok(Object.values(pose.targets).every(pair => pair.length === 2 && pair.every(v => v >= 0 && v <= 1)));
  }
});
test('StoreKit test catalog and purchase identifiers agree', async () => {
  const config = JSON.parse(await readFile(new URL('../ios/Config/CamBud.storekit', import.meta.url), 'utf8'));
  assert.deepEqual(config.products.map(p => [p.productID, p.type]), [['com.cambud.photos.50','Consumable'], ['com.cambud.photos.200','Consumable'], ['com.cambud.pro.lifetime','NonConsumable']]);
});
test('build workflow has no push trigger or paid hosted runner', async () => {
  const workflow = await readFile(new URL('../.github/workflows/ios-private.yml', import.meta.url), 'utf8');
  assert.match(workflow, /workflow_dispatch:/); assert.doesNotMatch(workflow, /^\s+push:/m);
  assert.match(workflow, /runs-on: \[self-hosted, macOS, cambud-ios\]/);
});
