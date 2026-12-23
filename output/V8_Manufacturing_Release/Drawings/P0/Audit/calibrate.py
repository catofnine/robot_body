from column import *
data=json.loads((A/'features.json').read_text('utf8'))
plans=A/'plans'
plans.mkdir(exist_ok=True)
for n,g in data.items():
 ed=edges_for(n)[0]
 if n in names[1:3]:column(n,g,ed)
 elif n[3:5]=='15':gusset(n,g,ed)
 else:plate(n,g,ed)
 plan=A/(n+'.plan');src=plan.read_text('utf8')
 (plans/plan.name).write_text(src,encoding='utf8')
 if n in [names[0],names[1],names[3],names[-1],names[4]]:
  plan.write_text(src.split('\nT|')[0]+'\nT|40|40|2.3|P0 TEST\nT|40|70|2.4|试验标注\nT|80|70|2.4|DSH / 询价评审\nT|150|70|2.4|DRAFT\nT|160|107|2.4|140\n',encoding='utf8')
 else:plan.replace(plan.with_suffix('.hold'))


