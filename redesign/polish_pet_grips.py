from pathlib import Path
root=Path(__file__).parent
p=root/'pet-support.js'
s=p.read_text()
s=s.replace("this.addProp('water',this.parts['hand-right'],184,250);", "this.addProp('water',this.parts['hand-right'],184,264);")
s=s.replace("this.addProp('cookie',this.parts['hand-right'],198,246);", "this.addProp('cookie',this.parts['hand-right'],195,266);")
s=s.replace("this.svg.dataset.supportState='idle';", "this.rootOrder=[...this.parts.root.children];\n      this.svg.dataset.supportState='idle';")
s=s.replace("this.action=action;this.elapsed=0;this.svg.dataset.supportState=action;", "this.action=action;this.elapsed=0;this.svg.dataset.supportState=action;\n      for(const child of this.rootOrder)this.parts.root.append(child);\n      if(['water','checkin','stretch','feed'].includes(action))this.parts.root.append(this.parts['arm-right']);\n      if(['water','checkin','stretch'].includes(action))this.parts.root.append(this.parts['arm-left']);")
s=s.replace("const props=[];", "const props=[];const breathHalo=this.svg.closest('.support-stage')?.querySelector('.support-breath-halo');if(breathHalo&&a!=='breathe')breathHalo.style.opacity=0;")
s=s.replace("p.armR=35*reach;p.armL=-43*reach;", "p.armR=20*reach;p.armL=-55*reach;")
s=s.replace('p.armL=-140*stretch*settle;p.armR=140*stretch*settle;', 'p.armL=125*stretch*settle;p.armR=-125*stretch*settle;')
s=s.replace('translate(184 250) rotate(${v.propR})','translate(184 264) rotate(${v.propR})')
s=s.replace("this.props[name]={group,position,alpha,x,y};", "if(name==='pencil')position.setAttribute('transform','translate(204 256) rotate(-80) scale(.65)');this.props[name]={group,position,alpha,x,y};")
p.write_text(s)
p=root/'verify_pet_support.py'
s=p.read_text()
s=s.replace("page.wait_for_timeout(1000)\n    assert page.locator('[data-support-next]').inner_text()=='Open hydration log'", "page.wait_for_timeout(10500)\n    assert page.locator('.support-stage svg').get_attribute('data-support-state')=='water'\n    assert page.locator('[data-support-next]').inner_text()=='Open hydration log'")
s=s.replace("report['passed'].append('8 distinct articulated actions rendered; root SVG has no CSS bob animation')", "assert page.locator('[data-support-prop=\"cookie\"]').count()==1\n    report['passed'].append('8 distinct articulated actions rendered; root SVG has no CSS bob animation')")
p.write_text(s)
print('Foreground grips, pencil contact, outward stretch and halo reset polished.')
