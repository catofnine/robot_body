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
function side(s,d){
 const r=kernel.rotate(s,0,0,1,d*Math.PI/2);
 try{return kernel.translate(r,d*80,0,0);}finally{r.delete();}
}
const base=[];
for(const row of (fs.readFileSync(root+'/Audit/Reuse.tsv','utf8').trim()+'\n'+fs.readFileSync(root+'/Audit/New_Local.tsv','utf8').trim()+'\n'+fs.readFileSync(root+'/Audit/Extra_Local.tsv','utf8').trim()).split(/\r?\n/)){
 const [id,,,,,role]=row.split('\t');
 let s=read(id);
 if(role==='SingleArm'){const q=arm(s);s.delete();s=q;}
 for(const d of [-1,1]){
   if((role==="L"&&d>0)||(role==="R"&&d<0))continue;
   const q=side(s,d);base.push({id:id+':'+(d<0?'L':'R'),group:['Fixed','L','R'].includes(role)?'fixed':(d<0?'left':'right'),shape:q,box:bounds(q)});
 }
 s.delete();
}
const north=(fs.readFileSync(root+'/Audit/Shared.tsv','utf8').trim()+'\n'+fs.readFileSync(root+'/Audit/Extra_Global.tsv','utf8').trim()).split(/\r?\n/).map(line=>{
  const [id,,,,,moving]=line.split('\t');return {id,moving:moving==='True'};
});
for(const row of [...north,...JSON.parse(fs.readFileSync(root+'/Audit/New_Parts_OCCT.json','utf8')).filter(row=>row.qty===1&&!row.id.startsWith("V8_02_"))]){
  const q=read(row.id);
  base.push({id:row.id,group:row.id.includes('Lock_Pin')?'pin':row.moving?'panel':'fixed',shape:q,box:bounds(q)});
}
function gap(a,b){return Math.hypot(...[0,1,2].map(k=>Math.max(0,b[k]-a[k+3],a[k]-b[k+3])));}
function sweep(p){
 const q=[...p.box];
 if(p.group==='panel'||p.group==='pin'){q[2]+=650;q[5]+=1150;}
 if(p.group==='left'||p.group==='right')q[5]+=600;
 return q;
}
const pairs={};
for(const [tag,filterA,filterB] of [
 ['motor_carrier',p=>p.id.includes('_06_Carrier'),p=>p.id.includes('_19_Servo_Motor')],
 ['motor_rear_gusset',p=>p.id.includes('_19_Servo_Motor'),p=>p.id.includes('Gusset_Rear')],
 ['arms_gussets',p=>['left','right'].includes(p.group),p=>p.id.includes('Gusset')],
 ['arms_bridge',p=>['left','right'].includes(p.group),p=>p.id.includes('Bridge_Plate')],
 ['panel_motor_coupling',p=>p.group==='panel',p=>p.id.includes('Servo_Motor')||p.id.includes('Coupling')||p.id.includes('Motor_Mount')],
 ['panel_rear_gussets',p=>p.group==='panel',p=>p.id.includes('Gusset_Rear')]
]){
  let best={mm:Infinity};
  for(const a of base.filter(filterA))for(const b of base.filter(filterB)){
   const mm=gap(sweep(a),sweep(b));if(mm<best.mm)best={mm,pair:[a.id,b.id]};
  }
  pairs[tag]=best;
}
const poses=[
 ['V8_Arms_Lowest_Panel_Mid',0,0,900,true],
 ['V8_Arms_Middle_Panel_Mid',300,300,900,true],
 ['V8_Arms_Highest_Panel_Top',600,600,1150,true],
 ['V8_Interactive_Travel',300,300,900,false],
 ['asymmetric_low_high_panel_min',0,600,650,false],
 ['asymmetric_high_low_panel_max',600,0,1150,false]
];
function block(x,y,z,w,d,h){let b=kernel.makeBox(w,d,h),s=kernel.translate(b,x,y,z);b.delete();return s}
const trace=[],space=[];
for(const sign of [-1,1]){
 const tag=sign<0?'L':'R';
 let s=read('V6_15_Outer_Gusset_Side'+tag+'_Final');
 for(const [lo,hi,y,z,d,h] of [[159.95,220.2,31.8,35.8,10.4,59.4],...sign<0?[[159.92,228.2,-38.2,35.9,6.4,29.3],[159.92,220.2,-35.2,64.8,3.4,30.4]]:[],[177.8,198.2,sign>0?31.8:-34.2,94.8,2.4,20.4]]){
 let tool=block(sign<0?-hi:lo,y,z,hi-lo,d,h),q=kernel.cut(s,tool);
 trace.push({tag,before:bounds(s),tool:bounds(tool),after:bounds(q),removed:s.volume()-q.volume()});tool.delete();s.delete();s=q;
 }
 const orig=read('V8_15_Outer_Gusset_Side'+tag),common=kernel.common(s,orig);
 trace.push({tag,symmetricDifferenceMm3:s.volume()+orig.volume()-2*common.volume()});
 for(const shift of [-3,0,3])for(const ext of [35,45]){
 let t=block(sign*188-40,92+shift,213.3,80,80,ext),bb=bounds(t);
 const near=base.filter(p=>p.id!=='V8_19_Servo_Motor_'+tag).map(p=>[p.id,gap(bb,sweep(p)),sweep(p)]).sort((a,b)=>a[1]-b[1]);
 const above=near.filter(([id,g,q])=>q[2]>=213.299&&[0,1].every(k=>q[k]<bb[k+3]&&q[k+3]>bb[k]));
 space.push({tag,shift,ext,near:near.slice(0,3),above});t.delete();
 }
}
fs.writeFileSync('Audit/geometry.json',JSON.stringify({trace,space,instances:base.map(p=>[p.id,p.group,p.box])},null,2))

