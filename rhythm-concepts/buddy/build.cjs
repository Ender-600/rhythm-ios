const fs=require('node:fs')
const path=require('node:path')
const read=f=>fs.readFileSync(path.resolve(__dirname,f),'utf-8')
const cat=files=>files.map(read).join('\n')
const css=cat(['../full/base.css','../full/d.css','../full/secondary.css','../calendar/calendar.css','../calendar/timeline.css','app.css'])
const shared=cat(['../full/media.js','catalog.js','../full/model.js','../full/d.js','../full/secondary.js','../calendar/assets.js','../calendar/examples.js','../calendar/calendar.js','../calendar/timeline.js','../calendar/interact.js','session.js'])
function build(){
 const output=path.resolve(__dirname,'../../output')
 fs.mkdirSync(path.join(output,'pdf'),{recursive:true})
 const html=read('index.html')
   .replace('/* bundle styles */',()=>css+'\n'+cat(['studio.css','guide.css','book.css']))
   .replace('/* bundle scripts */',()=>shared+'\n'+cat(['guide.js','book.js','studio.js']))
 fs.writeFileSync(path.join(output,'Rhythm-Buddy.html'),html)
}
if(require.main===module)build()
module.exports={shared,css}
