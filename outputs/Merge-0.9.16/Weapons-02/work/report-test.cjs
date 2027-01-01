const {chromium}=require('playwright'), path=require('node:path'), assert=require('node:assert/strict');
const {pathToFileURL}=require('node:url');
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true});
 const issues=[];
 try{
 const page=await browser.newPage({viewport:{width:1440,height:1010},locale:'ru-RU',offline:true});
 page.on('pageerror',err=>issues.push(err.message));
 page.on('request',req=>{if(!req.url().startsWith('file:')&&!req.url().startsWith('data:'))issues.push('external')});
 await page.goto(pathToFileURL(path.resolve(__dirname,'../Preview/Balance.html')).href);
 assert.deepEqual(issues,[]);
 const text=id=>page.locator('#'+id).innerText({timeout:2000});
 assert.equal(await text('valA'),'5,43°');
 assert.equal(await text('valB'),'3,16°');
 assert.equal(await text('change'),'B −41,9 %');
 for(const [w,h] of [[1440,1010],[1280,720],[1920,1080],[1024,810],[820,1180],[390,844],[360,780],[320,640]]){
   await page.setViewportSize({width:w,height:h});
   await page.waitForFunction(()=>document.querySelector('#frame').naturalWidth>0);
   const layout=await page.evaluate(()=>[document.body.scrollWidth,document.body.scrollHeight,Array.from(document.querySelectorAll('button:not(.image),.panel')).filter(x=>x.offsetWidth>0&&x.scrollWidth>x.offsetWidth+1).map(x=>x.innerText.slice(0,40))]);
   console.log(w,h,layout);
   assert.ok(layout[0]<=w+1);
   if([1440,390,1024].includes(w))await page.screenshot({path:path.join(__dirname,'report-'+w+'.png'),fullPage:true});
 }
 await page.setViewportSize({width:1366,height:768});
 for(const type of ['SLUG','SHOT','DART','STUN','PLASMA','ACID','LASER']){
   await page.click('[data-ammo="'+type+'"]');
   await page.waitForFunction(()=>document.querySelector('#frame').naturalWidth>0);
   for(let j=0;j<4;j++){
     await page.locator('#examples button').nth(j).click();
     assert.equal(await page.locator('select.diff').count(),1);
     assert.notEqual(await text('valA'),await text('valB'));
     assert.equal(await page.locator('svg#chart polyline').count(),2);
   }
   await page.selectOption('#B4','');
   assert.ok((await text('metrics')).includes('По одному'));
   await page.click('#copy');
   assert.equal(await text('change'),'Одинаково');
   assert.equal(await page.locator('select.diff').count(),0);
   await page.click('#show');
   assert.ok(await page.locator('dialog').isVisible());
   await page.keyboard.press('Escape');
 }
 const sets=await page.evaluate(()=>{let n=0;
 for(const key in rows){
    const [frame,...items]=key.split('|'),[family,,type]=frame.split('-');
    ammo=type;
    [family,...items].forEach((value,i)=>panels.A[i].value=value);
    if(values('A')!==rows[key])throw Error(key);
    n++;
 }
 return n;});
 assert.equal(sets,3528);
 assert.deepEqual(issues,[]);
 console.log('Report passed',sets,'loadouts',issues.length,'errors');
 }finally{await browser.close()}
})().catch(err=>{console.error(err);process.exitCode=1;});
