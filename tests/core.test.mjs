import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { poses, scenes, recommend, analyzePixels, coverCrop } from '../web/core.js';

test('each environment gets a relevant first recommendation and a free matching pose',()=>{
 for(const scene of scenes){const result=recommend(scene);assert.ok(result[0].scene.includes(scene));assert.ok(result.some(p=>!p.premium&&p.scene.includes(scene)));assert.equal(new Set(result.map(p=>p.id)).size,poses.length);}
});
test('lighting advice responds to dark, balanced and overexposed input',()=>{
 assert.equal(analyzePixels(new Uint8ClampedArray([0,0,0,255])).light,'Low light');
 assert.equal(analyzePixels(new Uint8ClampedArray([128,128,128,255])).light,'Balanced light');
 assert.equal(analyzePixels(new Uint8ClampedArray([255,255,255,255])).light,'Bright light');
 assert.throws(()=>analyzePixels([]));assert.throws(()=>analyzePixels([1,2,3]));
});
test('portrait capture crops landscape camera frames without stretching',()=>{
 const crop=coverCrop(1920,1080,1200,1500);assert.equal(crop.h,1080);assert.equal(crop.w,864);assert.equal(crop.x,528);assert.equal(crop.y,0);
});
test('portrait and square captures preserve aspect ratios',()=>{
 for(const [sw,sh,dw,dh] of [[1080,1920,1200,1500],[1200,1500,128,128],[1200,1500,1200,1500]]){const c=coverCrop(sw,sh,dw,dh);assert.ok(Math.abs(c.w/c.h-dw/dh)<.0001);assert.ok(c.x>=0&&c.y>=0&&c.w<=sw&&c.h<=sh);}
});
test('iPhone and browser share exactly the same pose catalog',async()=>{
 assert.deepEqual(JSON.parse(await readFile(new URL('../ios/Resources/poses.json',import.meta.url),'utf8')),poses);
});
