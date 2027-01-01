// An offline comparison of actual, unmodified game measurements.
const fs = require('node:fs'), path=require('node:path'), assert=require('node:assert/strict');
const sharp = require('sharp');
const r=path.resolve(__dirname,'..'), t=path.join(r,'Test'), dest=path.join(r,'Preview');
const read=f=>fs.readFileSync(f,'utf8');
const frames={SLUG:'rifle',SHOT:'m4_shot',DART:'crossbow',STUN:'dp_stun',PLASMA:'m4_plasma',ACID:'m4_acid',LASER:'ak_laser'};
async function run(){
 fs.mkdirSync(dest,{recursive:true});
 const matrix=JSON.parse(read(path.join(t,'matrix.json')));
 const images={};
 for(const [type,tag] of Object.entries(frames)){
   const size=Object.keys(matrix).filter(s=>s.includes('-REC-'+type+'|')).length;
   assert.equal(size,504);
   const name=path.join(t,'Crossroads-'+tag+'.png');
   const jpeg=await sharp(name).resize(1440).jpeg({quality:89,mozjpeg:true}).toBuffer();
   images[type]='data:image/jpeg;base64,'+jpeg.toString('base64');
 }
 assert.equal(Object.keys(matrix).length,3528);
 for(const k in matrix){
   const spec=matrix[k];
   assert.equal(spec.length,13);
   assert.equal(spec[12].length,100);
   assert.equal(spec[12].at(-1),0);
   assert.ok(Math.abs(Math.max(...spec[12])/1000-spec[2])<.001);
   assert.ok(spec[3]>0);
   if(spec[5]===1)assert.ok(spec[7]>=spec[6]&&spec[8]==='semi');
   assert.equal(!!k.split('|').at(-1),spec[5]>1);
   matrix[k]=spec.map(n=>typeof n=='number'?Number(n.toFixed(7)):n);
 }
 const page=read(path.join(__dirname,'balance.html')).replace('__MEASUREMENTS__',JSON.stringify(matrix)).replace('__FRAMES__',JSON.stringify(images));
 assert.ok(page.includes('Сравнение сборок') && !page.includes('__MEASUREMENTS__') && page.endsWith('\n'));
 fs.writeFileSync(path.join(dest,'Balance.html'),page);
 console.log('Offline report',page.length,'bytes');
 for(const [orig,out] of Object.entries({'03-saved':'Workbench','02-weld':'Welding','00-missing':'Missing-grip','01-chamber':'Chamber','04-chamber-idle':'Chamber-ready','05-single-reload':'Chamber-reload','06-reloaded':'Chamber-loaded','07-new-gear':'Compare','08-upgraded':'Equipped','09-stock-done':'Paint','10-retry':'Retry','Crossroads-dp_stun':'Crossroads'})){
    fs.copyFileSync(path.join(t,orig+'.png'),path.join(dest,out+'.png'));
 }
}
run().catch(e=>{console.error(e);process.exitCode=1;});
