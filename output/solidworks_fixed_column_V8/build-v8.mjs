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
const steel="Q355B";
function read(id){
 const bytes=fs.readFileSync(path.join(root,"..","solidworks_fixed_column_V7","STEP",id+".step"));
 const ptr=kernel._malloc(bytes.length);
 try{kernel.HEAPU8.set(bytes,ptr);const s=kernel.readStep(ptr,bytes.length,"mm");if(s.isNull())throw Error(id);return s;}
 finally{kernel._free(ptr);}
}
function cyl(x,y,z,r,l,dx,dy,dz){return kernel.makeCylinder(r,l,dx,dy,dz,x,y,z);}
function cone(x,y,z,r,s,h,dx,dy,dz){return kernel.makeCone(r,s,h,dx,dy,dz,x,y,z);}
function capsule(x,a,b,z,r,h){
 return fuse(fuse(box(x-r,a,z,2*r,b-a,h),cylinder(x,a,z,r,h)),cylinder(x,b,z,r,h));
}
function rect(x,y,w,d,r,z,h){
 let s=fuse(box(x+r,y,z,w-2*r,d,h),box(x,y+r,z,w,d-2*r,h));
 for(const xx of [x+r,x+w-r])for(const yy of [y+r,y+d-r])s=fuse(s,cylinder(xx,yy,z,r,h));return s;
}
function left(side,lo,hi){return side>0?lo:-hi;}
function sideBox(side,lo,hi,y,z,depth,height){return box(left(side,lo,hi),y,z,hi-lo,depth,height);}
function cskZ(s,x,y,z,th,r,R){
 s=cut(s,cylinder(x,y,z-.1,r,th+.2));
 return cut(s,cone(x,y,z+th-(R-r),r,R+.001,R-r+.002,0,0,1));
}
function cskY(s,x,face,z,th,r,R,side){
 s=cut(s,cyl(x,face+side*.1,z,r,th+.2,0,-side,0));
 return cut(s,cone(x,face+side*.002,z,R+.002,r,R-r+.004,0,-side,0));
}
const frontBases=[-205,-128,-43,43,128,205].map(x=>[x,-140]);
const rearBases=[-90,-58,-22,22,58,90].map(x=>[x,142]);
const anchors=[...frontBases,...rearBases];
const dowels=[-100,100].flatMap(x=>[-109,109].map(y=>[x,y]));
let base=box(-260,-180,0,520,360,20);
let flange=cut(box(-240,-160,20,480,320,16),rect(-160,-80,320,160,15,19.9,16.2));
for(const [x,y] of anchors){
 base=cut(base,cylinder(x,y,4,5.1,16.1));
 flange=cskZ(flange,x,y,20,16,6.75,13.6);
}
for(const [x,y] of dowels){
 base=cut(base,cylinder(x,y,7.9,5,12.2));
 flange=cut(flange,cylinder(x,y,19.9,5,16.2));
}
const slots=[];
for(const side of [-1,1]){
 const x=side*188;
 flange=cut(flange,capsule(x,0,135,31.5,26.3,4.7));
 flange=cut(flange,cylinder(x,0,29.8,12,6.4));
 flange=cut(flange,capsule(x,129,135,29.8,10.0,6.4));
 flange=cut(flange,sideBox(side,160.8,178.2,-37.2,19.9,10.4,16.2));
 flange=cut(flange,sideBox(side,215.8,228.2,-36.2,19.9,64.4,16.2));
 flange=cut(flange,sideBox(side,143,154,88.8,19.9,86.4,16.2));
 flange=cut(flange,sideBox(side,220,231,88.8,19.9,86.4,16.2));
 for(const y of [109,158]){
  for(const [lo,hi] of [[126,154],[220,250]]){
   flange=cut(flange,sideBox(side,lo-.3,hi+.3,y-15.3,19.9,30.6,16.2));
  }
  for(const dx of [-54,54]){
   const bx=side*188+dx;
   base=cut(base,cylinder(bx,y,6,3.4,14.1));
   slots.push([bx,y]);
  }
 }
 flange=cut(flange,sideBox(side,230.8,240.2,121.2,19.9,21.6,16.2));
 for(const dx of [-14,14])base=cut(base,cylinder(x+dx,175,10,2.5,10.1));
 flange=cut(flange,sideBox(side,167.8,208.2,169.8,19.9,16.4,16.2));
 flange=cut(flange,sideBox(side,179.8,196.2,159.25,19.9,1.0,16.2));
}
add("V8_01_Unified_Base",base,"V8-01",steel,"12x M12 pilot D10.2 depth16; four D10 H7; eight motor M8 pilots",1);
add("V8_13_Unified_Flange_RevA",flange,"V8-13",steel,"12x D13.5 CSK D27.2; four D10 H7; access and striker end relief",1);
let cap=box(-170,-90,1320,340,180,20);
const roofFast=[];
for(const x of [-120,-40,40,120]){
 for(const y of [-30,30])cap=cut(cap,cylinder(x,y,1326,3.4,14.1));
 for(const y of [-55,55]){cap=cskZ(cap,x,y,1320,20,4.5,9.1);roofFast.push([x,y]);}
}
for(const x of [-80,80])cap=cut(cap,cylinder(x,0,1319.9,4,20.2));
add("V8_27_Top_Bridge_Plate",cap,"V8-27",steel,"Original 8x M8 optical grid plus 8x D9 CSK and 2x D8 H7",1);
const front=[];
for(const z of [380,820]){
 let p=box(-160,-96,z,320,16,140);
 for(const x of [-135,-90,-45,45,90,135])for(const t of [23,117]){
  p=cskY(p,x,-96,z+t,16,4.5,9.1,-1);front.push([x,z+t,3.4]);
 }
 for(const x of [-100,100]){p=cut(p,cylinder(x,-96.1,z+70,4,16.2,"y"));front.push([x,z+70,4]);}
 for(const x of [-60,60])for(const t of [30,110])p=cut(p,cylinder(x,-96.1,z+t,3.4,16.2,"y"));
 add("V8_25_Front_Tie_Plate_"+z,p,"V8-25",steel,"12x D9 CSK, two D8 H7, four M8 expansion",1);
}
const rear=[];
let rb=box(-160,80,520,320,12,750);
for(const x of [-135,-55,55,135])for(const z of [560,780,1010,1220]){
 rb=cskY(rb,x,92,z,12,4.5,9.1,1);rear.push([x,z,3.4]);
}
for(const [x,z] of [[-75,645],[75,1160]]){rb=cut(rb,cylinder(x,79.9,z,4,12.2,"y"));rear.push([x,z,4]);}
for(const x of [-100,100])for(const z of [610,735,860,985,1110,1200]){
 rb=cut(rb,cylinder(x,83.8,z,2.5,8.3,"y"));
 rb=cut(rb,cylinder(x,91.2,z,3.9,.9,"y"));
}
add("V8_26_Rear_Tie_Base",rb,"V8-26",steel,"16x D9 CSK; two D8 H7; 12 M6 pilots",1);
for(const side of [-1,1]){
 const tag=side<0?"L":"R";
 let col=fuse(read("V7_02_Column"),roundBox(140,5,1308,12));
 for(const [gx,gy] of roofFast.filter(([x])=>x*side>0))col=cut(col,cylinder(side*gy,-side*(gx-side*80),1308,3.4,12.1));
 col=cut(col,cylinder(0,0,1309.9,4,10.2));
 for(const [rows,face] of [[front,-80],[rear,80]]){
  for(const [gx,z,r] of rows.filter(([x])=>x*side>0)){
   col=cut(col,cyl(side*face,-side*(gx-side*80),z,r,10.1,-side*Math.sign(face),0,0));
  }
 }
 add("V8_02_Column_"+tag,col,"S355NH SHS 160x160x10 L1300","EN 10210","Thread and dowel bores; internal machined top seat weld envelope",1,false,"Local native transform: use V7 side-specific rotation");
}
let carrier=read("V7_06_Carrier");
let face=box(-83,-182,280,166,20,200);
for(const x of [-72,72])for(const z of [300,340,420,460]){
 carrier=cut(carrier,cylinder(x,-162.1,z,3.4,16.1,"y"));
 face=cskY(face,x,-182,z,20,4.5,9.1,-1);
}
for(const x of [-74,74]){
 carrier=cut(carrier,cylinder(x,-162.1,365,4,10.2,"y"));
 face=cut(face,cylinder(x,-182.1,365,4,20.2,"y"));
}
for(const [x,z] of [[-47.631397,-27.5],[-47.631397,27.5],[47.631397,-27.5],[47.631397,27.5],[0,55]])face=cut(face,cylinder(x,-182.1,380+z,2.1,12.1,"y"));
for(const x of [-55,55])face=cut(face,cylinder(x,-182.1,370,2.5,7.1,"y"));
for(const x of [-68,68])for(const z of [310,380,450])face=cut(face,cylinder(x,-182.1,z,2.5,14.1,"y"));
add("V8_06_Carrier",carrier,"V8-06","7075-T6","8x M8 pilots; two D8 dowel bores",2,true);
add("V8_12_Torso_Interface",face,"V8-12","7075-T6","8x D9 CSK; 2x D8 H7; XI1305 5x M5 depth12",2,true);
for(const side of [-1,1]){
 const tag=side<0?"L":"R", x=side*100;
 let tr=box(x-16,92,580,32,20,650);
 tr=cut(tr,box(x-13,95,579.9,26,14,650.2));
 tr=cut(tr,box(x-8,108.9,579.9,16,3.2,650.2));
 for(const z of [610,735,860,985,1110,1200])tr=cskY(tr,x,95,z,3,3.3,6.75,1);
 if(side>0)for(let z=650;z<=1150;z+=50)tr=cut(tr,box(106,102,z-4.25,10.1,10.1,8.5));
 add("V8_28_Rear_Slide_Track_"+tag,tr,"V8-28"+tag,"6061-T6","M6 CSK, removable POM liners",1,false,"Backer floor relief around CSK transition");
 for(const [i,dx] of [[1,-12.8],[2,0]]){
  add("V8_36_POM_Wear_Strip_"+tag+i,box(x+dx,95,580,12.8,3,650),"V8-36","POM","12.8x3x650; N83; positive Y clearance 0.15",1);
 }
}
let pc=read("V7_29_Panel_Carriage");
for(const x of [-100,100])pc=cut(pc,box(x-12.15,95.8,-40.2,24.3,2.35,80.4));
add("V8_29_Panel_Carriage",pc,"V8-29","7075-T6","Shoes relieved to Y98.15; liner outer plane Y98",1,true);
for(const side of [-1,1]){
 const tag=side<0?"L":"R",cx=side*188;
 let m=read("V7_32_Root_Motor_Mount_"+tag);
 for(const y of [109,158]){
  for(const [lo,hi] of [[126,154],[220,250]])m=fuse(m,sideBox(side,lo,hi,y-12,20,24,8));
  for(const dx of [-54,54])m=cut(m,capsule(cx+dx,y-3,y+3,19.9,4.5,8.2));
 }
 m=fuse(m,box(cx-8,162.5,20,16,4,35));
 add("V8_32_Root_Motor_Mount_"+tag,m,"V8-32",steel,"4x D9x15 slots at foot; reinforced striker face Y166.5",1);
 let b=box(cx-20,170,20,40,16,25);
 b=cut(b,cylinder(cx,169.9,32.5,3.4,16.2,"y"));
 for(const dx of [-14,14]){
  b=cut(b,cylinder(cx+dx,175,19.9,3.3,25.2));
  b=cut(b,cylinder(cx+dx,175,39,5.6,6.2));
 }
 add("V8_35_Tensioner_Block_"+tag,b,"V8-35",steel,"40x16x25; M8 horizontal pilot; dual M6 anchor",1,false,"Rear overhang 6 mm; mounting footprint retained");
 const screw=cyl(cx,166.5,32.5,3.35,22,0,1,0);
 add("V8_38_Adjusting_Screw_"+tag,screw,"M8x22","ISO 4026 candidate","Minor geometry envelope; adjust at locking torque",1,false,"Manufacturing length and tip style pending");
}
fs.writeFileSync(path.join(root,"Audit","New_Parts_OCCT.json"),JSON.stringify(inventory,null,2)+"\n");
for(const p of components)p.shape.delete();



