import QtQuick
import CinemaLove

// Botón de menú «tres puntos verticales» de las tarjetas. Único componente para todas: misma posición (arriba a la izquierda,
// la derecha queda para el indicador de «visto»), mismo tamaño y puntos dibujados (centrado exacto, sin depender de la tipografía).
// Uso: MoreButton { shown: card.hovered; onRequested: (x, y) => … }  — x, y: coordenadas de ventana donde abrir el menú.
Rectangle {
    id: btn
    property bool shown: false               // la tarjeta indica cuándo mostrarlo (cursor encima o con foco)
    readonly property bool hovered: area.containsMouse
    readonly property bool menuOpen: MenuState.owner === btn && MenuState.openCount > 0   // su menú está abierto: no se oculta
    signal requested(real x, real y)

    anchors { left: parent.left; top: parent.top; margins: 8 }
    width: 30; height: 30; radius: 15
    visible: shown || hovered || menuOpen
    color: hovered || menuOpen ? "#E6000000" : "#99000000"

    Column {
        anchors.centerIn: parent; spacing: 3
        Repeater { model: 3; delegate: Rectangle { width: 4; height: 4; radius: 2; color: "white" } }
    }
    // MouseArea (no TapHandler): consume el clic para que no llegue también a la tarjeta de debajo.
    MouseArea {
        id: area
        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: { MenuState.owner = btn; const p = btn.mapToItem(null, 0, btn.height + 4); btn.requested(p.x, p.y) }
    }
    Accessible.role: Accessible.Button; Accessible.name: "Más opciones"
}
