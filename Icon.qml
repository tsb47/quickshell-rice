import QtQuick
import "."

Image {
    id: root
    property string name: ""
    property color color: Theme.text
    property real level:1
    width: 18
    height: 18
    sourceSize.width: Math.round(width * Screen.devicePixelRatio)
    sourceSize.height: Math.round(height * Screen.devicePixelRatio)
    fillMode: Image.PreserveAspectFit
    readonly property var paths: ({
        settings: '<path d="M4 7h16M4 17h16"/><circle cx="9" cy="7" r="3"/><circle cx="15" cy="17" r="3"/>',
        terminal: '<rect x="2" y="3" width="20" height="18" rx="2"/><path d="m6 8 4 4-4 4M13 16h5"/>',
        help: '<circle cx="12" cy="12" r="9"/><path d="M9 9a3 3 0 0 1 6 0c0 2-3 2-3 5M12 17h.01"/>',
        system: '<rect x="5" y="5" width="14" height="14" rx="2"/><path d="M9 1v4M15 1v4M9 19v4M15 19v4M1 9h4M1 15h4M19 9h4M19 15h4"/>',
        media: '<path d="m9 4 12-2v15M9 4v15M9 8l12-2"/><ellipse cx="6" cy="19" rx="3" ry="2"/><ellipse cx="18" cy="17" rx="3" ry="2"/>',
        play: '<path d="m7 4 12 8-12 8z"/>',
        pause: '<path d="M8 5v14M16 5v14"/>',
        note: '<path d="M4 3h16v13l-5 5H4zM15 21v-5h5M8 8h8M8 12h8"/>',
        workspaces: '<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/>',
        title: '<rect x="2" y="4" width="20" height="16" rx="2"/><path d="M2 9h20"/>',
        clock: '<circle cx="12" cy="12" r="9"/><path d="M12 6v6l4 2"/>',
        audio: '<path d="M11 5 6 9H3v6h3l5 4z"/>'+(level>.01?'<path d="M15 8a6 6 0 0 1 0 8"/>':'')+(level>.5?'<path d="M18 5a10 10 0 0 1 0 14"/>':''),
        headphones: '<path d="M4 13v-2a8 8 0 0 1 16 0v2"/><rect x="3" y="11" width="4" height="9" rx="2"/><rect x="17" y="11" width="4" height="9" rx="2"/>',
        ethernet: '<rect x="3" y="5" width="18" height="13" rx="2"/><path d="M7 9v4M10 9v4M14 9v4M17 9v4M9 18v3h6v-3"/>',
        offline: '<path d="M3 3l18 18M2 8a16 16 0 0 1 20 0M8.5 16a5.5 5.5 0 0 1 7 0"/><circle cx="12" cy="20" r="1"/>',
        muted: '<path d="M11 5 6 9H3v6h3l5 4zM16 9l6 6M22 9l-6 6"/>',
        mic: '<rect x="9" y="2" width="6" height="13" rx="3"/><path d="M5 10v2a7 7 0 0 0 14 0v-2M12 19v3M8 22h8"/>',
        network: '<path d="M2 8a16 16 0 0 1 20 0M5 12a11 11 0 0 1 14 0M8.5 16a5.5 5.5 0 0 1 7 0"/><circle cx="12" cy="20" r="1"/>',
        bluetooth: '<path d="m7 7 10 10-5 5V2l5 5L7 17"/>',
        "bluetooth-off": '<path d="M3 3l18 18M12 2l5 5-3 3M12 15v7l5-5M7 17l3-3"/>',
        "bluetooth-connected": '<path d="m7 7 10 10-5 5V2l5 5L7 17M3 10v4M21 10v4"/>',
        keyboard:'<rect x="2" y="5" width="20" height="14" rx="2"/><path d="M5 9h1m3 0h1m3 0h1m3 0h1M5 12h1m3 0h1m3 0h1m3 0h1M7 16h10"/>',
        mouse:'<rect x="6" y="2" width="12" height="20" rx="6"/><path d="M12 2v7M6 10h12"/>',
        phone:'<rect x="6" y="2" width="12" height="20" rx="2"/><path d="M10 18h4"/>',
        "wifi-low":'<path d="M8.5 16a5.5 5.5 0 0 1 7 0"/><circle cx="12" cy="20" r="1"/>',
        "wifi-medium":'<path d="M5 12a11 11 0 0 1 14 0M8.5 16a5.5 5.5 0 0 1 7 0"/><circle cx="12" cy="20" r="1"/>',
        battery: '<rect x="2" y="6" width="17" height="12" rx="2"/><path d="M22 10v4"/><rect x="5" y="9" width="'+Math.max(0,Math.min(11,level*11))+'" height="6" fill="currentColor" stroke="none"/>',
        charging: '<rect x="2" y="6" width="17" height="12" rx="2"/><path d="M22 10v4m-11-5-3 4h5l-3 4"/>',
        stage: '<path d="M12 3a9 9 0 1 0 0 18h1a2 2 0 0 0 1.4-3.4 1.5 1.5 0 0 1 1.1-2.6H18a3 3 0 0 0 3-3 9 9 0 0 0-9-9Z"/><circle cx="7.5" cy="10" r=".7"/><circle cx="11" cy="7" r=".7"/><circle cx="16" cy="8.5" r=".7"/>',
        agent: '<path d="M12 2v3M12 19v3M2 12h3M19 12h3"/><rect x="6" y="6" width="12" height="12" rx="4"/><circle cx="9.5" cy="11" r="1"/><circle cx="14.5" cy="11" r="1"/><path d="M9 15h6"/>',
        power: '<path d="M12 2v10M6 5a9 9 0 1 0 12 0"/>',
        notifications: '<path d="M18 8a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9M9 21h6"/>',
        "notifications-off": '<path d="M3 3l18 18M9 21h6M6 8c0 7-3 7-3 9h14M10 2a6 6 0 0 1 8 6v3"/>',
        check: '<path d="m5 12 4 4L19 6"/>',
        close: '<path d="m6 6 12 12M18 6 6 18"/>',
        left: '<path d="m15 5-7 7 7 7"/>',
        right: '<path d="m9 5 7 7-7 7"/>',
        up: '<path d="m5 15 7-7 7 7"/>',
        down: '<path d="m5 9 7 7 7-7"/>',
        more: '<circle cx="5" cy="12" r="1"/><circle cx="12" cy="12" r="1"/><circle cx="19" cy="12" r="1"/>',
        search: '<circle cx="10" cy="10" r="7"/><path d="m15 15 6 6"/>',
        lock: '<rect x="5" y="10" width="14" height="11" rx="2"/><path d="M8 10V6a4 4 0 0 1 8 0v4"/>',
        sleep: '<path d="M20 14A9 9 0 0 1 10 4a9 9 0 1 0 10 10Z"/>',
        restart: '<path d="M20 7a9 9 0 1 0 1 9M20 2v6h-6"/>',
        logout: '<path d="M9 3H3v18h6M10 12h12m-5-5 5 5-5 5"/>',
        calendar: '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M7 3v4M17 3v4M3 11h18"/>',
        screen: '<rect x="2" y="3" width="20" height="14" rx="2"/><path d="M12 17v4M7 21h10"/>',
        folder: '<path d="M3 5h6l2 3h10v12H3z"/>',
        eye: '<path d="M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12Z"/><circle cx="12" cy="12" r="3"/>'
    })
    source: name && paths[name] ? "data:image/svg+xml;utf8," + encodeURIComponent(
        '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" color="'+color.toString()+'" fill="none" stroke="' + color.toString() + '" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">' + paths[name] + '</svg>') : ""
    Text{anchors.centerIn:parent;visible:root.name.length>0&&root.status===Image.Error;text:root.name==="close"?"×":"•";color:root.color;font.pixelSize:root.height}
}
