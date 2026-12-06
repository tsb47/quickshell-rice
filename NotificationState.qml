pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id:root
    property int count:0
    property bool dnd:false
    property bool available:false
    property var recent:[]
    readonly property int recentLimit:12
    function quiet(minutes){Quickshell.execDetached(["python3","/home/tom/.local/bin/rice-notifications","quiet",String(minutes)]);}
    function toggle(){Quickshell.execDetached(["python3","/home/tom/.local/bin/rice-notifications","toggle"]);}
    function clear(){
        recent=[];
        Quickshell.execDetached(["rm","-f",(Quickshell.env("XDG_RUNTIME_DIR")||"/tmp")+"/rice/notification-recent.json"]);
        Quickshell.execDetached(["swaync-client","-C"]);
    }
    function remove(id){
        const kept=recent.filter(n=>n.id!==id);
        if(kept.length!==recent.length)recent=kept;
    }
    function ingest(line){
        let value;try{value=JSON.parse(line);}catch(e){return;}
        if(value.event==="remove"){root.remove(value.id);return;}
        if(value.event!=="upsert")return;
        const next=root.recent.filter(n=>n.id!==value.id&&n.id!==value.replacesId);
        next.unshift(value);root.recent=next.slice(0,root.recentLimit);
    }
    Process {
        id:events;running:Quickshell.env("RICE_STAGE_PREVIEW")!=="1"
        command:["/usr/bin/setpriv","--pdeathsig","TERM","--","swaync-client","-s"]
        stdout:SplitParser{onRead:line=>{try{let v=JSON.parse(line);root.count=v.count||0;root.dnd=!!v.dnd;root.available=true;}catch(e){}}}
        onExited:{root.available=false;retry.restart();}
    }
    Process {
        id:feed;running:Quickshell.env("RICE_STAGE_PREVIEW")!=="1"
        command:["/usr/bin/setpriv","--pdeathsig","TERM","--","/usr/bin/python3","/home/tom/.local/bin/rice-notification-feed"]
        stdout:SplitParser{onRead:line=>root.ingest(line)}
        onExited:if(Quickshell.env("RICE_STAGE_PREVIEW")!=="1")feedRetry.restart()
    }
    Timer{id:feedRetry;interval:1500;onTriggered:if(Quickshell.env("RICE_STAGE_PREVIEW")!=="1")feed.running=true}
    Timer{id:retry;interval:10000;onTriggered:if(Quickshell.env("RICE_STAGE_PREVIEW")!=="1")events.running=true}
    Component.onDestruction: { retry.stop(); feedRetry.stop(); events.running = false; feed.running = false; }
}
