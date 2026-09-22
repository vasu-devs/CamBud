export const scenes = ['Outdoors', 'City', 'Café', 'Beach', 'Indoors'];
import { poses } from './poses.js';
export { poses };
export function recommend(scene) { return [...poses].sort((a,b) => Number(b.scene.includes(scene))-Number(a.scene.includes(scene))); }
export function analyzePixels(data) {
 if (!data.length || data.length % 4) throw new Error('An RGBA image is required.');
 let light=0,green=0,blue=0;
 for(let i=0;i<data.length;i+=4){const [r,g,b]=data.slice(i,i+3);light+=.2126*r+.7152*g+.0722*b; if(g>r*1.12&&g>b*1.08)green++;if(b>r*1.15&&b>g*1.05)blue++;}
 const count=data.length/4,brightness=light/count;
 return { brightness, light:brightness<65?'Low light':brightness>205?'Bright light':'Balanced light', palette:green/count>.25?'Green surroundings':blue/count>.3?'Cool surroundings':'Warm & neutral', tip:brightness<65?'Move toward a window or a brighter space for a clearer photo.':brightness>205?'Turn away from harsh direct light and try some open shade.':'Keep the light in front of you for soft, natural detail.' };
}
export function coverCrop(sw,sh,dw,dh){ const scale=Math.max(dw/sw,dh/sh);const w=dw/scale,h=dh/scale; return {x:(sw-w)/2,y:(sh-h)/2,w,h}; }
export function poseSVG(pose, className='') {
 return `<img class="human-pose ${className}" src="/assets/poses/${pose.asset}.png" alt="" aria-hidden="true" loading="lazy">`;
}
