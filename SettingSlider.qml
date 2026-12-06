import QtQuick
import QtQuick.Layouts
import "."

Column {
    id: root
    property string label
    property real value
    property real from: 0
    property real to: 100
    property real step: 1
    property string unit: ""
    property bool percent: false
    signal changed(real value)
    spacing: 5
    SectionLabel { text: root.label }
    RowLayout {
        width: parent.width; spacing: 10
        HSlider { Layout.fillWidth:true; value:root.value; from:root.from; to:root.to; stepSize:root.step; label:root.label; onMoved: value => root.changed(Math.round(value/root.step)*root.step) }
        Field {
            Layout.preferredWidth: 68
            Accessible.name: root.label
            font.family: Theme.mono
            horizontalAlignment: TextInput.AlignHCenter
            text: String(Math.round(root.value * (root.percent ? 100 : 1)))
            validator: IntValidator { bottom:Math.round(root.from*(root.percent?100:1)); top:Math.round(root.to*(root.percent?100:1)) }
            onTextEdited: if(acceptableInput) root.changed(Number(text)/(root.percent?100:1))
            onEditingFinished: {
                if (acceptableInput) root.changed(Number(text)/(root.percent?100:1));
                else text=String(Math.round(root.value*(root.percent?100:1)));
            }
        }
        SectionLabel { text:root.percent?"%":root.unit; Layout.preferredWidth:22 }
    }
}
