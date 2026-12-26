const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:390,height:844},deviceScaleFactor:2});
const s=n=>p.screenshot({path:`${process.env.OUT}/${n}.png`});
p.on('console',m=>console.log('console',m.text()));
const api=(path,body,t)=>fetch('http://localhost:3000/api'+path,{method:'POST',headers:{'Content-Type':'application/json',...(t&&{Authorization:'Bearer '+t})},body:JSON.stringify(body)}).then(r=>r.json());
await p.goto('http://localhost:5000');await p.waitForTimeout(9000);await s('1-list');
await p.mouse.click(180,290);await p.waitForTimeout(2500);await s('2-item');
// someone else bids while the page is open
const m=await api('/login',{email:'meera@example.com',password:'demo-pass-123'});
const l=await fetch('http://localhost:3000/api/items').then(r=>r.json());
const r=await api(`/items/${l[0].id}/bids`,{amount:l[0].nextBid},m.token);console.log('meera bid',r.currentPrice??r);
await p.waitForTimeout(1500);await s('3-live');
await b.close()})().catch(e=>{console.error(e);process.exit(1)});
