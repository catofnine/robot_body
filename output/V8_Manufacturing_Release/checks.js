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
