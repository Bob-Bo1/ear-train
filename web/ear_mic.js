let currentMic;
window.earStop=()=>{
 const m=currentMic;
 currentMic=null;
 if(!m)return new Float32Array();
 m.stream?.getTracks().forEach(t=>t.stop());
 m.node?.disconnect();
 m.context?.close();
 return Float32Array.from(m.chunks.flat());
};
window.earStart=async()=>{
 earStop();
 const m=currentMic={chunks:[]};
 const s=await navigator.mediaDevices.getUserMedia({audio:{echoCancellation:false,noiseSuppression:false,autoGainControl:false}});
 if(currentMic!==m){s.getTracks().forEach(t=>t.stop());throw Error("cancelled");}
 m.stream=s;
 const ctx=m.context=new AudioContext({sampleRate:16000});
 const src=ctx.createMediaStreamSource(s);
 const node=m.node=ctx.createScriptProcessor(1024,1,1);
 node.onaudioprocess=e=>{if(currentMic===m&&m.chunks.length<240)m.chunks.push(Array.from(e.inputBuffer.getChannelData(0)));};
 src.connect(node); node.connect(ctx.destination);
 await ctx.resume(); return true;
};
document.addEventListener('visibilitychange',()=>{if(document.hidden)earStop()});
