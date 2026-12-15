function cvBulkSafeFile(s){return String(s||'').replace(/[^a-z0-9]+/gi,'_').replace(/^_|_$/g,'')||'Student';}
async function tpoWebCV(job,p){
 const {PDFDocument,StandardFonts,rgb}=PDFLib;const pdf=await PDFDocument.create();const font=await pdf.embedFont(StandardFonts.Helvetica),bold=await pdf.embedFont(StandardFonts.HelveticaBold);let page,y;let accent=rgb(.04,.12,.23);
 const clean=v=>String(v??'').replace(/[\u2018\u2019]/g,"'").replace(/[\u201c\u201d]/g,'"').replace(/[^\x20-\x7e\xa0-\xff\n]/g,'?');
 const newPage=()=>{page=pdf.addPage([595,842]);y=790;};newPage();
 const line=(v,size=10,f=font)=>{const text=clean(Array.isArray(v)?v.join(', '):v).trim()||'N/A';let row='';for(const ch of text){if(ch==='\n'||f.widthOfTextAtSize(row+ch,size)>515){if(y<55)newPage();page.drawText(row,{x:40,y,size,font:f,color:f===bold?accent:rgb(.2,.3,.4)});y-=size+5;row='';if(ch==='\n')continue;}row+=ch;}if(row){if(y<55)newPage();page.drawText(row,{x:40,y,size,font:f,color:f===bold?accent:rgb(.2,.3,.4)});y-=size+7;}};
 let cfg;try{cfg=JSON.parse(job.cv_template)}catch{}const style=cfg?.style||String(job.cv_template_type||'').replace('web-','');accent=style==='modern'?rgb(.08,.35,.58):style==='minimal'?rgb(.15,.15,.15):accent;const sections=cfg?.sections||['profile','education','skills','certs','projects','experience','location','job'];const get=k=>findCVFieldValue(p,k);const groups={profile:['Profile',[get('department'),get('roll_no'),get('cgpa')].filter(v=>v!==''&&v!=null).join(' | ')],education:['Education',[get('qualification'),get('department'),get('cgpa')].filter(v=>v!==''&&v!=null).join(' | ')],skills:['Technical skills',get('skills')],certs:['Certifications',get('certifications')],projects:['Projects',get('projects')],experience:['Experience',get('experience')],location:['Preferred location',get('preferred_location')],job:['Job details',[job.title,job.company].filter(Boolean).join(' | ')]};
 line(get('full_name'),22,bold);line([get('email'),get('phone')].filter(Boolean).join(' | '));for(const k of sections){if(!groups[k])continue;if(y<90)newPage();line(groups[k][0],12,bold);line(groups[k][1]);}const standard=new Set(['full_name','email','phone','department','roll_no','cgpa','qualification','skills','certifications','projects','experience','preferred_location','profile_picture']);for(const f of normalizeCVFields(job.cv_required_fields)){if(!standard.has(f.key)){line(f.label,12,bold);line(get(f.key));}}return pdf.save({useObjectStreams:false});
}

const CVBulk=(()=>{
 let busy=false;
 async function download(jobId,report=()=>{},companyId=null){
 if(busy)throw Error('A CV download is already running.');busy=true;
 try{
 report('Collecting shortlisted students…');
 let query=sb.from('jobs').select('*').eq('id',jobId);if(companyId)query=query.eq('company_id',companyId);
 const {data:j,error:je}=await query.single();if(je||!j)throw Error(je?.message||'Job not found');
 const ids=new Set();for(let offset=0;;offset+=200){const {data,error}=await sb.from('applications').select('id,student_id').eq('job_id',jobId).eq('status','Shortlisted').order('id').range(offset,offset+199);if(error)throw Error(error.message);for(const a of data||[])ids.add(a.student_id);if((data||[]).length<200)break;}
 if(!ids.size)throw Error('No shortlisted students for this job.');
 const all=[...ids],profiles=new Map();for(let i=0;i<all.length;i+=100){const {data,error}=await sb.from('profiles').select('*').in('id',all.slice(i,i+100));if(error)throw Error(error.message);for(const p of data||[])profiles.set(p.id,p);}
 const zip=new JSZip(),failures=[];let count=0,done=0;
 for(const id of all){const p=profiles.get(id);try{if(!p)throw Error('Profile unavailable or access denied');const bytes=j.cv_template_url?await SmartCV.generate(j,p):await tpoWebCV(j,p);const verified=await PDFLib.PDFDocument.load(bytes);if(!verified.getPageCount())throw Error("Generated PDF has no pages");zip.file(`${cvBulkSafeFile(p.full_name)}_${cvBulkSafeFile(p.roll_no||'NoRoll')}_${cvBulkSafeFile(id)}.pdf`,bytes);count++;}catch(e){failures.push(`${id}: ${e.message}`);}report(`Processed ${++done}/${all.length} · ${count} generated · ${failures.length} failed`);}
 if(!count)throw Error('No CVs generated. '+failures.join(' | '));if(failures.length)zip.file('generation_errors.txt',failures.join('\n'));
 report('Compressing CVs…');const blob=await zip.generateAsync({type:'blob'});save(blob,`${cvBulkSafeFile(j.company)}_${cvBulkSafeFile(j.title)}_Shortlisted_CVs.zip`);report(`${count}/${all.length} CVs packaged. ${failures.length?failures.length+' failed; see generation_errors.txt.':'All generated successfully.'}`);
 }finally{busy=false;}}
 function save(blob,name){const url=URL.createObjectURL(blob),a=document.createElement('a');a.href=url;a.download=name;document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(url),30000);}
 return {download,save};
})();
