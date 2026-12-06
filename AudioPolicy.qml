import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id:root
    property var settings:null
    property var status:({state:"starting",message:"Automatic routing service is starting"})
    property FileView reader:FileView {
        path:(Quickshell.env("XDG_STATE_HOME")||Quickshell.env("HOME")+"/.local/state")+"/rice/audio-routing.json"
        watchChanges:true;blockLoading:true;printErrors:false
        onFileChanged:reload()
        onLoaded:{try{root.status=JSON.parse(text());}catch(e){}}
    }
}
