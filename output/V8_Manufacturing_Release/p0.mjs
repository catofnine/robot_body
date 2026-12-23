import fs from 'node:fs';
import createKernel from '../../vendor_step/_tmp_torso/package/dist/wasm/occtjs.js';
const root='_staging';
const kernel=await createKernel({wasmBinary:fs.readFileSync('../../vendor_step/_tmp_torso/package/dist/wasm/occtjs.wasm')});
function read(id){
  const b=fs.readFileSync(root+'/STEP/'+id+'.step'),p=kernel._malloc(b.length);
  try{kernel.HEAPU8.set(b,p);const s=kernel.readStep(p,b.length,'mm');if(s.isNull()||(!id.includes("XI1305")&&!s.isValid()))throw Error(id+' invalid');return s;}
  finally{kernel._free(p);}
}
const logs=[]
for(const z of [0,380,820]){
 const plate=z?'V8_25_Front_Tie_Plate_'+z:'V8_13_Unified_Flange_RevA'
 const s=read(plate),radius=z?7.5:10,depth=z?9:13,pass=z?4.5:6.75,axis=z?[0,1,0]:[0,0,-1];
 const coords=z?[-135,-90,-45,45,90,135].flatMap(x=>[23,117].map(t=>[x,-96,z+t])):[...[-205,-128,-43,43,128,205].map(x=>[x,-140,36]),...[-90,-58,-22,22,58,90].map(x=>[x,142,36])];
 for(const center of coords){
 let seat=kernel.makeCylinder(radius,16-depth,...axis,...center.map((c,i)=>c+axis[i]*depth))
 let check=kernel.common(s,seat)
 if(check.isNull()||kernel.hasError())throw Error(plate)
 let full=Math.PI*(radius**2-pass**2)*(16-depth)
 let missing=full-check.volume()
 logs.push({plate,center,depth,radius,remaining:16-depth,full,missing})
 check.delete();seat.delete()
 }
 s.delete()
}
fs.writeFileSync('Audit/P0_Seats.json',JSON.stringify(logs,null,2))
console.log(logs.length,Math.max(...logs.map(x=>Math.abs(x.missing))))