const audit=[];
for(const [name,l,r,z,pin] of poses){
  const list=base.filter(p=>p.group!=='pin'||pin).map(p=>{
    const dz=({left:l,right:r,panel:z,pin:z})[p.group]??0;
    if(!dz)return p;
    const shape=kernel.translate(p.shape,0,0,dz);
    return {...p,box:bounds(shape),shape,temporary:true};
  });
  const hits=[];
  for(let i=0;i<list.length;i++)for(let j=i+1;j<list.length;j++){
    const a=list[i],b=list[j];
    if(![0,1,2].every(k=>Math.min(a.box[k+3],b.box[k+3])-Math.max(a.box[k],b.box[k])>0.0002))continue;
    const c=kernel.common(a.shape,b.shape);
    try{if(c.isNull()&&kernel.hasError())throw Error(a.id+' '+b.id+' '+kernel.lastError());
      const volume=c.isNull()?0:Math.abs(c.volume());
      if(volume>0.01)hits.push({a:a.id,b:b.id,volumeMm3:volume});
    }finally{c.delete();}
  }
  for(const p of list)if(p.temporary)p.shape.delete();
  const result={instances:list.length,name,l,r,z,pin,interference:hits};audit.push(result);console.log(JSON.stringify(result));
}
const adjustment=[];
for(const shift of [-3,3]){
 const roster=base.filter(p=>p.group==='fixed'&&!/Timing_Belt|Adjusting_Screw/.test(p.id));
 const move=p=>/Root_Motor_Mount|Servo_Motor|Timing_Pulley_Motor/.test(p.id);
 const fixed=roster.filter(p=>!move(p)),moving=roster.filter(move);
 const hits=[];
 for(const p of moving){
  const shape=kernel.translate(p.shape,0,shift,0);const bb=bounds(shape);
  try{
   for(const q of fixed){
    if(![0,1,2].every(k=>Math.min(bb[k+3],q.box[k+3])-Math.max(bb[k],q.box[k])>.0002))continue;
    const result=kernel.common(shape,q.shape);
    try{
     const volume=result.isNull()?0:Math.abs(result.volume());
     if(volume>.01)hits.push({pair:[p.id,q.id],volumeMm3:volume});
    }finally{result.delete();}
   }
  }finally{shape.delete();}
 }
 adjustment.push({shiftMm:shift,scope:"Seat, motor body and drive pulley vs fixed solids; belt and screw follow-up excluded",hits});
}
fs.writeFileSync(root+'/Audit/OCCT_V8_Check.json',JSON.stringify({thresholdMm3:.01,continuousSweptBoundingBoxLowerBounds:pairs,adjustment,audit},null,2)+'\n');
for(const p of base)p.shape.delete();




