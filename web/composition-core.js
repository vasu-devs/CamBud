import { compositionCatalog } from './compositions.js';
export { compositionCatalog };
export function compositionOptions(scene, people) {
  const count = Math.max(1, Math.min(6, people));
  const options = compositionCatalog.layouts.filter(p => p.people === count);
  if (!scene) return options.sort((a,b) => b.scenes.length - a.scenes.length);
  return [...options.filter(p => p.scenes.includes(scene)), ...options.filter(p => !p.scenes.includes(scene))];
}
export function compositionFor(scene, people, variant = 0) {
  const options = compositionOptions(scene, people);
  return options[variant % options.length];
}
export function project(slot, point) {
  return [slot.x + ((slot.mirror ? 1-point[0] : point[0])-.5)*slot.width, slot.foot-slot.height+point[1]*slot.height];
}
// A filled, anonymous body contour rather than a photographed person or skeleton.
export function shadowPath(rig) {
  const w=200,h=400, p=name=>[rig.points[name][0]*w,rig.points[name][1]*h];
  let d='';
  const ellipse=(x,y,rx,ry)=>{d+=`M${x-rx},${y}a${rx},${ry} 0 1 1 ${rx*2},0a${rx},${ry} 0 1 1 ${-rx*2},0Z`;};
  const limb=(a,b,ra,rb)=>{const len=Math.hypot(b[0]-a[0],b[1]-a[1])||1,nx=-(b[1]-a[1])/len,ny=(b[0]-a[0])/len;d+=`M${a[0]-nx*ra},${a[1]-ny*ra}L${b[0]-nx*rb},${b[1]-ny*rb}L${b[0]+nx*rb},${b[1]+ny*rb}L${a[0]+nx*ra},${a[1]+ny*ra}Z`;ellipse(...a,ra,ra);ellipse(...b,rb,rb);};
  const head=p('nose'),ls=p('leftShoulder'),rs=p('rightShoulder'),lh=p('leftHip'),rh=p('rightHip');
  ellipse(...head,w*.12,h*.065);
  limb([head[0],head[1]+h*.045],[(ls[0]+rs[0])/2,(ls[1]+rs[1])/2],w*.05,w*.065);
  d+=`M${rs[0]-w*.035},${rs[1]}Q${head[0]},${ls[1]-h*.045} ${ls[0]+w*.035},${ls[1]}C${ls[0]+w*.025},${ls[1]+h*.14} ${lh[0]+w*.025},${lh[1]-h*.06} ${lh[0]+w*.05},${lh[1]+h*.04}Q${(lh[0]+rh[0])/2},${lh[1]+h*.09} ${rh[0]-w*.05},${rh[1]+h*.04}C${rh[0]-w*.025},${rh[1]-h*.06} ${rs[0]-w*.025},${rs[1]+h*.14} ${rs[0]-w*.035},${rs[1]}Z`;
  for(const side of ['left','right']){
    const shoulder=p(side+'Shoulder'),elbow=p(side+'Elbow'),wrist=p(side+'Wrist'),hip=p(side+'Hip'),knee=p(side+'Knee'),ankle=p(side+'Ankle');
    limb(shoulder,elbow,w*.063,w*.043);limb(elbow,wrist,w*.043,w*.029);ellipse(wrist[0],wrist[1]+h*.016,w*.036,h*.024);
    limb(hip,knee,w*.09,w*.052);limb(knee,ankle,w*.052,w*.03);ellipse(ankle[0]+w*.0115,ankle[1]+h*.0095,w*.0675,h*.0175);
  }
  return d;
}
export function shadowsSVG(plan) {
  return `<svg viewBox="0 0 300 400" aria-label="${plan.people} pose shadows" xmlns="http://www.w3.org/2000/svg">${plan.slots.map((s,i)=>{
    const rig=compositionCatalog.rigs.find(r=>r.id===s.rig);
    return `<g transform="translate(${(s.x-s.width/2)*300} ${(s.foot-s.height)*400}) scale(${s.width*300/200} ${s.height})"><g transform="${s.mirror?'translate(200 0) scale(-1 1)':''}"><path d="${shadowPath(rig)}" fill="white"/></g></g><ellipse cx="${s.x*300}" cy="${s.foot*400}" rx="${s.width*300*.24}" ry="4" fill="none" stroke="#d6e9a6" stroke-width=".7" stroke-dasharray="2 2"/><text x="${s.x*300}" y="${s.foot*400+13}" text-anchor="middle" fill="#d6e9a6" font-size="8" font-family="sans-serif">${i+1}</text>`;
  }).join('')}</svg>`;
}
