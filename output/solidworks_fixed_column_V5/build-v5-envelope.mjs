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
function patternZ(body,z,thickness){
  for(const x of [-115,0,115]){
    for(const y of [-115,0,115]){
      if(x||y) body=cut(body,cylinder(x,y,z-.1,7,thickness+.2));
    }
  }
  for(const [x,y] of [[115,75],[-115,-75]]) body=cut(body,cylinder(x,y,z-.1,5,thickness+.2));
  return body;
}
const steel='Q355B / GB/T 1591';
const al='7075-T6';
add('V5_01_Base',patternZ(box(-155,-155,0,310,310,20),0,20),'Q355B 310x310x20',steel,'8xD14 + 2xD10',1);
let flange=patternZ(box(-140,-140,20,280,280,16),20,16);
flange=cut(flange,roundBox(160,15,19.9,16.2));
flange=cut(flange,cylinder(0,-115,26,12,10.1));
add('V5_13_Column_Flange',flange,'V5-13 Q355B',steel,'280x280x16 R15 socket, D24 front counterbore',1);
let tube=cut(roundBox(160,15,20,1300),roundBox(140,5,19.9,1300.2));
for(const side of [-1,1]){
  const x=55*side;
  tube=fuse(tube,box(x-18,-112,65,36,32,1210));
  const shoulder=side<0?x-13:x+10;
  tube=fuse(tube,box(shoulder,-115,65,3,3,1210));
  for(let z=100;z<=1240;z+=60) tube=cut(tube,cylinder(x,-112.1,z,2.1,12.1,'y'));
}
add('V5_02_Column',tube,'S355NH SHS 160x160x10 L1300','EN 10210','R15 outer/R5 inner nominal; 2x Q355B rail strips 36x32x1210',1);
const railIds=['V5_03_Rail_Left','V5_04_Rail_Right'];
for(const side of [-1,1]){
  const x=side*55;
  let rail=box(x-10,-129.5,70,20,17.5,1200);
  for(let z=100;z<=1240;z+=60){
    rail=cut(rail,cylinder(x,-129.6,z,3,17.7,'y'));
    rail=cut(rail,cylinder(x,-129.6,z,4.75,8.6,'y'));
  }
  add(railIds[side<0?0:1],rail,'HGR20R-1200-H','HIWIN','20x17.5x1200; P60 E30 specified cut; 20x M5 fitting',1,false,'Catalogue envelope; E30 special cut to confirm');
}
let carrier=box(-83,-162,185,166,20,390);
for(const side of [-1,1]){
  const centerX=side*55;
  for(const zc of [235,535]){
    for(const dx of [-16,16]){
      for(const dz of [-18,18]){
        carrier=cut(carrier,cylinder(centerX+dx,-162.1,zc+dz,2.75,20.2,'y'));
        const cone=kernel.makeCone(5.3,2.75,2.55,0,1,0,centerX+dx,-162.001,zc+dz);
        carrier=cut(carrier,cone);
      }
    }
  }
}
add('V5_06_Carrier',carrier,'V5-06 7075-T6',al,'166x20x390; four 32x36 block patterns; brake holes pending actual drawing',1,true);
const blockIds=['V5_07_Block_Lower_Left','V5_08_Block_Upper_Left','V5_09_Block_Lower_Right','V5_10_Block_Upper_Right'];
for(const side of [-1,1]){
  const x=55*side;
  for(const [row,zc] of [235,535].entries()){
    let b=box(x-22,-142,zc-38.75,44,25.4,77.5);
    b=cut(b,box(x-10.05,-129.55,zc-38.85,20.1,13.05,77.7));
    for(const dx of [-16,16]) for(const dz of [-18,18]) b=cut(b,cylinder(x+dx,-142.1,zc+dz,2.1,6.1,'y'));
    add(blockIds[(side<0?0:2)+row],b,'HGH20CA-ZA-H-ZZ','HIWIN','44x77.5; H30; 32x36 M5',1,true,'Catalogue envelope; raceway and preload not represented');
  }
}
function triangle(points,dx){
  const q=kernel._malloc(points.length*24);
  try{
    new Float64Array(kernel.HEAPU8.buffer,q,points.length*3).set(points.flat());
    const wire=kernel.makePolygon(q,points.length,true);
    try{return kernel.extrude(wire,dx,0,0,true);}finally{wire.delete();}
  }finally{kernel._free(q);}
}
for(const side of [-1,1]){
  const lr=side<0?'Left':'Right';
  const rearX=65*side-5;
  const frontX=75*side-5;
  add('V5_15_Rear_Gusset_'+lr,triangle([[rearX,80,36],[rearX,130,36],[rearX,80,176]],10),'V5-15 Q355B',steel,'50x140x10 triangular',1);
  let front=triangle([[frontX,-80,36],[frontX,-125,36],[frontX,-80,176]],10);
  front=cut(front,box(55*side-18.5,-112.5,64.5,37,33,112));
  add('V5_16_Front_Gusset_'+lr,front,'V5-16 Q355B',steel,'45x140x10 triangular; cope at mounting strip',1,false,'Cope trial; weld section and strength check pending');
}
const screwId='R20-10K4-FSCEW-1160-1320-C5-Z1';
const screwY=-110;
let screw=fuse(cylinder(0,screwY,36,7.5,24),cylinder(0,screwY,60,10,1205));
screw=fuse(screw,cylinder(0,screwY,1265,7.5,66));
screw=fuse(screw,cylinder(0,screwY,1331,6,25));
add('V5_05_Screw',screw,screwId,'HIWIN','D20 lead10, overall1320; journal placeholders',1,false,'End machining drawing and exact order number required');
let nut=fuse(cylinder(0,screwY,351,18,58),cylinder(0,screwY,351,29,10));
nut=cut(nut,cylinder(0,screwY,350.9,10.1,58.2));
for(let i=0;i<6;i++){
  const t=(30+i*60)*Math.PI/180;
  nut=cut(nut,cylinder(23.5*Math.cos(t),screwY+23.5*Math.sin(t),350.9,2.75,10.2));
}
add('V5_11_Nut',nut,screwId,'HIWIN','D36/D58 flange10, length58, 6xD5.5 PCD47',0,true,'Included in screw-set line; working flange/grease port pending');
let top=box(-35,screwY-32,1265,70,60,30);
top=cut(top,cylinder(0,screwY,1264.9,7.6,30.2));
add('V5_14_Bearing_BK15',top,'BK15','Supplier TBD','70x60x30 nominal; D15 bore; Ø12 coupling journal separate',1,false,'Envelope; mounting and axial thrust support open');
let bottom=box(-35,screwY-32,36,70,60,22);
bottom=cut(bottom,cylinder(0,screwY,35.9,7.6,22.2));
add('V5_14_Bearing_BF15',bottom,'BF15','Supplier TBD','70x60x22 nominal; 6002ZZ; trial Z36-58',1,false,'Trial above flange to clear nominal Z20-42 solid overlap');
let bracket=fuse(cylinder(0,screwY,361,29,5),box(-15,-142,361,30,13,5));
bracket=fuse(bracket,box(-32,-142,361,64,3,47));
bracket=cut(bracket,cylinder(0,screwY,360.9,18.1,5.2));
for(let i=0;i<6;i++){
  const t=(30+i*60)*Math.PI/180;
  bracket=cut(bracket,cylinder(23.5*Math.cos(t),screwY+23.5*Math.sin(t),360.9,2.1,5.2));
}
add('V5_17_Nut_Bracket',bracket,'V5-17 Q355B',steel,'5-mm axial seat with six PCD47 pilots and 3-mm front bridge',1,true,'Routing relief, fastener length and structural sizing pending');
let motor=box(-40,screwY-40,1400,80,80,148.3);
motor=fuse(motor,cylinder(0,screwY,1365,9.5,35));
add('V5_19_Servo_Motor',motor,'ECM-B3M-C20807SS1','Delta','750W brake candidate, 80 square, 148.3 nominal, D19x35 shaft',1,false,'OEM dimensional release pending');
let coupling=cylinder(0,screwY,1335,20,50);
coupling=cut(coupling,cylinder(0,screwY,1334.9,6.05,22.1));
coupling=cut(coupling,cylinder(0,screwY,1364.9,9.55,20.2));
add('V5_24_Coupling',coupling,'TBD D40 L50 bores 19/12','Supplier TBD','Disc coupling nominal; key/hub selection open',1,false,'Requires manufacturer grip length/axial gap drawing');
let motorSeat=box(-50,screwY-50,1390,100,100,10);
motorSeat=cut(motorSeat,cylinder(0,screwY,1389.9,13,10.2));
motorSeat=cut(motorSeat,cylinder(0,screwY,1396.5,35,3.6));
for(let i=0;i<4;i++){
  const angle=(45+90*i)*Math.PI/180;
  motorSeat=cut(motorSeat,cylinder(45*Math.cos(angle),screwY+45*Math.sin(angle),1389.9,3.3,10.2));
}
for(const x of [-50,38]) motorSeat=fuse(motorSeat,box(x,-148,1320,12,80,70));
add('V5_18_Motor_Mount',motorSeat,'V5-18 Q355B',steel,'Z1320-1400, trial D70 pilot/D90 PCD mount',1,false,'Confirm dimensions against corrected motor flange');
for(const side of [-1,1]){
  const x=55*side;
  let brake=box(x-22,-142,357.5,44,26.5,55);
  brake=cut(brake,box(x-10.05,-129.55,357.4,20.1,18,55.2));
  add('V5_20_Fall_Arrestor_'+(side<0?'Left':'Right'),brake,'MKS2001A + PM20-6','Zimmer','44x55 trial with 3.5-mm rail-seat stand-off assumption',1,true,'Assumed clearance, not verified vendor geometry; static-only candidate');
}
for(const [index,z] of [58,1245].entries()){
  for(const side of [-1,1]){
    add('V5_21_Poly_Buffer_'+(index?'Upper':'Lower')+'_'+(side<0?'Left':'Right'),
      cylinder(side*24,screwY,z,10,20),'GELSMR20','MISUMI','D20x20 nominal placeholder only',1,false,'Selected historical item discontinued / interface unverified');
  }
}
let face=box(-83,-182,280,166,20,200);
const stdPCD=[[-47.631397,-27.5],[-47.631397,27.5],[47.631397,-27.5],[47.631397,27.5],[0,55]];
for(const [x,z] of stdPCD) face=cut(face,cylinder(x,-182.1,380+z,2.1,15.1,'y'));
for(const x of [-55,55]) face=cut(face,cylinder(x,-182.1,370,2.5,7.1,'y'));
for(const x of [-68,68]) for(const z of [310,380,450]) face=cut(face,cylinder(x,-182.1,z,2.5,14.1,'y'));
add('V5_12_Torso_Interface',face,'V5-12 7075-T6',al,'166x20x200; XI1305 PCD110 pilot and 6xM6 shell provision',1,true,'Locator, clocking and plug clearance subject to STEP audit');

