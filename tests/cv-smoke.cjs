const fs=require('fs'),vm=require('vm'),assert=require('assert');
const drawn=[];const font={widthOfTextAtSize:(s,n)=>s.length*n*.5};
const ctx=vm.createContext({PDFLib:{PDFDocument:{create:async()=>({addPage:()=>({drawText:(s,o)=>{assert(o.y>=0);drawn.push(s)}}),embedFont:async()=>font,save:async()=>new Uint8Array([1])})},StandardFonts:{},rgb:()=>({})}});
ctx.window=ctx;
for(const f of ['cv-fields','cv-bulk'])vm.runInContext(fs.readFileSync('js/'+f+'.js','utf8'),ctx);
(async()=>{await vm.runInContext(`tpoWebCV({title:'Engineer',cv_required_fields:[{key:'address',label:'Address'},{key:'city',label:'City'}]}, {full_name:'Updated Name',cgpa:0,skills:['Python'],profile_extra_fields:{address:'Updated Address'},experience:'long '.repeat(2000)})`,ctx);assert(drawn.includes('Updated Name'));assert(drawn.includes('Updated Address'));assert(drawn.includes('N/A'));assert(drawn.includes('Python'));assert(drawn.some(x=>x.includes('0')));console.log('Mock web CV test passed: fresh values, custom fields, missing values, zero CGPA and pagination');})().catch(e=>{console.error(e);process.exitCode=1});
