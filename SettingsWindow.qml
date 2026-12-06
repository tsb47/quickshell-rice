import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Wayland
import "popups"
import "SettingsIndex.js" as SettingsIndex
import "."

PanelWindow {
    id:root
    property var ui
    property var settings
    property var bar
    property var stats
    property var draft:settings.data
    property string page:ui.settingsPage
    property string search:""
    readonly property bool dirty:false
    readonly property string helper:Quickshell.env("RICE_STAGE_HELPER")||"/home/tom/.local/bin/rice-stage"
    visible:ui.settingsOpen;screen:Quickshell.screens.find(s=>s.name===ui.screen)||bar.screen
    anchors{top:true;bottom:true;left:true;right:true}
    exclusionMode:ExclusionMode.Ignore;color:"transparent"
    WlrLayershell.layer:WlrLayer.Overlay
    WlrLayershell.namespace:"rice-settings"
    WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive
    onPageChanged:ui.settingsPage=page
    function setValue(key,value){settings.change(key,value);}
    function requestClose(){settings.flush();ui.settingsOpen=false;return true;}
    function revert(){settings.undo();}
    function apply(){settings.flush();}
    function stage(tab){ui.stageTab=tab;ui.settingsOpen=false;ui.toggleStage();}
    Component.onCompleted:{ui.settingsEditor=root;scope.forceActiveFocus();}
    Component.onDestruction:if(ui.settingsEditor===root)ui.settingsEditor=null
    Rectangle{anchors.fill:parent;color:Theme.scrim;MouseArea{anchors.fill:parent;onClicked:root.requestClose()}}
    FocusScope {
        id:scope;anchors.fill:parent;focus:true
        Keys.onEscapePressed:root.requestClose()
        Keys.onPressed:event=>{if((event.modifiers&Qt.ControlModifier)&&(event.key===Qt.Key_Return||event.key===Qt.Key_Enter)){root.apply();event.accepted=true;}}
        Rectangle {
            width:Math.min(980,parent.width-48);height:Math.min(720,parent.height-64);anchors.centerIn:parent
            radius:Math.min(Theme.radius,12);color:Theme.card;border.width:1;border.color:Theme.hairlineStrong
            MouseArea{anchors.fill:parent}
            ColumnLayout {
                anchors.fill:parent;anchors.margins:22;spacing:16
                RowLayout {
                    Layout.fillWidth:true
                    DialogHeader{Layout.fillWidth:true;symbol:"settings";title:"Settings";meta:"Super+,"}
                    ActionButton{text:"Commands";tooltip:"Desktop command palette · Super+Shift+Space";onClicked:{root.requestClose();Quickshell.execDetached(["/home/tom/.local/bin/rice-command-palette"]);}}
                    ActionButton{symbol:"close";tooltip:"Close · Escape";onClicked:root.requestClose()}
                }
                RowLayout {
                    Layout.fillWidth:true;Layout.fillHeight:true;spacing:20
                    ColumnLayout {
                        Layout.preferredWidth:174;Layout.fillHeight:true;spacing:8
                        Field{Layout.fillWidth:true;placeholderText:"Find settings…";Accessible.name:"Search settings";onTextChanged:root.search=text}
                        ListView {
                            id: navigation
                            Layout.fillWidth:true;Layout.fillHeight:true
                            clip:true;spacing:5;boundsBehavior:Flickable.StopAtBounds
                            model:SettingsIndex.search(root.search)
                            Controls.ScrollBar.vertical:Controls.ScrollBar{}
                            delegate:BarButton{required property var modelData;required property int index;width:ListView.view.width-10;implicitHeight:38;text:modelData.label;tooltip:modelData.label;active:root.page===modelData.id;onActiveFocusChanged:if(activeFocus)navigation.positionViewAtIndex(index,ListView.Contain);onClicked:{if(modelData.design)root.stage(modelData.id.slice(7));else root.page=modelData.id;}}
                        }
                    }
                    Loader {
                        Layout.fillWidth:true;Layout.fillHeight:true
                        sourceComponent:root.page==="health"?healthPage:root.page==="agenda"?agendaPage:root.page==="notifications"?notificationPage:root.page==="sound"?soundPage:root.page==="dictation"?dictationPage:root.page==="network"?networkPage:root.page==="bluetooth"?bluetoothPage:root.page==="power"?powerPage:root.page==="display"?displayPage:root.page==="about"?aboutPage:root.page==="lock"?lockPage:root.page==="agents"?agentsPage:root.page==="terminal"?terminalPage:root.page==="shortcuts"?shortcutPage:appearancePage
                    }
                }
                Rectangle{Layout.fillWidth:true;height:1;color:Theme.border}
                RowLayout {
                    Layout.fillWidth:true;spacing:10
                    Text{Layout.fillWidth:true;text:root.settings.message;wrapMode:Text.WordWrap;color:root.settings.error?Theme.red:Theme.subtext;font.family:Theme.font;font.pixelSize:12}
                    ActionButton{text:"Undo";enabled:root.settings.canUndo;onClicked:root.revert()}
                    ActionButton{text:"Retry";visible:root.settings.error.length>0;onClicked:root.settings.retry()}
                    ActionButton{text:"Close";primary:true;onClicked:root.requestClose()}
                }
            }
        }
    }
    Component{id:soundPage;AudioPopup{sink:root.bar.sink;source:root.bar.source;ui:root.ui;settings:root.settings}}
    Component{id:notificationPage;NotificationPopup{ui:root.ui}}
    Component{id:dictationPage;DictationPage{ui:root.ui}}
    Component{id:networkPage;NetworkPopup{wifi:root.bar.wifi;wired:root.bar.wired;ui:root.ui}}
    Component{id:bluetoothPage;BluetoothPopup{ui:root.ui}}
    Component{id:powerPage;PowerPopup{ui:root.ui;settings:root.settings}}
    Component{id:aboutPage;SystemPopup{stats:root.stats}}
    Component{id:displayPage;DisplaySettings{}}
    Component{id:healthPage;HealthPage{}}
    Component{id:agendaPage;AgendaPage{ui:root.ui}}
    Component {
        id:appearancePage
        Column {
            spacing:16
            Text{text:"Desktop design";color:Theme.text;font.family:Theme.font;font.pixelSize:20;font.weight:Font.DemiBold}
            SectionLabel{text:"Stage contains the visual settings: wallpaper, windows, bar layout, widgets and animations.";width:parent.width;wrapMode:Text.WordWrap}
            Repeater{model:[{id:"wallpaper",label:"Wallpapers"},{id:"colours",label:"Wallpaper colours"},{id:"look",label:"Window appearance"},{id:"bar",label:"Bar style and layout"},{id:"launcher",label:"Rice Runner"},{id:"styles",label:"Styles and fonts"},{id:"widgets",label:"Desktop widgets"},{id:"drawers",label:"Edge drawers"},{id:"animations",label:"Animations"}];ActionButton{required property var modelData;text:modelData.label;onClicked:root.stage(modelData.id)}}
        }
    }
    Component {
        id:lockPage
        Column {
            spacing:18
            Text{text:"Lock & sleep";color:Theme.text;font.family:Theme.font;font.pixelSize:20;font.weight:Font.DemiBold}
            SectionLabel{text:"Hyprlock · Quiet Glass · follows your desktop theme"}
            SectionLabel{text:"Wallpaper, colours, fonts, corners and clock format follow Stage. The password field stays visible, with keyboard, Caps Lock and battery feedback.";width:parent.width;wrapMode:Text.WordWrap}
            SectionLabel{text:"Automatic locking respects application idle inhibitors. Locking is also requested before sleep.";width:parent.width;wrapMode:Text.WordWrap}
            SettingSlider{width:parent.width;label:"Turn screen off after";value:root.draft.dpms_minutes;from:0;to:120;unit:"min";onChanged:value=>root.setValue("dpms_minutes",value)}
            SettingSlider{width:parent.width;label:"Lock after inactivity";value:root.draft.lock_minutes;from:1;to:120;unit:"min";onChanged:value=>root.setValue("lock_minutes",value)}
            SettingSlider{width:parent.width;label:"Sleep after inactivity";value:root.draft.suspend_minutes;from:0;to:240;unit:"min";onChanged:value=>root.setValue("suspend_minutes",value)}
            SectionLabel{text:"Defaults: screen off 5 min, lock 15 min, sleep 30 min. 0 means never. Closing the lid locks instead of sleeping; sleep starts only from inactivity.";width:parent.width;wrapMode:Text.WordWrap}
            ActionButton{text:"Lock now";symbol:"lock";onClicked:Quickshell.execDetached(["/home/tom/.local/bin/rice-lock","lock"])}
        }
    }
    Component {
        id:agentsPage
        Column {
            spacing:16
            Text{text:"Agents";color:Theme.text;font.family:Theme.font;font.pixelSize:20;font.weight:Font.DemiBold}
            SectionLabel{text:"OpenCode is the default coding agent. The bar icon appears once OpenCode has usage and hides again when there is none.";width:parent.width;wrapMode:Text.WordWrap}
            Choice{width:parent.width;value:root.draft.agent_default;choices:[{label:"OpenCode",value:"opencode"}];onChosen:value=>root.setValue("agent_default",value)}
            SettingSlider{width:parent.width;label:"Refresh usage every";value:root.draft.agent_refresh_minutes;from:5;to:60;unit:"min";onChanged:value=>root.setValue("agent_refresh_minutes",value)}
            Field{width:parent.width;text:root.draft.agent_workdir||"$HOME";placeholderText:"Working directory";onEditingFinished:root.setValue("agent_workdir",text.trim()===""?"$HOME":text.trim())}
            SettingToggle{width:parent.width;label:"Show local Ollama models";value:root.draft.agent_show_local_models;onChanged:value=>root.setValue("agent_show_local_models",value)}
            Choice{width:parent.width;visible:root.draft.agent_show_local_models;value:root.draft.agent_local_model;choices:AgentState.localModels.length?AgentState.localModels.map(m=>({label:m.name,value:m.name})):[{label:"No local models",value:""}];onChosen:value=>root.setValue("agent_local_model",value)}
            SectionLabel{width:parent.width;wrapMode:Text.WordWrap;text:AgentState.goRequired?("Provider limits: "+AgentState.limitsStatus+". Local usage is still shown."):(AgentState.limits.length?"Provider limits: live from OpenCode Go.":"Provider limits: not available.")}
            SectionLabel{width:parent.width;wrapMode:Text.WordWrap;text:AgentState.crashes.length>0?("Crash watcher: "+AgentState.crashes.length+" recent crash(es) available in the Agents panel."):"Crash watcher: no recent crashes."}
            SectionLabel{visible:AgentState.providers.length>0;width:parent.width;wrapMode:Text.WordWrap;text:"Providers: "+AgentState.providers.map(p=>p.name+(p.balance&&p.balance.total?" ("+p.balance.currency+" "+p.balance.total+")":"")).join(" · ")}
            Row{spacing:8
                ActionButton{text:"Refresh usage";symbol:"restart";onClicked:AgentState.refreshUsage(true)}
                ActionButton{text:"Open instructions";symbol:"note";onClicked:AgentState.openInstructions()}
            }
            SectionLabel{width:parent.width;wrapMode:Text.WordWrap;text:"Left-click the bar icon for usage, models and crashes. Right-click launches OpenCode; middle-click refreshes."}
        }
    }
    Component {
        id:terminalPage
        Flickable {
            clip:true;contentHeight:terminalBody.implicitHeight;boundsBehavior:Flickable.StopAtBounds
            Controls.ScrollBar.vertical:Controls.ScrollBar{active:true}
            Column {
                id:terminalBody;width:parent.width-14;spacing:16
                Text{text:"Terminal";color:Theme.text;font.family:Theme.font;font.pixelSize:20;font.weight:Font.DemiBold}
                SectionLabel{text:"Super+` toggles one persistent drop-down terminal. Hiding it keeps the shell and jobs running.";width:parent.width;wrapMode:Text.WordWrap}
                Choice{value:root.draft.dropdown_edge;choices:[{label:"Drop from top",value:"top"},{label:"Rise from bottom",value:"bottom"}];onChosen:value=>root.setValue("dropdown_edge",value)}
                SettingSlider{width:parent.width;label:"Drop-down width";value:root.draft.dropdown_width;from:40;to:100;unit:"%";onChanged:value=>root.setValue("dropdown_width",value)}
                SettingSlider{width:parent.width;label:"Drop-down height";value:root.draft.dropdown_height;from:25;to:90;unit:"%";onChanged:value=>root.setValue("dropdown_height",value)}
                SettingSlider{width:parent.width;label:"Drop-down opacity";value:root.draft.dropdown_opacity;from:.5;to:1;step:.01;percent:true;onChanged:value=>root.setValue("dropdown_opacity",value)}
                SectionLabel{width:parent.width;wrapMode:Text.WordWrap;text:"Opacity updates live for terminals opened after this upgrade. An older persistent terminal needs a normal close/reopen once."}
                SettingToggle{width:parent.width;label:"Show system summary in new terminal shells";value:root.draft.fetch_enabled;onChanged:value=>root.setValue("fetch_enabled",value)}
                SettingToggle{width:parent.width;label:"Compact startup summary";value:root.draft.fetch_compact;onChanged:value=>root.setValue("fetch_compact",value)}
                SectionLabel{text:"Fastfetch uses an ASCII logo and local system statistics. Package and font scans are excluded.";width:parent.width;wrapMode:Text.WordWrap}
                ActionButton{text:"Toggle drop-down terminal";symbol:"terminal";onClicked:{root.requestClose();Quickshell.execDetached(["/usr/bin/python3",Quickshell.env("RICE_DROPDOWN_HELPER")||"/home/tom/.local/bin/rice-dropdown"]);}}
            }
        }
    }
    Component {
        id:shortcutPage
        Column {
            spacing:18
            Text{text:"Keyboard shortcuts";color:Theme.text;font.family:Theme.font;font.pixelSize:20;font.weight:Font.DemiBold}
            SectionLabel{text:"Super+K or Super+/ opens searchable help for the desktop, workspaces, Stage, Kitty and tmux.";width:parent.width;wrapMode:Text.WordWrap}
            ActionButton{text:"Open shortcut help";symbol:"help";onClicked:root.ui.toggleHelp()}
        }
    }
}
