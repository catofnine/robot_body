import fs from 'node:fs';
import createKernel from '../../vendor_step/_tmp_torso/package/dist/wasm/occtjs.js';
const root='output/solidworks_fixed_column_V5';
const kernel=await createKernel({wasmBinary:fs.readFileSync('vendor_step/_tmp_torso/package/dist/wasm/occtjs.wasm')});
const inventory=JSON.parse(fs.readFileSync(root+'/Audit/BRep_Inventory_V5.json','utf8'));
function read(file){
  const bytes=fs.readFileSync(file);
  const ptr=kernel._malloc(bytes.length);
  try{
    kernel.HEAPU8.set(bytes,ptr);
    const shape=kernel.readStep(ptr,bytes.length,'mm');
    if(shape.isNull()) throw Error(file+' '+kernel.lastError());
    return shape;
  }finally{kernel._free(ptr);}
}
function bound(shape){
  const v=shape.bounds();
  if(typeof v.get!=='function') return Array.from(v);
  try{return Array.from({length:v.size()},(_,i)=>v.get(i));}finally{v.delete();}
}
function overlap(a,b){
  const aa=bound(a),bb=bound(b);
  if(![0,1,2].every(k=>Math.min(aa[k+3],bb[k+3])-Math.max(aa[k],bb[k])>.001)) return 0;
  const c=kernel.common(a,b);
  try{
    if(c.isNull()&&kernel.hasError()) throw Error(kernel.lastError());
    return c.isNull()?0:Math.abs(c.volume());
  }finally{c.delete();}
}
const raw=read(root+'/STEP/V5_XI1305_Single.step');
function placeArm(normal,dx,dy,dz){
  const pivot=[-24.44023436,17.6576317446815,-15.91114546];
  const horizontal=normal==='wall';
  const rotated=horizontal?kernel.rotate(raw,1,0,0,Math.PI):kernel.rotate(raw,0,1,1,Math.PI);
  const datum=horizontal?[pivot[0],-pivot[1],-pivot[2]]:[-pivot[0],pivot[2],pivot[1]];
  try{return kernel.translate(rotated,dx-datum[0],dy-datum[1],dz-datum[2]);}
  finally{rotated.delete();}
}
const mech=[];
for(const row of inventory) mech.push({...row,shape:read(root+'/STEP/'+row.id+'.step')});
const direct=placeArm('wall',0,-182,380);
const left=placeArm('shoulder',-210,-303,442);
const right=placeArm('shoulder',210,-303,442);
const audit=[];
for(const [mode,arms] of [['SingleArm_Mode',[direct]],['DualArm_Torso_Mode',[left,right]]]){
  for(const lift of [0,300,600]){
    const records=[];
    for(const [i,arm] of arms.entries()){
      const absolute=kernel.translate(arm,0,0,lift);
      try{
        for(const part of mech){
          if(mode==='SingleArm_Mode'&&/^V5_(22|23|25)_/.test(part.id)) continue;
          const other=part.moving?kernel.translate(part.shape,0,0,lift):part.shape;
          try{
            const volume=overlap(absolute,other);
            if(volume>0.01) records.push({arm:i+1,component:part.id,volumeMm3:volume});
          }finally{if(part.moving)other.delete();}
        }
      }finally{absolute.delete();}
    }
    if(arms.length===2){
      const volume=overlap(left,right);
      if(volume>0.01) records.push({arm:1,component:'arm 2',volumeMm3:volume});
    }
    const row={mode,liftMm:lift,hits:records};
    audit.push(row);
    console.log(JSON.stringify(row));
  }
}
const minimumXGap=700-(bound(direct)[3]-bound(direct)[0]);
fs.writeFileSync(root+'/Audit/XI1305_Integrated_BRep_Check.json',JSON.stringify({
  scope:'Arm-to-modeled-envelope pairs; fixed source pose',
  twoDirectArmsXSeparationMm:minimumXGap,
  audit
},null,2)+'\n');
for(const s of [raw,direct,left,right,...mech.map(p=>p.shape)]) s.delete();
