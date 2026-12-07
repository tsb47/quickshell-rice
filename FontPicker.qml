import QtQuick
import QtQuick.Controls as Controls
import "."

Item {
    id: root

    property var fonts: []
    property var commonFonts: []
    property bool showAll: false
    property string value: ""
    signal chosen(string font)

    implicitWidth: 360
    implicitHeight: 40
    property bool open: false
    property bool filtering: false
    property int highlighted: 0
    readonly property string query: root.filtering ? field.text.trim() : ""
    readonly property bool exact: root.fonts.indexOf(root.query) >= 0
    readonly property var matches: {
        const q = root.query.toLowerCase();
        const source = q.length ? root.fonts : (root.showAll ? root.fonts : root.commonFonts);
        const list = q.length ? source.filter(name => name.toLowerCase().indexOf(q) >= 0) : source;
        return list.slice(0, 80);
    }
    readonly property bool custom: root.query.length > 0 && !root.exact

    function accept(text) {
        const name = String(text || "").trim();
        if (!name)
            return;
        field.text = name;
        root.open = false;
        root.filtering = false;
        root.chosen(name);
        field.focus = false;
    }
    function acceptCurrent() {
        if (root.exact) {
            root.accept(root.query);
            return;
        }
        if (root.matches.length)
            root.accept(root.matches[Math.max(0, Math.min(root.highlighted, root.matches.length - 1))]);
        else
            root.accept(root.query);
    }
    function openList() {
        root.open = true;
        root.filtering = false;
        root.highlighted = 0;
        field.forceActiveFocus();
    }
    onValueChanged: if (!field.activeFocus) {
        field.text = root.value;
        root.filtering = false;
    }
    Component.onCompleted: field.text = root.value

    Rectangle {
        anchors.fill: parent
        radius: Theme.smallRadius
        color: field.activeFocus ? Theme.controlActive : fieldHover.hovered ? Theme.controlHover : Theme.control
        border.width: 1
        border.color: field.activeFocus ? Theme.accent : Theme.hairline
    }
    TextInput {
        id: field
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 34
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        selectByMouse: true
        color: Theme.text
        font.family: root.value || Theme.font
        font.pixelSize: Theme.typeLabel
        onTextEdited: {
            root.open = true;
            root.filtering = true;
            root.highlighted = 0;
        }
        onAccepted: root.acceptCurrent()
        Keys.onDownPressed: {
            if (!root.open)
                root.openList();
            else
                root.highlighted = Math.min(root.matches.length - 1, root.highlighted + 1);
        }
        Keys.onUpPressed: root.highlighted = Math.max(0, root.highlighted - 1)
        Keys.onEscapePressed: {
            root.open = false;
            root.filtering = false;
            field.text = root.value;
            field.focus = false;
        }
        Accessible.name: "Font name"
    }
    Text {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        text: "▾"
        color: Theme.subtext
        font.family: Theme.font
        font.pixelSize: Theme.typeCompact
    }
    HoverHandler {
        id: fieldHover
    }
    MouseArea {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 34
        cursorShape: Qt.PointingHandCursor
        onClicked: root.open ? root.open = false : root.openList()
    }

    Controls.Popup {
        id: popup
        parent: root
        x: 0
        y: root.height + 6
        width: root.width
        padding: 6
        visible: root.open
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
        onClosed: root.open = false
        background: Rectangle {
            radius: Theme.smallRadius
            color: Theme.surfaceFill(0.98)
            border.width: 1
            border.color: Theme.ink(0.14)
        }
        contentItem: Column {
            spacing: 2
            Controls.ItemDelegate {
                visible: root.custom
                width: parent.width
                height: visible ? 36 : 0
                contentItem: Text {
                    text: "Use “" + root.query + "”"
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: Theme.typeBody
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: Math.max(2, Theme.smallRadius - 2)
                    color: parent.highlighted ? Theme.accentFill(0.16) : "transparent"
                }
                onClicked: root.accept(root.query)
            }
            ListView {
                id: list
                width: parent.width
                implicitHeight: Math.min(360, contentHeight)
                clip: true
                model: root.matches
                currentIndex: root.highlighted
                boundsBehavior: Flickable.StopAtBounds
                Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {}
                delegate: Controls.ItemDelegate {
                    id: item
                    required property int index
                    required property string modelData
                    width: ListView.view ? ListView.view.width : root.width
                    height: 38
                    highlighted: index === root.highlighted
                    contentItem: Row {
                        spacing: 10
                        Text {
                            text: item.modelData
                            color: item.highlighted ? Theme.accent : Theme.text
                            font.family: item.modelData
                            font.pixelSize: Theme.typeLarge
                            elide: Text.ElideRight
                            width: Math.max(0, parent.width - sample.width - parent.spacing)
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            id: sample
                            text: "Aa 123"
                            color: Theme.faint
                            font.family: item.modelData
                            font.pixelSize: Theme.typeBody
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    background: Rectangle {
                        radius: Math.max(2, Theme.smallRadius - 2)
                        color: item.highlighted ? Theme.accentFill(0.16) : "transparent"
                    }
                    onClicked: root.accept(item.modelData)
                }
            }
        }
    }
}
