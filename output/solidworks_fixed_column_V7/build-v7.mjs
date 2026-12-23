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
const steel="Q355B", sy=-108;
function read(id){
 const bytes=fs.readFileSync(path.join(root,"..","solidworks_fixed_column_V6","STEP",id+".step"));
 const ptr=kernel._malloc(bytes.length);
 try{kernel.HEAPU8.set(bytes,ptr);const s=kernel.readStep(ptr,bytes.length,"mm");if(s.isNull())throw Error(id);return s;}
 finally{kernel._free(ptr);}
}
function capsule(x,a,b,z,r,h){
 return fuse(fuse(box(x-r,a,z,2*r,b-a,h),cylinder(x,a,z,r,h)),cylinder(x,b,z,r,h));
}
function xleft(side,lo,hi){return side>0?lo:-hi;}
function sideBox(side,lo,hi,y,z,depth,height){return box(xleft(side,lo,hi),y,z,hi-lo,depth,height);}
function axleBox(y,z,h){
 return cut(box(-35,y-32,z,70,60,h),cylinder(0,y,z-.1,7.55,h+.2));
}
let col=read("V6_02_Column");
col=cut(col,box(-9,-80.05,349,18,1.35,619));
add("V7_02_Column",col,"S355NH 160x160x10 L1300","EN 10210","18 x 1.30 nut sweep relief Z349-968",2,false,"Modified; verify minimum wall and fatigue");
let flange=read("V6_13_Unified_Flange");
for(const side of [-1,1]){
 flange=cut(flange,capsule(side*188,0,132,31.5,26.3,4.7));
 for(const y of [0,132])flange=cut(flange,cylinder(side*188,y,29.8,12,6.4));
 flange=cut(flange,sideBox(side,160.8,178.2,-37.2,19.9,10.4,16.2));
 flange=cut(flange,sideBox(side,215.8,228.2,-36.2,19.9,64.4,16.2));
 flange=cut(flange,sideBox(side,143,154,91.9,19.9,80.2,16.2));
 flange=cut(flange,sideBox(side,220,231,91.9,19.9,80.2,16.2));
}
add("V7_13_Unified_Flange",flange,"V7-13",steel,"V6 with shallow belt trench and through pockets at feet",1,false,"Flange edge/sockets and anchoring require redesign review");
for(const side of [-1,1]){
 const tag=side>0?"R":"L";
 let g=read("V6_15_Outer_Gusset_Side"+tag+"_Final");
 g=cut(g,sideBox(side,159.95,220.2,31.8,35.8,10.4,59.4));
 if(side<0){
   g=cut(g,sideBox(side,159.92,228.2,-38.2,35.9,6.4,29.3));
   g=cut(g,sideBox(side,159.92,220.2,-35.2,64.8,3.4,30.4));
 }
 g=cut(g,sideBox(side,177.8,198.2,side>0?31.8:-34.2,94.8,2.4,20.4));
 add("V7_15_Outer_Gusset_Side"+tag,g,"V7-15",steel,"Root-drive cope relief; verify revised toe support",1,false,"Check weld and retain support at trial assembly");
}
let plate=box(-170,-90,1320,340,180,20);
for(const x of [-120,-40,40,120])for(const y of [-30,30])plate=cut(plate,cylinder(x,y,1326,3.4,14.1));
add("V7_27_Top_Bridge_Plate",plate,"V7-27",steel,"340x180x20; grid 4x2 P80x60; D6.8 blind pilots",1);
let screw=fuse(cylinder(0,sy,30,6,24),cylinder(0,sy,54,7.5,41));
screw=fuse(screw,cylinder(0,sy,95,10,1170));
screw=fuse(screw,cylinder(0,sy,1265,7.5,27));
add("V7_05_Screw",screw,"R20-10 custom L1262","HIWIN candidate","Z30-1292; D12 lower pulley land; D15 bearing journals",2,false,"End drawing and full active thread length require supplier confirmation");
let nut=read("V6_11_Nut");const n0=nut;nut=kernel.translate(nut,0,2,0);n0.delete();
add("V7_11_Nut",nut,"R20-10K4-FSCEW","HIWIN","D36/D58, shifted 2 mm",2,true,"Supplier envelope");
let bracket=fuse(cylinder(0,sy,361,29,5),box(-15,-142,361,30,15,5));
bracket=fuse(bracket,box(-32,-142,361,64,3,47));
bracket=cut(bracket,cylinder(0,sy,360.9,18.1,5.2));
for(let i=0;i<6;i++){
 const t=(30+i*60)*Math.PI/180;
 bracket=cut(bracket,cylinder(23.5*Math.cos(t),sy+23.5*Math.sin(t),360.9,2.1,5.2));
}
add("V7_17_Nut_Bracket",bracket,"V7-17",steel,"R20 centered on +/-188; carrier face preserved",2,true);
add("V7_14_Bearing_BK15",axleBox(sy,65,30),"BK15","Supplier TBD","70x60x30; lower fixed; Z65-95",2,false,"Envelope / confirm thrust and preload");
add("V7_14_Bearing_BF15",axleBox(sy,1265,22),"BF15","Supplier TBD","70x60x22; upper floating; Z1265-1287",2,false,"Envelope / confirm float and retention");
let upper=box(-36,-142,1287,72,62,16);
upper=cut(upper,cylinder(0,sy,1286.9,9,16.2));
add("V7_36_Upper_Float_Seat",upper,"V7-36",steel,"Upper bearing cap bracket; hollow D18",2);
for(const [row,z] of [["Lower",95],["Upper",1245]])for(const [tag,x] of [["Left",-24],["Right",24]]){
 add("V7_21_Poly_Buffer_"+row+"_"+tag,cylinder(x,sy,z,10,20),"GELSMR20","MISUMI candidate","D20x20 envelope",2,false,"Legacy placeholder / retest sizing");
}
for(const side of [-1,1]){
 const x=side*188,tag=side>0?"R":"L";
 let ped=sideBox(side,160,220,-35,55,67,10);
 ped=fuse(ped,sideBox(side,161,178,-37,20,10,35));
 ped=fuse(ped,sideBox(side,216,228,-36,20,64,35));
 ped=cut(ped,cylinder(x,0,54.9,8,10.2));
 for(const y of [-25,25])for(const dx of [-18,18])ped=cut(ped,cylinder(x+dx,y,56,3,9.1));
 add("V7_31_Root_Bearing_Pedestal_"+tag,ped,"V7-31",steel,"45 mm portal; Y belt passage under top plate",1);
 let mt=sideBox(side,142,234,86,55,92,10);
 mt=fuse(mt,sideBox(side,143.5,153.5,92,20,80,35));
 mt=fuse(mt,sideBox(side,220.5,230.5,92,20,80,35));
 mt=cut(mt,capsule(x,129,135,54.9,13,10.2));
 mt=cut(mt,capsule(x,129,135,61.5,35,3.6));
 for(let i=0;i<4;i++){
  const t=(45+i*90)*Math.PI/180;
  mt=cut(mt,capsule(x+45*Math.cos(t),129+45*Math.sin(t),135+45*Math.sin(t),54.9,3.3,10.2));
 }
 add("V7_32_Root_Motor_Mount_"+tag,mt,"V7-32",steel,"Z20-65; relieved D70 pilot and 4 slotted D6.6; Y +/-3",1);
 let motor=fuse(box(x-40,92,65,80,80,148.3),cylinder(x,132,30,9.5,35));
 add("V7_19_Servo_Motor_"+tag,motor,"ECM-B3M-C20807RS1","Delta","Root inverted 80 square; shaft D19; connector omitted",1,false,"RS1 as specified; no holding brake; release pending");
 for(const [role,y,r] of [["Screw",0,6.05],["Motor",132,9.55]]){
  let pulley=cylinder(x,y,32,23.3,22);
  pulley=cut(pulley,cylinder(x,y,31.9,r,22.2));
  add("V7_33_Timing_Pulley_"+role+"_"+tag,pulley,"30-5M-15 "+role,"Supplier TBD","OD46.6 x22; bore "+(2*r).toFixed(1)+"; teeth simplified",1,false,"Confirm fit/key/overhung load");
 }
 let belt=capsule(x,0,132,35.5,26,15);
 belt=cut(belt,capsule(x,0,132,35.4,23.35,15.2));
 add("V7_34_Timing_Belt_"+tag,belt,"415-5M-15","Gates candidate","83 teeth; fit envelope at C132; set C132.5 at ideal pitch",1,false,"No tooth/pretension simulation");
 let guard=cut(sideBox(side,160.2,217,39,38,58,15),sideBox(side,162,215,38.9,37.9,58.2,13.3));
 add("V7_35_Timing_Guard_"+tag,guard,"V7-35","Sheet steel candidate","Midspan removable cover envelope",1,false,"End shielding and fastener details open");
}
fs.writeFileSync(path.join(root,"Audit","New_Parts_OCCT.json"),JSON.stringify(inventory,null,2)+"\n");
for(const p of components)p.shape.delete();



