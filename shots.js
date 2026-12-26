const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:390,height:844},deviceScaleFactor:2});
const s=n=>p.screenshot({path:`${process.env.OUT}/${n}.png`});
p.on('console',m=>console.log('console',m.text()));
const api=(path,body,t)=>fetch('http://localhost:3000/api'+path,{method:'POST',headers:{'Content-Type':'application/json',...(t&&{Authorization:'Bearer '+t})},body:JSON.stringify(body)}).then(r=>r.json());
await p.goto('http://localhost:5000');await p.waitForTimeout(9000);await s('1-list');

const l=await fetch('http://localhost:3000/api/items').then(r=>r.json());
await p.mouse.click(180,300);await p.waitForTimeout(2500);await s('2-item');
const m=await api('/login',{email:'meera@example.com',password:'demo-pass-123'});
const id=l[1].id;const r=await api(`/items/${id}/bids`,{amount:l[1].nextBid},m.token);console.log('meera bid on',l[1].title,r.currentPrice??r);
await p.waitForTimeout(1500);await s('3-live');
await p.mouse.click(317,254);await p.waitForTimeout(1500);
await p.mouse.click(195,104);await p.keyboard.type('ravi@example.com');await p.mouse.click(195,176);await p.keyboard.type('demo-pass-123');await s('4-login');
await p.keyboard.press('Enter');await p.waitForTimeout(3000);await s('5-bid');
await p.mouse.click(28,28);await p.waitForTimeout(1500);await p.mouse.click(310,28);await p.waitForTimeout(2000);await s('6-mybids');
await b.close()})().catch(e=>{console.error(e);process.exit(1)});
