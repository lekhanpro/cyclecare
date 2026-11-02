from pathlib import Path
root=Path(__file__).parent
p=root/'pet-support.js'
s=p.read_text().replace('svg.dataset.supportAction','svg.dataset.supportState').replace('stage.dataset.supportAction','stage.dataset.supportState')
s=s.replace('p.armR+p.propR+p.rootR','p.armR+p.handR+p.propR+p.rootR')
s=s.replace("if(a!=='idle'&&ACTIONS[a].duration&&t>=ACTIONS[a].duration){this.act('idle');return;}", "if(['feed','cuddle','celebrate'].includes(a)&&ACTIONS[a].duration&&t>=ACTIONS[a].duration){this.act('idle');return;}")
s=s.replace("const label=breathe?(inhaling?'Breathe in':'Breathe out'):a.label;", "const complete=breathe&&this.elapsed>=a.duration;const label=complete?'Breathing pause complete':breathe?(inhaling?'Breathe in':'Breathe out'):a.label;")
s=s.replace("const beat=t%10,amount=beat<4?", "const beat=t>=30?10:t%10,amount=beat<4?")
s=s.replace("p.handR=Math.sin(t*5)*7-8;", "p.handR=(t<10?Math.sin(t*5)*7:0)-8;")
s=s.replace("p.armL=-140*stretch;p.armR=140*stretch;", "const settle=t>8?Math.max(0,1-(t-8)/3):1;p.armL=-140*stretch*settle;p.armR=140*stretch*settle;")
s=s.replace("p.rootY=-7*stretch;p.footLY=7*stretch;p.footRY=7*stretch;p.bodyS=1+stretch*.04;", "p.rootY=-7*stretch*settle;p.footLY=7*stretch*settle;p.footRY=7*stretch*settle;p.bodyS=1+stretch*.04*settle;")
p.write_text(s)
p=root/'pet-support.css'
p.write_text(p.read_text().replace('.support-stage[data-support-action=','.support-stage[data-support-state='))
p=root/'verify_pet_support.py'
s=p.read_text().replace("get_attribute('data-support-action')","get_attribute('data-support-state')").replace('svg.rig-character[data-support-action=', 'svg.rig-character[data-support-state=')
p.write_text(s)
print('Useful context stays available; selection state is separate from control attributes.')