fs.writeFileSync(path.join(root,'Audit','BRep_Inventory_V5.json'),JSON.stringify(inventory,null,2)+'\n');
const audit=[];
for(const lift of [0,300,600]){
  const placed=components.map(item=>{
    if(!item.moving||!lift) return item;
    return {...item,shape:kernel.translate(item.shape,0,0,lift),
      bounds:item.bounds.map((value,i)=>value+(i%3===2?lift:0))};
  });
  const hits=[];
  for(let i=0;i<placed.length;i++){
    for(let j=i+1;j<placed.length;j++){
      const a=placed[i],b=placed[j];
      if(![0,1,2].every(k=>Math.min(a.bounds[k+3],b.bounds[k+3])-Math.max(a.bounds[k],b.bounds[k])>.001)) continue;
      const common=kernel.common(a.shape,b.shape);
      try{
        if(common.isNull()&&kernel.hasError()) throw Error(kernel.lastError());
        const volume=common.isNull()?0:Math.abs(common.volume());
        if(volume>0.01)hits.push({a:a.id,b:b.id,volume});
      }finally{common.delete();}
    }
  }
  audit.push({positionMm:lift,scope:'Modeled mechanical envelope parts only',hits});
  if(lift) for(const item of placed) if(item.moving) item.shape.delete();
}
fs.writeFileSync(path.join(root,'Audit','BRep_Envelope_Clashes_V5.json'),JSON.stringify(audit,null,2)+'\n');
const columnPartCount=inventory.length;
const rearInterface=box(-83,-200,280,166,18,200);
let mount=rearInterface;
for(const x of [-68,68]) for(const z of [310,380,450]) mount=cut(mount,cylinder(x,-200.1,z,3.3,18.2,'y'));
add('V5_22_Torso_Tray',mount,'V5-22 7075-T6',al,'166x18x200; dual mode mounting tray',1,true,'Prototype; reinforcement and fasteners pending');
let shelf=box(-282,-408,420,564,208,22);
for(const x of [-210,210]){
  for(const [dx,dy] of [[-47.631397,-27.5],[-47.631397,27.5],[47.631397,-27.5],[47.631397,27.5],[0,-55]])
    shelf=cut(shelf,cylinder(x+dx,-303+dy,419.9,2.1,22.2));
  for(const dx of [-55,55]) shelf=cut(shelf,cylinder(x+dx,-293,419.9,2.5,7.2));
}
add('V5_23_Torso_Shoulder_Shelf',shelf,'V5-23 7075-T6',al,'Shoulder spacing 420; two XI1305 patterns',1,true,'Prototype; shoulder load path and bracket strength open');
const outerShell=box(-140,-390,442,280,190,370);
let shell=cut(outerShell,box(-134,-384,448,268,190,358));
for(const x of [-141,80]) shell=cut(shell,box(x,-391,455,61,192,358));
add('V5_25_Torso_Cover',shell,'V5-25 DEMO','Custom PA12 concept','Non-load-bearing prototype shell',1,true,'Prototype; mounting fasteners and cover material pending');
fs.writeFileSync(path.join(root,'Audit','BRep_Inventory_V5.json'),JSON.stringify(inventory,null,2)+'\n');
for(const item of components) item.shape.delete();
console.log(JSON.stringify({parts:inventory.length,columnPartCount,checks:audit.map(x=>({position:x.positionMm,interferences:x.hits.length}))}));
