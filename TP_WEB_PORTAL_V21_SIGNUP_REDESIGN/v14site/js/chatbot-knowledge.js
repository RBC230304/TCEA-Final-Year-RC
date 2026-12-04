window.ChatKnowledge = (()=>{
 const normalize = s => String(s||'').toLowerCase().replace(/[^\p{L}\p{N}]+/gu,' ').trim();
 function match(q,rows){const n=normalize(q); if(!n)return null; let best=null,score=0;
 for(const r of rows){if(!r.enabled)continue; const main=normalize(r.question); let v=n===main?10000:0;
 for(const raw of String(r.keywords||'').split(/[,\n]/)){const k=normalize(raw);if(k && (' '+n+' ').includes(' '+k+' '))v=Math.max(v,100+k.length);}
 if(v>score){score=v;best=r;}} return best;}
 async function published(){const {data,error}=await sb.from('chatbot_knowledge').select('id,question,keywords,answer,enabled').eq('enabled',true).order('id');if(error)throw error;return data||[];}
 return {match,published};
})();
