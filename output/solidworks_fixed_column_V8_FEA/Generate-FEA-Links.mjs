import fs from 'node:fs';
import createKernel from '../../vendor_step/_tmp_torso/package/dist/wasm/occtjs.js';
const root='output/solidworks_fixed_column_V8_FEA';
const k=await createKernel({wasmBinary:fs.readFileSync('vendor_step/_tmp_torso/package/dist/wasm/occtjs.wasm')});
function save(id,s){
 if(s.isNull()||!s.isValid()||s.volume()<=0)throw Error(id);
 fs.writeFileSync(root+'/Parts/'+id+'.step',k.writeStep(s,'mm'));
 console.log(id,s.volume());
 s.delete();
}
const annulus=k.makeCylinder(13.6,2,0,0,1,0,0,-2), bore=k.makeCylinder(7,2.2,0,0,1,0,0,-2.1);
save('FEA_Annular_Footprint',k.cut(annulus,bore));annulus.delete();bore.delete();
save('FEA_Rigid_Slide_Link',k.makeBox(30,16,32));
save('FEA_Panel_Link',k.makeBox(16,3.15,45));
