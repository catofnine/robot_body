import fs from 'node:fs';
import createKernel from '../../../vendor_step/_tmp_torso/package/dist/wasm/occtjs.js';
const kernel=await createKernel({wasmBinary:fs.readFileSync('vendor_step/_tmp_torso/package/dist/wasm/occtjs.wasm')});
const input=fs.readFileSync('output/solidworks_fixed_column_V5/Audit/XI1305_vendor.step.download');
const p=kernel._malloc(input.length);
kernel.HEAPU8.set(input,p);
const raw=kernel.readStepDocument(p,input.length,'mm');
kernel._free(p);
const tree=JSON.parse(raw);
fs.writeFileSync('output/solidworks_fixed_column_V5/Audit/XI1305_STEP_tree.json',JSON.stringify(tree,null,2));
const n=kernel.documentShapeCount();
console.log('shape count',n,JSON.stringify(tree).slice(0,3000));
const bounds=(s)=>{const a=s.bounds(); return typeof a.get==='function'?Array.from({length:a.size()},(_,i)=>a.get(i)):Array.from(a);};
for(let i=0;i<n;i++){
 const shape=kernel.getDocumentShape(i);
 console.log(i,bounds(shape));
 const d=JSON.parse(kernel.describe(shape));
 const faces=d.faces.filter(f=>f.surface==='cylinder'&&(Math.abs(f.radius-2.75)<0.02||Math.abs(f.radius-63)<0.03||Math.abs(f.radius-2.5)<0.01));
 if(faces.length) console.log(JSON.stringify(faces.map(f=>({radius:f.radius,axis:f.axis,axisPoint:f.axisPoint,area:f.area}))).slice(0,3500));
}
