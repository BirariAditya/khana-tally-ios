// Loopback fixture for the simulator test. Never contacts an external service.
const {phoneHandler,estimate}=require('./server.cjs');
const mock=async (_url,opts)=>{
  const body=JSON.parse(opts.body);
  if(body.input!=='one paneer roll'||!body.text.format.strict) throw Error();
  const text=JSON.stringify({clear:true,items:[{name:"1 paneer roll",kcal:370}]});
  return {ok:true,json:async()=>({status:'completed',output:[{type:'message',content:[{type:'output_text',text}]}]})};
};
require('node:http').createServer(phoneHandler(Buffer.alloc(32,7),t=>estimate(t,'fixture',mock))).listen(43127,'127.0.0.1');
