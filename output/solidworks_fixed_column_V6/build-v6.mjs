import fs from 'node:fs';
import path from 'node:path';
import createKernel from '../../vendor_step/_tmp_torso/package/dist/wasm/occtjs.js';

const root=path.dirname(new URL(import.meta.url).pathname.slice(1));
const kernel=await createKernel({wasmBinary:fs.readFileSync(
    'vendor_step/_tmp_torso/package/dist/wasm/occtjs.wasm')});
const inventory=[];
const components=[];
function box(x,y,z,width,depth,height){
  const base=kernel.makeBox(width,depth,height);
  try{return kernel.translate(base,x,y,z);}finally{base.delete();}
}
function combine(a,b,operation){
  const result=kernel[operation](a,b);
  a.delete();
  b.delete();
  if(result.isNull()) throw Error(operation+' failed: '+kernel.lastError());
  return result;
}
function cut(a,b){return combine(a,b,'cut');}
function fuse(a,b){return combine(a,b,'fuse');}
function cylinder(x,y,z,r,length,axis='z'){
  return kernel.makeCylinder(r,length,0,axis==='y'?1:0,axis==='z'?1:0,x,y,z);
}
function roundBox(size,r,z,height){
  const half=size/2;
  let result=fuse(box(-half+r,-half,z,size-2*r,size,height),box(-half,-half+r,z,size,size-2*r,height));
  for(const x of [-half+r,half-r]){
    for(const y of [-half+r,half-r]) result=fuse(result,cylinder(x,y,z,r,height));
  }
  return result;
}
function measured(v){
  if(typeof v.get!=='function') return Array.from(v);
  try{return Array.from({length:v.size()},(_,i)=>v.get(i));}finally{v.delete();}
}
function add(id,shape,partNumber,brand,spec,qty,moving=false,status='Geometry verified'){
  if(!shape.isValid()) throw Error(id+' topology invalid');
  const bounds=measured(shape.bounds());
  const step=kernel.writeStep(shape,'mm');
  if(bounds.length!==6||!step.startsWith('ISO-10303-21;')) throw Error(id+' export failed');
  const file=path.join(root,'STEP',id+'.step');
  fs.writeFileSync(file,step);
  const bytes=fs.readFileSync(file);
  const ptr=kernel._malloc(bytes.length);
  try{
    kernel.HEAPU8.set(bytes,ptr);
    const reread=kernel.readStep(ptr,bytes.length,'mm');
    try {
      if(reread.isNull()||!reread.isValid()||Math.abs(reread.volume()-shape.volume())>0.1)
        throw Error(id+' STEP verification failed');
    } finally{reread.delete();}
  } finally{kernel._free(ptr);}
  inventory.push({id,partNumber,brand,spec,qty,moving,status,bounds,volume:shape.volume()});
  components.push({id,shape,bounds,moving});
  return shape;
}
const offsetFront=[[-220,-135],[-75,-135],[75,-135],[220,-135],[-220,135],[-75,135],[75,135],[220,135],[-220,-45],[-220,45],[220,-45],[220,45]];
const pins=[[-185,-115],[185,-115],[-185,115],[185,115]];
function thruZ(s,z,h){for (const [x,y] of offsetFront)s=cut(s,cylinder(x,y,z-.1,7,h+.2));for(const [x,y] of pins)s=cut(s,cylinder(x,y,z-.1,5,h+.2));return s;}
function poly(points,dx,dy,dz){
  const p=kernel._malloc(points.length*24);
  try{new Float64Array(kernel.HEAPU8.buffer,p,points.length*3).set(points.flat());
    const wire=kernel.makePolygon(p,points.length,true);
    try{return kernel.extrude(wire,dx,dy,dz,true);}finally{wire.delete();}
  }finally{kernel._free(p);}
}
function rectRound(x,y,w,d,r,z,h){
  let s=fuse(box(x+r,y,z,w-2*r,d,h),box(x,y+r,z,w,d-2*r,h));
  for(const xx of [x+r,x+w-r])for(const yy of [y+r,y+d-r])s=fuse(s,cylinder(xx,yy,z,r,h));return s;
}
const steel="Q355B",al="6061-T6";
add("V6_01_Unified_Base",thruZ(box(-260,-180,0,520,360,20),0,20),"V6-01",steel,"520x360x20; D14x12 D10x4",1);
let flange=thruZ(box(-240,-160,20,480,320,16),20,16);
flange=cut(flange,rectRound(-160,-80,320,160,15,19.9,16.2));
add("V6_13_Unified_Flange",flange,"V6-13",steel,"480x320x16; double SHS socket R15",1);
for(const sy of [-1,1])for(const sx of [-1,1]){
  const x=sx*110-5, y=sy*80;
  add("V6_15_Outer_Gusset_"+(sy<0?"Front":"Rear")+(sx<0?"L":"R"),poly([[x,y,36],[x,y+sy*60,36],[x,y,176]],10,0,0),"V6-15A",steel,"60x140x10",1);
}
for(const sx of [-1,1]){
  const x=sx*160,y=sx*37-5;
  let g=poly([[x,y,36],[x+sx*60,y,36],[x,y,176]],0,10,0);
  g=cut(g,box(sx>0?161.8:-226,sx>0?31.9:-35.2,35.9,64.2,3.3,22.3));
  g=cut(g,box(sx>0?159.9:-193.1,sx>0?36.8:-42.1,64.8,33.2,5.3,112.0));
  g=cut(g,box(sx>0?179.8:-200.2,sx>0?31.9:-34.2,57.8,20.4,2.3,20.4));
  add("V6_15_Outer_Gusset_Side"+(sx<0?"L":"R")+"_Final",g,"V6-15B",steel,"60x140x10; y=+/-37; BF15, buffer and rail-strip relief",1);
}
for(const z of [380,820]){
  let p=box(-160,-96,z,320,16,140);
  for(const x of [-125,-80,-35,35,80,125])for(const t of [23,117])p=cut(p,cylinder(x,-96.1,z+t,5.5,16.2,"y"));
  for(const x of [-60,60])for(const t of [30,110])p=cut(p,cylinder(x,-96.1,z+t,3.4,16.2,"y"));
  add("V6_25_Front_Tie_Plate_"+z,p,"V6-25",steel,"320x16x140; 12 D11; 4 M8 pilots",1);
}
let rear=box(-160,80,520,320,12,750);
for(const x of [-135,-55,55,135])for(const z of [560,780,1010,1220])rear=cut(rear,cylinder(x,79.9,z,5.5,12.2,"y"));
for(const x of [-100,100])for(const z of [610,735,860,985,1110,1200])rear=cut(rear,cylinder(x,83.9,z,2.1,8.2,"y"));
add("V6_26_Rear_Tie_Base",rear,"V6-26",steel,"320x12x750; 16 D11; 12 M5 pilots",1);
let bridge=box(-170,-90,1320,340,180,20);
for(const x of [-171,139])bridge=cut(bridge,box(x,-51,1319.9,32,102,20.2));
for(const x of [-60,60])for(const y of [-50,50])bridge=cut(bridge,cylinder(x,y,1319.9,3.4,20.2));
add("V6_27_Top_Bridge_Plate",bridge,"V6-27",steel,"340x180x20; 4 M8 pilots; motor-mount relief",1);
for(const x of [-100,100]){
  let track=box(x-16,92,580,32,20,650);
  track=cut(track,box(x-13,95,579.9,26,14,650.2));
  track=cut(track,box(x-8,108.9,579.9,16,3.2,650.2));
  for(const z of [610,735,860,985,1110,1200])track=cut(track,cylinder(x,91.9,z,2.75,3.2,"y"));
  if(x>0)for(let z=650;z<=1150;z+=50)track=cut(track,box(106,102,z-4.25,10.1,10.1,8.5));
  add("V6_28_Rear_Slide_Track_"+(x<0?"L":"R"),track,"V6-28"+(x<0?"L":"R"),al,"C32x20 L650 mouth16 wall3; right 11 slots",1);
}
let carriage=box(-107,113,-55,214,8,110);
for(const x of [-100,100]){
  carriage=fuse(carriage,box(x-7,105,-40,14,8,80));
  carriage=fuse(carriage,box(x-12,96,-40,24,9,80));
}
carriage=fuse(carriage,box(107,113,-9,5,8,18));
carriage=fuse(carriage,box(101,103,-8,6,11,16));
carriage=cut(carriage,kernel.makeCylinder(4.05,14,1,0,0,99,107,0));
const ang=15*Math.PI/180;
function tilt(s,yp){
  const r=kernel.rotate(s,1,0,0,ang);s.delete();
  const p=kernel.translate(r,0,yp,0);r.delete();return p;
}
let panelPlate=box(-65,0,-65,130,5,130);
for(const x of [-50,50])for(const z of [-50,50])panelPlate=cut(panelPlate,cylinder(x,-.1,z,2.75,5.2,"y"));
carriage=fuse(carriage,tilt(panelPlate,138));
for(const x of [-48,30])carriage=fuse(carriage,box(x,120,-12,18,19,24));
add("V6_29_Panel_Carriage",carriage,"V6-29","7075-T6 / POM","VESA100; 15deg; POM shoe envelopes",1,true);
add("V6_30_Control_Panel",tilt(box(-140,5,-95,280,28,190),138),"V6-30","Supplier TBD","280x28x190 VESA100; 15deg",1,true,"Concept envelope");
add("V6_31_Panel_Lock_Pin",kernel.makeCylinder(4,10,1,0,0,106,107,0),"V6-31","Stainless candidate","D8 effective engagement; slot width8.5; retract for travel",1,true);
fs.writeFileSync(path.join(root,"Audit","New_Parts_OCCT.json"),JSON.stringify(inventory,null,2)+"\n");
for(const p of components)p.shape.delete();




