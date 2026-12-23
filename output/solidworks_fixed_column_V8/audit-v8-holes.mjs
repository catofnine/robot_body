import fs from 'node:fs';
import createKernel from '../../vendor_step/_tmp_torso/package/dist/wasm/occtjs.js';
const root='output/solidworks_fixed_column_V8';
const kernel=await createKernel({wasmBinary:fs.readFileSync('vendor_step/_tmp_torso/package/dist/wasm/occtjs.wasm')});
function read(id){
  const b=fs.readFileSync(root+'/STEP/'+id+'.step'),p=kernel._malloc(b.length);
  try{kernel.HEAPU8.set(b,p);const s=kernel.readStep(p,b.length,'mm');if(s.isNull()||(!id.includes("XI1305")&&!s.isValid()))throw Error(id+' invalid');return s;}
  finally{kernel._free(p);}
}
function bounds(s){
 const b=s.bounds();
 if(typeof b.get!=='function')return Array.from(b);
 try{return Array.from({length:b.size()},(_,i)=>b.get(i));}finally{b.delete();}
}
const rows=[];
const parts=new Map();
function test(id,tag,x,y,z,rad,len,axis){
 if(!parts.has(id))parts.set(id,read(id));
 const tool=kernel.makeCylinder(rad,len,...axis,x,y,z);
 const hit=kernel.common(parts.get(id),tool);
 let mm3=0;
 try{
  if(hit.isNull()&&kernel.hasError())throw Error(kernel.lastError());
  mm3=hit.isNull()?0:Math.abs(hit.volume());
 }finally{hit.delete();tool.delete();}
 rows.push({id,tag,xyz:[x,y,z],axis,radius:rad,length:len,mm3,pass:mm3<.0001});
}
for(const [xs,y] of [[[-205,-128,-43,43,128,205],-140],[[-90,-58,-22,22,58,90],142]]){
 for(const x of xs){
  test("V8_01_Unified_Base","M12 pilot",x,y,4.02,5.05,15.96,[0,0,1]);
  test("V8_13_Unified_Flange_RevA","D13.5 through bore",x,y,20.01,6.7,15.98,[0,0,1]);
 }
}
for(const x of [-100,100])for(const y of [-109,109]){
 test("V8_01_Unified_Base","D10 H7 pilot",x,y,8,4.95,11.97,[0,0,1]);
 test("V8_13_Unified_Flange_RevA","D10 H7 through bore",x,y,20.01,4.95,15.98,[0,0,1]);
}
for(const x of [-120,-40,40,120])for(const y of [-55,55]){
 const side=x<0?-1:1;
 test("V8_27_Top_Bridge_Plate","D9 through bore",x,y,1320.01,4.45,19.98,[0,0,1]);
 test("V8_02_Column_"+(side<0?"L":"R"),"M8 pilot",side*y,-side*(x-side*80),1308.01,3.35,11.98,[0,0,1]);
}
for(const x of [-72,72])for(const z of [300,340,420,460]){
 test("V8_06_Carrier","M8 pilot",x,-161.99,z,3.35,15.96,[0,1,0]);
 test("V8_12_Torso_Interface","D9 through bore",x,-181.99,z,4.45,19.98,[0,1,0]);
}
for(const [x,z] of [[-47.631397,-27.5],[-47.631397,27.5],[47.631397,-27.5],[47.631397,27.5],[0,55]]){
 test("V8_12_Torso_Interface","XI1305 M5 pilot",x,-181.99,380+z,2.05,11.96,[0,1,0]);
}
for(const sign of [-1,1]){
 const id="V8_32_Root_Motor_Mount_"+(sign<0?"L":"R");
 for(const d of [-54,54])for(const y of [109,158])for(const shift of [-3,0,3]){
  test(id,"Motor foot travel slot",sign*188+d,y+shift,20.01,4.45,7.98,[0,0,1]);
 }
}
fs.writeFileSync(root+"/Audit/Hole_Witnesses_V8.json",JSON.stringify(rows,null,2)+"\n");
for(const s of parts.values())s.delete();
const fail=rows.filter(r=>!r.pass);
console.log(JSON.stringify({checks:rows.length,fail}));
if(fail.length)process.exitCode=1;

