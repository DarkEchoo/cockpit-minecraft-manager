'use strict';
/* Portable Admin AIO: scoped to one selected managed Minecraft server.
 * No server-specific defaults, no guessed UUID punishment history.
 */
(() => {
 const $ = id => document.getElementById(id);
 if (!$('admin-aio-panel') || !$('server')) return;
 let loadedServer = null;
 let rankSnapshot = null;
 let exportRows = [];
 let jarPreflight = null;
 let working = false;
 const show = (id, value) => { $(id).textContent = typeof value === 'string' ? value : JSON.stringify(value, null, 2); };
 const selected = () => $('server').value;
 const requireServer = () => {
   const server = selected();
   if (!server) throw Error('Select a Minecraft server in Overview first.');
   if (server === 'neoforge') throw Error('Admin AIO requires a managed server, not legacy NeoForge.');
   return server;
 };
 async function call(op, server, ...args) {
   const output = await cockpit.spawn(['/usr/local/libexec/cockpit-minecraft-admin-aio',op,server,...args],
                                     {superuser:'require',err:'message'});
   let record;
   try { record=JSON.parse(output); } catch { throw Error('Unexpected admin helper output'); }
   if (!record.ok) throw Error(record.error || 'Administration operation failed');
   return record.data;
 }
 async function run(target, task) {
   if (working) return;
   working = true;
   show(target, 'Working…');
   try { show(target, await task()); }
   catch (error) { show(target, 'Error: ' + String(error.message || error)); }
   finally { working = false; }
 }
 function reset() {
   loadedServer = null; rankSnapshot = null; exportRows = [];
   jarPreflight = null;
   $('aio-jar-update').disabled=true; $('aio-jar-rollback').disabled=true;
   $('aio-jar-rollback-select').disabled=true;
   $('aio-jar-rollback-select').replaceChildren(new Option('Run preflight first',''));
   show('aio-jar-output','Select a stopped Paper or Purpur server, then run preflight.');
   $('aio-history-export').disabled = true;
   $('aio-rank-save').disabled = true; $('aio-tab-order').disabled = true;
   $('aio-tab-save').disabled = true; $('aio-tab-order').value = '';
   show('aio-status', 'Select a server in Overview, then load its configuration.');
   show('aio-network','Public IP not requested.');
   show('aio-ranks', 'Load server first. Ranks are never copied from another server.');
   show('aio-profiles','No player search yet.');
   show('aio-nova-events','No NovaAC events loaded.');
   show('aio-plugin-results','No plugin report loaded.');
   show('aio-release-result','No update checks run.');
 }
 $('server').addEventListener('change', reset);
 $('aio-refresh').addEventListener('click', async () => {
   const server = requireServer();
   loadedServer=null; rankSnapshot=null;
   $('aio-rank-save').disabled=true; $('aio-tab-save').disabled=true;
   await run('aio-status', async () => {
     const record=await call('overview',server);
     if (server !== selected()) return 'Selection changed; reload.';
     loadedServer=server;
     rankSnapshot=record.ranks;
     const ranks=record.ranks || {};
     show('aio-ranks', {
       groups:ranks.groups || [], tab_order:ranks.tab_order || [],
       notes:ranks.notes || [],
       note:'Ranks and TAB ordering belong to this server only.'
     });
     $('aio-rank-save').disabled=!ranks.luckperms_available;
     $('aio-tab-order').disabled=!ranks.tab_available;
     $('aio-tab-save').disabled=!ranks.tab_available;
     $('aio-tab-order').value=(ranks.tab_order || []).join(',');
     return record;
   });
 });
 const requireLoaded = () => {
   const server=requireServer();
   if (server !== loadedServer) throw Error('Load the selected server first.');
   return server;
 };
 $('aio-public-ip').addEventListener('click',async()=>{
   await run('aio-network',async()=>call('public-ip',requireServer()));
 });
 $('aio-player-search').addEventListener('click',async()=>{
   const server=requireServer();
   await run('aio-profiles',async()=>{
     const q=$('aio-player-query').value.trim();
     const data=await call('profiles',server,q);
     if (server!==selected()) return 'Server changed; results discarded.';
     exportRows=data.audit?.entries||[];
     $('aio-history-export').disabled=!exportRows.length;
     return data;
   });
 });
 $('aio-history-export').addEventListener('click',()=>{
   if (!exportRows.length) return;
   const columns=['timestamp_utc','server','action','player','status','detail','uuid'];
   const csv = [columns.join(','), ...exportRows.map(row => columns.map(k => {
     const val=String(row[k]??'');
     const safe=/^[=+\-@\t\r]/.test(val) ? "'"+val : val;
     return '"'+safe.replace(/"/g,'""')+'"';
   }).join(','))].join('\r\n');
   const blob = new Blob([csv], {type:'text/csv;charset=utf-8'});
   const url=URL.createObjectURL(blob);
   const a=document.createElement('a');a.href=url;a.download='cockpit-moderation-'+selected()+'.csv';
   a.click();setTimeout(()=>URL.revokeObjectURL(url),3000);
 });
 $('aio-mod-submit').addEventListener('click',async()=>{
   const server=requireLoaded();
   const op=$('aio-mod-op').value, name=$('aio-mod-player').value.trim(),
         duration=$('aio-mod-duration').value.trim(),reason=$('aio-mod-reason').value.trim();
   if(!/^[A-Za-z0-9_]{3,16}$/.test(name)) {show('aio-mod-result','Enter an exact Minecraft username.');return;}
   if(!confirm('Send '+op+' for '+name+' on '+server+'?\nReason: '+(reason||'(none)')+
     '\nDuration: '+(duration||'(none)')+'\n\nThis may affect a live player.')) return;
   await run('aio-mod-result',()=>call('moderate',server,op,name,duration,reason));
 });
 $('aio-rank-save').addEventListener('click',async()=>{
   const server=requireLoaded();
   if(!rankSnapshot?.luckperms_available) return;
   const mode=$('aio-rank-action').value,subject=$('aio-rank-subject').value.trim(),
         value=$('aio-rank-value').value.trim();
   if(!confirm('Change '+mode+' on '+server+'?\nSubject: '+subject+'\nValue: '+value+
     '\n\nCheck player permissions and inheritance after saving.'))return;
   await run('aio-ranks',async()=>{
     const result=await call('rank',server,mode,subject,value);
     return {result,notice:'RCON acknowledgement is not proof LuckPerms applied the change. Refresh ranks to verify.'};
   });
 });
 $('aio-tab-save').addEventListener('click',async()=>{
   const server=requireLoaded();
   if(!rankSnapshot?.tab_available)return;
   const order=$('aio-tab-order').value.trim();
   if(!confirm('Replace TAB sorting order for '+server+' only?\n'+order+'\n\nA backup will be created.'))return;
   await run('aio-ranks',async()=>{
     const result=await call('tab-save',server,order);
     rankSnapshot=null;loadedServer=null;
     $('aio-rank-save').disabled=true;$('aio-tab-save').disabled=true;
     return {result,notice:'Load rank configuration again before making further changes.'};
   });
 });
 $('aio-nova-load').addEventListener('click',()=>run('aio-nova-events',()=>{
   return call('novaac',requireServer());
 }));
 $('aio-plugin-load').addEventListener('click',()=>run('aio-plugin-results',()=>{
   return call('plugins',requireServer());
 }));
 $('aio-release-load').addEventListener('click',()=>run('aio-release-result',()=>{
   return call('updates',requireServer());
 }));
 $('aio-jar-preflight').addEventListener('click',async()=>{
   const server=requireServer();
   jarPreflight=null;
   $('aio-jar-update').disabled=true;
   $('aio-jar-rollback').disabled=true;
   await run('aio-jar-output',async()=>{
     const data=await call('jar-preflight',server);
     if(selected()!==server)return 'Selected server changed; run preflight again.';
     jarPreflight=data;
     $('aio-jar-update').disabled=!data.ready;
     const select=$('aio-jar-rollback-select');
     select.replaceChildren(new Option('Select previous JAR',''));
     for(const item of data.history||[]){
       const option=new Option(item.time+' | '+item.sha256.slice(0,12),item.id);
       select.append(option);
     }
     select.disabled=!data.ready || !(data.history||[]).length;
     return data;
   });
 });
 $('aio-jar-rollback-select').addEventListener('change',()=>{
   $('aio-jar-rollback').disabled=!jarPreflight?.ready || !$('aio-jar-rollback-select').value ||
      jarPreflight.server!==selected();
 });
 $('aio-jar-update').addEventListener('click',async()=>{
   const server=requireServer();
   if(!jarPreflight?.ready||jarPreflight.server!==server)throw Error('Run preflight first.');
   const expected=jarPreflight.server_jar_sha256,version=jarPreflight.minecraft_version;
   if(!confirm('Update '+server+' to the latest official '+jarPreflight.type+' build for Minecraft '+version+'?\n\nA fresh full Restic snapshot is required. Server must remain stopped. World rollback is NOT included.'))return;
   jarPreflight=null;$('aio-jar-update').disabled=true;$('aio-jar-rollback').disabled=true;
   await run('aio-jar-output',async()=>{
     const data=await call('jar-update',server,expected);
     return {result:data,next:'Run preflight again; start and test server manually.'};
   });
 });
 $('aio-jar-rollback').addEventListener('click',async()=>{
   const server=requireServer();
   if(!jarPreflight?.ready||jarPreflight.server!==server)throw Error('Run preflight first.');
   const previous=$('aio-jar-rollback-select').value;
   if(!previous)return;
   const expected=jarPreflight.server_jar_sha256;
   if(!confirm('Restore a previous JAR for '+server+'?\n\nThis does NOT restore worlds or plugins. A new Restic snapshot is mandatory.'))return;
   jarPreflight=null;$('aio-jar-update').disabled=true;$('aio-jar-rollback').disabled=true;
   await run('aio-jar-output',()=>call('jar-rollback',server,previous,expected));
 });
 reset();
})();
