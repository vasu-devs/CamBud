import test from 'node:test';
import assert from 'node:assert/strict';
import { analyzePixels, coverCrop } from '../web/core.js';

test('lighting advice responds to dark, balanced and overexposed input',()=>{
 assert.equal(analyzePixels(new Uint8ClampedArray([0,0,0,255])).light,'Low light');
 assert.equal(analyzePixels(new Uint8ClampedArray([128,128,128,255])).light,'Balanced light');
 assert.equal(analyzePixels(new Uint8ClampedArray([255,255,255,255])).light,'Bright light');
 assert.throws(()=>analyzePixels([]));assert.throws(()=>analyzePixels([1,2,3]));
});
test('vertical 3:4 capture crops landscape camera frames without stretching',()=>{
 const crop=coverCrop(1920,1080,1200,1600);assert.equal(crop.h,1080);assert.equal(crop.w,810);assert.equal(crop.x,555);assert.equal(crop.y,0);
});
test('all sensor shapes produce centered upright 3:4 crops',()=>{
 for(const [sw,sh] of [[1080,1920],[1920,1080],[4032,3024],[3024,4032],[1200,1200]]){const c=coverCrop(sw,sh,1200,1600);assert.ok(Math.abs(c.w/c.h-.75)<.0001);assert.ok(c.x>=0&&c.y>=0&&c.w<=sw&&c.h<=sh);}
});
