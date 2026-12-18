const test=require('node:test');
const assert=require('node:assert/strict');
const {randomBytes}=require('node:crypto');
const {estimate,pack,unpack,phoneHandler,pcHandler}=require('./server.cjs');
const Meals=require('../KhanaTally/Meals.js');
const meal=(t,h=9)=>JSON.parse(Meals.evaluate(t,h));
test('Apple and two slices of bread',()=>{
 for (const text of ['add a apple and 2 breads','an apple and two slices of bread','I had 1 apple, 2 slices of bread.','एक सेब और २ ब्रेड']){
   const row=meal(text);assert.equal(row.kcal,265);assert.equal(row.meal,'Breakfast');
 }
});
test('Indian dishes and katoris',()=>{
 assert.equal(meal('do roti aur ek katori dal').kcal,260);
 assert.equal(meal('2 idlis and chai').kcal,225);
 assert.equal(meal('2 masala dosas and a cup of sambar').kcal,510);
 assert.equal(meal('one cup of dal').kcal,200);
 assert.equal(meal('half a cup of poha').kcal,135);
 assert.equal(meal('one chicken curry').label,'0.75 cups of chicken curry');
 assert.equal(meal('two rotis, dal, and sabzi').kcal,410);
});
test('No partial logs for unclear or unsupported meals',()=>{
 for(const t of ['','two breaks','one apple and two breaks','an apple and xyz','0 idlis','-2 eggs','two cups apple','100g rice','roti and','I ate yesterday','an apple at 8 am'])assert.ok(meal(t).error,t);
});
test('All local time boundaries',()=>{
 assert.deepEqual([0,4,5,11,12,15,16,18,19,22,23].map(Meals.group),
 ['Snack','Snack','Breakfast','Breakfast','Lunch','Lunch','Snack','Snack','Dinner','Dinner','Snack']);
});
test('Structured Responses call for one transcript, no server storage',async()=>{
 const t='one paneer roll';
 const result=await estimate(t,'fake',async(url,opts)=>{
  assert.equal(url,'https://api.openai.com/v1/responses');
  const body=JSON.parse(opts.body);
  assert.equal(body.input,t);assert.equal(body.store,false);
  assert.equal(body.text.format.strict,true);assert.equal(body.text.format.type,'json_schema');
  return mock({clear:true,items:[{name:t,kcal:370}]});
 });
 assert.deepEqual(result.items,[{name:t,kcal:370,unit:'portion'}]);
});
function mock(obj){return {ok:true,json:async()=>({status:'completed',output:[{type:'message',content:[{type:'output_text',text:JSON.stringify(obj)}]}]})}}
test('Bad, refused, unavailable and incomplete replies',async()=>{
 for (const obj of [{clear:false,items:[]},{clear:true,items:[{name:'x',kcal:-1}]},{clear:true,items:[{name:'x',kcal:1.5}]}])assert.equal((await estimate('test','fake',async()=>mock(obj))).error,'unclear');
 for(const response of [{ok:false},{ok:true,json:async()=>({status:'incomplete'})}])assert.equal((await estimate('test','fake',async()=>response)).error,'offline');
 assert.equal((await estimate('test','fake',async()=>{throw Error()})).error,'offline');
 assert.equal((await estimate('test',null)).error,'offline');
});
function request(handler,url,bytes,headers){
 const req=Object.assign(require('node:stream').Readable.from([bytes]),{url,headers,method:'POST'});
 return new Promise(resolve=>{
  const res={status:200,setHeader(){},writeHead(n){this.status=n},end(data){resolve({data,status:this.status})}};
  handler(req,res);
 });
}
test('Authenticated phone round trip, tampering and replay rejection',async()=>{
 const key=randomBytes(32),headers={'content-type':'application/octet-stream'};
 let calls=0;
 const handler=phoneHandler(key,async text=>{calls++;return {items:[{name:text,kcal:80}]}});
 const data=pack({id:'test',text:'roti',time:Date.now()/1000},key,'meal');
 const send=b=>request(handler,'/estimate',b,headers);
 const res=await send(data);
 assert.equal(res.status,200);assert.equal(unpack(res.data,key,'reply').items[0].kcal,80);
 assert.throws(()=>unpack(res.data,key,'meal'));
 assert.equal((await send(data)).status,400);
 data[13]^=1;assert.equal((await send(data)).status,400);
 assert.equal((await send(pack({id:'stale',text:'egg',time:1},key,'meal'))).status,400);
 assert.equal(calls,1);
});
test('No browser cross-origin API requests',async()=>{
 const headers={'content-type':'application/json',host:'127.0.0.1:43126',origin:'https://invalid.example'};
 const send=()=>request(pcHandler(''),'/estimate',Buffer.from('{"text":"test"}'),headers);
 assert.equal((await send()).status,400);
 headers.origin='http://127.0.0.1:43126';assert.equal(JSON.parse((await send()).data).error,'offline');
});
test('Windows preview saves two entries, speaks the total and restores after refresh',async()=>{
 const source=require('node:fs').readFileSync(require.resolve('../preview.html'),'utf8').split('<script>')[1].split('</script>')[0];
 const storage=new Map(), spoken=[];
 function page(){
  const nodes={};
  const node=()=>({append(){},setAttribute(){},replaceChildren(){},style:{},value:''});
  const el=id=>nodes[id]??=node();
  const speech={cancel(){},speak(s){spoken.push(s.text)}};
  const context={Meals,document:{getElementById:el,createElement:node,querySelectorAll(){return []}},
    crypto:require('node:crypto'),location:{protocol:'file:'},setInterval(){},
    window:{speechSynthesis:speech,addEventListener(){}},speechSynthesis:speech,
    SpeechSynthesisUtterance:class{constructor(text){this.text=text}},
    localStorage:{getItem:k=>storage.get(k),setItem:(k,v)=>storage.set(k,v)}};
  require('node:vm').runInNewContext(source,context);
  return {el,async enter(text){el('words').value=text;await context.submit()}};
 }
 const p=page();
 await p.enter('add an apple and two slices of bread');
 assert.equal(p.el('total').textContent,'265');
 await p.enter('2 rotis and a katori of dal');
 await p.enter('What is my calorie total for today?');
 assert.match(spoken.at(-1),/525 calories/);
 const restored=page();
 assert.equal(restored.el('total').textContent,'525');
 assert.match(restored.el('count').textContent,/2 entries/);
});
