import fs from 'node:fs';
import createKernel from '../../vendor_step/_tmp_torso/package/dist/wasm/occtjs.js';
const root='_staging';
const kernel=await createKernel({wasmBinary:fs.readFileSync('../../vendor_step/_tmp_torso/package/dist/wasm/occtjs.wasm')});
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
function arm(s){
 const r=kernel.rotate(s,1,0,0,Math.PI);
 try{return kernel.translate(r,24.44023436,-164.34236825532,364.08885454);}
 finally{r.delete();}
}
const vendor=read('V8_XI1305_Single');
const placed=arm(vendor);
vendor.delete();
const results=[];
try {
  for(const [x,offset] of [[-47.631397,-27.5],[-47.631397,27.5],[47.631397,-27.5],[47.631397,27.5],[0,55]]){
    for(const diameter of [4.7,5.4,6,8,10]){
      const tool=kernel.makeCylinder(diameter/2,60,0,-1,0,x,-182.005,380+offset);
      const overlap=kernel.common(placed,tool);
      try{
        if(overlap.isNull()&&kernel.hasError())throw Error(kernel.lastError());
        const obstructionMm3=overlap.isNull()?0:Math.abs(overlap.volume());
        results.push({xMm:x,zMm:380+offset,diameterMm:diameter,straightApproachMm:60,obstructionMm3,pass:obstructionMm3<0.001});
      } finally {overlap.delete();tool.delete();}
    }
  }
} finally {placed.delete();}
const report={scope:'Xi1305 as supplied, fixed joint pose; simple axial access cylinders, no hex-key swing, cable, connector or actual tool envelope; equivalent under the two column rigid transforms',results};
fs.writeFileSync(root+'/Audit/XI1305_Axial_Access_V8.json',JSON.stringify(report,null,2)+'\n');
console.log(JSON.stringify(results));
