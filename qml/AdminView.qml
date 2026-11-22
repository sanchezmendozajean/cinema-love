import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import CinemaLove

// Administración (Fase 4, versión inicial): bibliotecas (alta, escaneo, metadata, baja), tareas en segundo plano y clave de TMDb.
// Todo es UI sobre los endpoints /api/v1/admin/* del backend.
Rectangle {
    id: view
    color: Tokens.bg
    property var api                       // ApiClient
    property string backendState: "detenido"
    property string backendError: ""
    signal changeFolder()                  // el usuario quiere elegir otra carpeta de datos
    signal catalogChanged()                // un trabajo terminó y cambió el catálogo: recargar modelos
    signal toast(string text)

    property string tab: spikeArgs.adminTab || "bibliotecas"
    property var libraries: []
    property var jobs: []
    property var tmdb: ({ configurada: false, mascara: "" })
    property bool anyRunning: false

    readonly property bool ready: view.backendState === "listo"

    // --- datos ---
    function call(method, path, body, cb) { api.request(method, "/api/v1/admin" + path, body === undefined ? null : body, cb) }
    function loadLibraries() { call("GET", "/bibliotecas", undefined, (st, d) => { if (st === 200) libraries = d }) }
    function loadTmdb() { call("GET", "/ajustes/tmdb", undefined, (st, d) => { if (st === 200) tmdb = d }) }
    function loadJobs() {
        call("GET", "/jobs", undefined, (st, d) => {
            if (st !== 200) return
            const wasRunning = anyRunning
            jobs = d.slice().sort((a, b) => b.creadoEn - a.creadoEn)
            anyRunning = d.some(j => j.estado === "corriendo")
            if (wasRunning && !anyRunning) { loadLibraries(); view.catalogChanged() }
        })
    }
    function refreshAll() { loadLibraries(); loadJobs(); loadTmdb() }
    function startJob(path, body, okMsg) {
        call("POST", path, body, (st, d, err) => {
            if (st >= 200 && st < 300) { toast(okMsg); tab = "tareas"; loadJobs() }
            else toast(err || "No se pudo iniciar la tarea.")
        })
    }

    onReadyChanged: if (ready) refreshAll()
    onVisibleChanged: if (visible && ready) refreshAll()
    Timer { interval: 1200; repeat: true; running: view.visible && view.ready && (view.anyRunning || view.tab === "tareas"); onTriggered: view.loadJobs() }

    // --- cabecera ---
    Column {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 48; leftMargin: 40; rightMargin: 40 }
        spacing: 4
        Text { text: "AJUSTES"; color: Tokens.accentSoft; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.5 }
        Text { text: "Administración"; color: Tokens.text; font.pixelSize: 40; font.family: Tokens.fontDisplay; font.weight: Font.DemiBold }
        Row {
            spacing: 4; topPadding: 16
            Repeater {
                model: [ { k: "bibliotecas", t: "Bibliotecas" }, { k: "tareas", t: "Tareas" + (view.anyRunning ? "  ●" : "") }, { k: "tmdb", t: "TMDb" }, { k: "servidor", t: "Servidor" }, { k: "datos", t: "Datos" } ]
                delegate: Rectangle {
                    height: 36; width: lbl.width + 32; radius: Tokens.radiusSmall
                    color: view.tab === modelData.k ? "#24E23F52" : (th.hovered ? Tokens.surfaceHover : "transparent")
                    Text { id: lbl; anchors.centerIn: parent; text: modelData.t; font.pixelSize: 14; font.weight: Font.Medium
                           color: view.tab === modelData.k ? Tokens.accentSoft : Tokens.textMuted }
                    HoverHandler { id: th; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: view.tab = modelData.k }
                }
            }
        }
    }

    // Estado del backend
    Column {
        anchors.centerIn: parent; spacing: 10
        visible: !view.ready
        Text { anchors.horizontalCenter: parent.horizontalCenter; color: Tokens.text; font.pixelSize: 20; font.weight: Font.DemiBold
               text: view.backendState === "error" ? "No se pudo iniciar el servicio de administración" : "Iniciando el servicio de administración…" }
        Text { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(560, view.width - 80); horizontalAlignment: Text.AlignHCenter
               wrapMode: Text.WordWrap; color: Tokens.textMuted; font.pixelSize: 14; visible: text !== ""; text: view.backendError }
        BusyIndicator { visible: view.backendState === "iniciando"; anchors.horizontalCenter: parent.horizontalCenter; running: visible }
    }

    // --- Bibliotecas ---
    Flickable {
        id: libFlick
        anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: parent.bottom; topMargin: 24; leftMargin: 40; rightMargin: 40 }
        visible: view.ready && view.tab === "bibliotecas"
        contentHeight: libCol.height + 40
        clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: libCol
            width: parent.width; spacing: 14
            Row {
                spacing: 10
                AdminButton { text: "＋  Nueva biblioteca"; primary: true; onClicked: newLib.open() }
                AdminButton { text: "Escanear todo"; enabled: view.libraries.length > 0; onClicked: view.startJob("/escanear-todo", null, "Escaneo de todas las bibliotecas iniciado.") }
            }
            Text { visible: view.libraries.length === 0; color: Tokens.textMuted; font.pixelSize: 14; text: "Aún no hay bibliotecas. Crea una para empezar." }
            Repeater {
                model: view.libraries
                delegate: Rectangle {
                    required property var modelData
                    width: libCol.width; height: 124; radius: Tokens.radius
                    color: Tokens.surface; border.color: Tokens.border
                    Column {
                        anchors { left: parent.left; leftMargin: 20; top: parent.top; topMargin: 16; right: actions.left; rightMargin: 16 }
                        spacing: 6
                        Row {
                            spacing: 10
                            Text { text: modelData.nombre; color: Tokens.text; font.pixelSize: 18; font.weight: Font.DemiBold }
                            Rectangle { height: 22; width: tipoT.width + 16; radius: 11; color: "#24E23F52"; anchors.verticalCenter: parent.verticalCenter
                                Text { id: tipoT; anchors.centerIn: parent; text: modelData.tipo === "serie" ? "Series" : "Películas"; color: Tokens.accentSoft; font.pixelSize: 11; font.weight: Font.DemiBold } }
                            Rectangle { height: 22; width: dispT.width + 16; radius: 11; anchors.verticalCenter: parent.verticalCenter
                                color: modelData.disponible ? "#1F4CAF7D" : "#26E5484D"
                                Text { id: dispT; anchors.centerIn: parent; text: modelData.disponible ? "Disponible" : "No disponible"
                                       color: modelData.disponible ? "#4CAF7D" : Tokens.danger; font.pixelSize: 11; font.weight: Font.DemiBold } }
                        }
                        Text { text: modelData.ruta; color: Tokens.textMuted; font.pixelSize: 13; elide: Text.ElideMiddle; width: parent.width }
                        Row {
                            spacing: 0
                            Text { color: Tokens.textFaint; font.pixelSize: 13
                                   text: modelData.tipo === "serie" ? modelData.series + " series · " + modelData.items + " episodios" : modelData.items + " películas" }
                            Text { visible: modelData.huerfanos > 0; color: orphHover.hovered ? Tokens.warning : "#C99A3A"; font.pixelSize: 13; font.underline: orphHover.hovered
                                   text: "  ·  " + modelData.huerfanos + " sin archivo ›"
                                   HoverHandler { id: orphHover; cursorShape: Qt.PointingHandCursor }
                                   TapHandler { onTapped: { orphans.library = modelData; orphans.open() } } }
                        }
                    }
                    Row {
                        id: actions
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        spacing: 8
                        AdminButton { text: "Escanear"; enabled: modelData.disponible
                            onClicked: view.startJob("/bibliotecas/" + modelData.id + "/escanear", null, "Escaneo de «" + modelData.nombre + "» iniciado.") }
                        AdminButton {
                            id: metaBtn
                            text: "Metadata ▾"
                            // Mismo menú que el resto de la app (ItemMenu), alineado al borde derecho del botón.
                            onClicked: { const p = metaBtn.mapToItem(Overlay.overlay, 0, metaBtn.height + 6); metaMenu.showAt(p.x + metaBtn.width - metaMenu.width, p.y) }
                            ItemMenu {
                                id: metaMenu
                                width: 250
                                entries: [
                                    { label: "Buscar solo lo que falta", icon: "search", run: () => view.startJob("/bibliotecas/" + modelData.id + "/metadata", { modo: "faltantes" }, "Búsqueda de metadata iniciada.") },
                                    { label: "Volver a buscar todo", icon: "replay", run: () => view.startJob("/bibliotecas/" + modelData.id + "/metadata", { modo: "todo" }, "Búsqueda de metadata iniciada.") }
                                ]
                            }
                        }
                        AdminButton { text: "Eliminar…"; danger: true; onClicked: { delLib.target = modelData; delLib.open() } }
                    }
                }
            }
        }
    }
    SmoothWheel { flickable: libFlick }

    // --- Tareas ---
    Flickable {
        id: jobFlick
        anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: parent.bottom; topMargin: 24; leftMargin: 40; rightMargin: 40 }
        visible: view.ready && view.tab === "tareas"
        contentHeight: jobCol.height + 40
        clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: jobCol
            width: parent.width; spacing: 12
            Text { visible: view.jobs.length === 0; color: Tokens.textMuted; font.pixelSize: 14; text: "No hay tareas en esta sesión." }
            Repeater {
                model: view.jobs
                delegate: Rectangle {
                    required property var modelData
                    width: jobCol.width; height: 92; radius: Tokens.radius; color: Tokens.surface; border.color: Tokens.border
                    readonly property bool running: modelData.estado === "corriendo"
                    Column {
                        anchors { left: parent.left; leftMargin: 20; right: cancelBtn.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        spacing: 8
                        Text { text: modelData.titulo; color: Tokens.text; font.pixelSize: 15; font.weight: Font.DemiBold; elide: Text.ElideRight; width: parent.width }
                        Rectangle { visible: running; width: parent.width; height: 5; radius: 2; color: Tokens.border
                            Rectangle { height: parent.height; radius: 2; color: Tokens.accent
                                width: modelData.progreso && modelData.progreso.total > 0 ? parent.width * modelData.progreso.hechos / modelData.progreso.total : parent.width * 0.15 } }
                        Text { width: parent.width; elide: Text.ElideRight; font.pixelSize: 13
                               color: modelData.estado === "error" ? Tokens.danger : (modelData.estado === "completado" ? "#4CAF7D" : Tokens.textMuted)
                               text: running ? (modelData.progreso ? modelData.progreso.hechos + " de " + modelData.progreso.total : "En curso…")
                                     : modelData.estado === "completado" ? "Completado · " + view.summary(modelData.resultado)
                                     : modelData.estado === "cancelado" ? "Cancelado" : (modelData.error || "Error") }
                    }
                    AdminButton { visible: !running && modelData.tipo === "metadata" && view.pendingOf(modelData).length > 0
                        text: "Revisar " + view.pendingOf(modelData).length + " pendientes"; primary: true
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        onClicked: { pendingDlg.job = modelData; pendingDlg.list = view.pendingOf(modelData); pendingDlg.open() } }
                    AdminButton { id: cancelBtn; visible: running; text: "Cancelar"; anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        onClicked: view.call("POST", "/jobs/" + modelData.id + "/cancelar", null, () => view.loadJobs()) }
                }
            }
        }
    }
    SmoothWheel { flickable: jobFlick }

    // Ganchos de prueba (--ui-test)
    function testOrphans() { const l = libraries.find(x => x.huerfanos > 0); if (l) { orphans.library = l; orphans.open() } }
    function testTmdb() { tmdbMatch.pending = { id: "x", titulo: "Matrix", anio: 1999, tipo: "item", ruta: "Matrix (1999)/Matrix.mkv" }; tmdbMatch.open() }

    // Ambiguos y sin coincidencia de un trabajo de metadata, con el motivo para mostrar.
    function pendingOf(job) {
        const r = job.resultado
        if (!r || !r.total) return []
        return (r.ambiguos || []).map(p => Object.assign({ motivo: "Varias coincidencias" }, p))
                 .concat((r.sinCoincidencia || []).map(p => Object.assign({ motivo: "Sin coincidencia" }, p)))
    }

    function summary(r) {
        if (!r) return "sin cambios"
        if (r.nuevos !== undefined) return r.nuevos + " nuevos · " + r.reconciliados + " reconciliados · " + r.noEncontrados + " sin archivo"
        if (r.total !== undefined) return r.resueltos + " de " + r.total + " resueltos" + (r.ambiguos && r.ambiguos.length ? " · " + r.ambiguos.length + " ambiguos" : "")
                                          + (r.sinCoincidencia && r.sinCoincidencia.length ? " · " + r.sinCoincidencia.length + " sin coincidencia" : "")
        if (r.bibliotecas) return r.bibliotecas.map(b => b.biblioteca + ": " + (b.nuevos || 0) + " nuevos, " + (b.reconciliados || 0) + " reconciliados, "
                                                          + (b.noEncontrados || 0) + " sin archivo").join("  ·  ")
        return "listo"
    }

    // --- Datos ---
    DataPanel {
        id: dataPanel
        anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: parent.bottom; topMargin: 24; leftMargin: 40; rightMargin: 40 }
        visible: view.tab === "datos"
        onChangeFolderRequested: view.changeFolder()
    }

    SmoothWheel { flickable: dataPanel }

    // --- Servidor público ---
    ServerPanel {
        id: serverPanel
        anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: parent.bottom; topMargin: 24; leftMargin: 40; rightMargin: 40 }
        visible: view.ready && view.tab === "servidor"
        api: view.api
        onToast: (t) => view.toast(t)
        onVisibleChanged: if (visible) load()
    }
    SmoothWheel { flickable: serverPanel }

    // --- TMDb ---
    Column {
        anchors { left: parent.left; top: header.bottom; topMargin: 28; leftMargin: 40 }
        width: Math.min(560, view.width - 80); spacing: 14
        visible: view.ready && view.tab === "tmdb"
        Text { text: "Clave de la API de TMDb"; color: Tokens.text; font.pixelSize: 18; font.weight: Font.DemiBold }
        Text { width: parent.width; wrapMode: Text.WordWrap; color: Tokens.textMuted; font.pixelSize: 14
               text: "Se usa para descargar pósters, sinopsis y reparto. Se guarda solo en tu base de datos local." }
        Text { color: view.tmdb.configurada ? Tokens.success : Tokens.warning; font.pixelSize: 14
               text: view.tmdb.configurada ? "Configurada · " + (view.tmdb.mascara || "") : "Aún no hay una clave configurada." }
        TextField {
            id: keyField
            width: parent.width; height: 44
            placeholderText: "Pega aquí tu clave (v3)"; placeholderTextColor: Tokens.textFaint
            echoMode: TextInput.Password; color: Tokens.text; font.pixelSize: 14; leftPadding: 14
            background: Rectangle { radius: Tokens.radius; color: Tokens.surface; border.width: keyField.activeFocus ? 2 : 1; border.color: keyField.activeFocus ? Tokens.accent : Tokens.border }
        }
        Row {
            spacing: 10
            AdminButton { text: "Probar"; enabled: keyField.text.length > 0 || view.tmdb.configurada
                onClicked: view.call("POST", "/ajustes/tmdb/probar", { apiKey: keyField.text }, (st, d, err) => view.toast(st === 200 ? "La clave funciona." : (err || "La clave no es válida."))) }
            AdminButton { text: "Guardar"; primary: true; enabled: keyField.text.length > 0
                onClicked: view.call("PUT", "/ajustes/tmdb", { apiKey: keyField.text }, (st, d, err) => {
                    if (st === 200) { view.tmdb = d; keyField.text = ""; view.toast("Clave guardada.") } else view.toast(err || "No se pudo guardar.") }) }
            AdminButton { text: "Quitar clave"; danger: true; visible: view.tmdb.configurada
                onClicked: view.call("PUT", "/ajustes/tmdb", { apiKey: null }, (st, d) => { if (st === 200) { view.tmdb = d; view.toast("Clave eliminada.") } }) }
        }
    }

    // --- Diálogos ---
    Modal {
        id: newLib
        heading: "Nueva biblioteca"
        onOpened: { nameField.text = ""; pathField.text = ""; typeSel.value = "pelicula"; nameField.forceActiveFocus() }
        Column {
            width: parent.width; spacing: 14
            Text { text: "Nombre"; color: Tokens.textMuted; font.pixelSize: 12 }
            TextField { id: nameField; width: parent.width; height: 42; color: Tokens.text; font.pixelSize: 14; leftPadding: 12; placeholderText: "Películas"; placeholderTextColor: Tokens.textFaint
                background: Rectangle { radius: Tokens.radiusSmall; color: Tokens.surface; border.color: nameField.activeFocus ? Tokens.accent : Tokens.border } }
            Text { text: "Tipo"; color: Tokens.textMuted; font.pixelSize: 12 }
            Row {
                id: typeSel
                property string value: "pelicula"
                spacing: 8
                Repeater {
                    model: [ { k: "pelicula", t: "Películas" }, { k: "serie", t: "Series" } ]
                    delegate: Rectangle {
                        width: 130; height: 40; radius: Tokens.radiusSmall
                        color: typeSel.value === modelData.k ? "#24E23F52" : Tokens.surface
                        border.color: typeSel.value === modelData.k ? Tokens.accent : Tokens.border
                        Text { anchors.centerIn: parent; text: modelData.t; font.pixelSize: 14; color: typeSel.value === modelData.k ? Tokens.accentSoft : Tokens.textMuted }
                        TapHandler { onTapped: typeSel.value = modelData.k }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                    }
                }
            }
            Text { text: "Carpeta"; color: Tokens.textMuted; font.pixelSize: 12 }
            Row {
                spacing: 8; width: parent.width
                TextField { id: pathField; width: parent.width - 108; height: 42; color: Tokens.text; font.pixelSize: 14; leftPadding: 12; placeholderText: "D:\\Cine\\Películas"; placeholderTextColor: Tokens.textFaint
                    background: Rectangle { radius: Tokens.radiusSmall; color: Tokens.surface; border.color: pathField.activeFocus ? Tokens.accent : Tokens.border } }
                AdminButton { text: "Elegir…"; onClicked: folderDialog.open() }
            }
            Text { id: newLibErr; width: parent.width; wrapMode: Text.WordWrap; color: Tokens.danger; font.pixelSize: 13; visible: text !== "" }
            Row {
                anchors.right: parent.right; spacing: 10
                AdminButton { text: "Cancelar"; onClicked: newLib.close() }
                AdminButton { text: "Crear y escanear"; primary: true; enabled: nameField.text.trim() !== "" && pathField.text.trim() !== ""
                    onClicked: view.call("POST", "/bibliotecas", { nombre: nameField.text.trim(), tipo: typeSel.value, ruta: pathField.text.trim(), escanear: true }, (st, d, err) => {
                        if (st === 201 || st === 200) { newLib.close(); view.toast("Biblioteca creada; escaneando…"); view.tab = "tareas"; view.refreshAll() }
                        else newLibErr.text = err || "No se pudo crear la biblioteca." }) }
            }
        }
        FolderDialog { id: folderDialog; title: "Elegir la carpeta de la biblioteca"; onAccepted: pathField.text = selectedFolder.toString().replace(/^file:\/\/\//, "").replace(/\//g, "\\") }
    }

    Modal {
        id: delLib
        property var target: ({ nombre: "" })
        heading: "Eliminar biblioteca"
        onOpened: { confirmField.text = ""; delErr.text = "" }
        Column {
            width: parent.width; spacing: 14
            Text { width: parent.width; wrapMode: Text.WordWrap; color: Tokens.text; font.pixelSize: 14; lineHeight: 1.35
                   text: "Se quitará «" + delLib.target.nombre + "» del catálogo, junto con su progreso e historial. Tus archivos de video NO se tocan." }
            Text { text: "Para confirmar, escribe el nombre exacto de la biblioteca:"; color: Tokens.textMuted; font.pixelSize: 13 }
            TextField { id: confirmField; width: parent.width; height: 42; color: Tokens.text; font.pixelSize: 14; leftPadding: 12; placeholderText: delLib.target.nombre; placeholderTextColor: Tokens.textFaint
                background: Rectangle { radius: Tokens.radiusSmall; color: Tokens.surface; border.color: confirmField.activeFocus ? Tokens.danger : Tokens.border } }
            Text { id: delErr; width: parent.width; wrapMode: Text.WordWrap; color: Tokens.danger; font.pixelSize: 13; visible: text !== "" }
            Row {
                anchors.right: parent.right; spacing: 10
                AdminButton { text: "Cancelar"; onClicked: delLib.close() }
                AdminButton { text: "Eliminar"; danger: true; primary: true; enabled: confirmField.text === delLib.target.nombre
                    onClicked: view.call("DELETE", "/bibliotecas/" + delLib.target.id + "?confirm=" + encodeURIComponent(confirmField.text), null, (st, d, err) => {
                        if (st === 200) { delLib.close(); view.toast("Biblioteca eliminada."); view.loadLibraries(); view.catalogChanged() }
                        else delErr.text = err || "No se pudo eliminar." }) }
            }
        }
    }

    // --- Pendientes de metadata: lista → buscar en TMDb → elegir ---
    Modal {
        id: pendingDlg
        property var job: null
        property var list: []
        heading: "Pendientes de metadata"
        dialogWidth: 640
        Column {
            width: parent.width; spacing: 12
            Text { width: parent.width; wrapMode: Text.WordWrap; color: Tokens.textMuted; font.pixelSize: 13; lineHeight: 1.3
                   text: "Estos títulos no se pudieron identificar automáticamente. Elige la coincidencia correcta de TMDb para cada uno." }
            Text { visible: pendingDlg.list.length === 0; color: Tokens.success; font.pixelSize: 14; text: "No queda nada pendiente. ✓" }
            Repeater {
                model: pendingDlg.list
                delegate: Rectangle {
                    required property var modelData
                    width: parent.width; height: 64; radius: Tokens.radiusSmall; color: Tokens.surface; border.color: Tokens.border
                    Column {
                        anchors { left: parent.left; leftMargin: 14; right: pickBtn.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 3
                        Text { width: parent.width; elide: Text.ElideRight; color: Tokens.text; font.pixelSize: 14; font.weight: Font.Medium
                               text: modelData.titulo + (modelData.anio ? " (" + modelData.anio + ")" : "") }
                        Text { width: parent.width; elide: Text.ElideMiddle; color: Tokens.textFaint; font.pixelSize: 12; text: modelData.motivo + "  ·  " + modelData.ruta }
                    }
                    AdminButton { id: pickBtn; text: "Elegir…"; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        onClicked: { tmdbMatch.pending = modelData; tmdbMatch.open() } }
                }
            }
        }
    }

    Modal {
        id: tmdbMatch
        property var pending: ({ id: "", titulo: "", anio: 0, tipo: "item" })
        property var results: []
        property string status: ""
        heading: "Buscar en TMDb"
        dialogWidth: 680
        onOpened: { qField.text = pending.titulo; yField.text = pending.anio ? String(pending.anio) : ""; results = []; status = ""; search() }
        function search() {
            status = "Buscando…"
            const tipo = pending.tipo === "serie" ? "serie" : "pelicula"
            view.call("GET", "/tmdb/buscar?tipo=" + tipo + "&q=" + encodeURIComponent(qField.text) + (yField.text ? "&anio=" + encodeURIComponent(yField.text) : ""), undefined,
                (st, d, err) => { if (st === 200) { results = d; status = d.length ? "" : "Sin resultados. Prueba con otro título o sin año." } else { results = []; status = err || "No se pudo buscar." } })
        }
        Column {
            width: parent.width; spacing: 12
            Text { width: parent.width; elide: Text.ElideMiddle; color: Tokens.textFaint; font.pixelSize: 12; text: tmdbMatch.pending.ruta || "" }
            Row {
                spacing: 8
                TextField { id: qField; width: 380; height: 40; color: Tokens.text; font.pixelSize: 14; leftPadding: 12; placeholderText: "Título"; placeholderTextColor: Tokens.textFaint
                    background: Rectangle { radius: Tokens.radiusSmall; color: Tokens.surface; border.color: qField.activeFocus ? Tokens.accent : Tokens.border }
                    Keys.onReturnPressed: tmdbMatch.search() }
                TextField { id: yField; width: 90; height: 40; color: Tokens.text; font.pixelSize: 14; leftPadding: 12; placeholderText: "Año"; placeholderTextColor: Tokens.textFaint; inputMethodHints: Qt.ImhDigitsOnly
                    background: Rectangle { radius: Tokens.radiusSmall; color: Tokens.surface; border.color: yField.activeFocus ? Tokens.accent : Tokens.border }
                    Keys.onReturnPressed: tmdbMatch.search() }
                AdminButton { text: "Buscar"; primary: true; onClicked: tmdbMatch.search() }
            }
            Text { visible: tmdbMatch.status !== ""; color: Tokens.textMuted; font.pixelSize: 13; text: tmdbMatch.status }
            ListView {
                width: parent.width; height: Math.min(contentHeight, 360); clip: true; spacing: 8
                boundsBehavior: Flickable.StopAtBounds
                model: tmdbMatch.results
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width; height: 104; radius: Tokens.radiusSmall; color: Tokens.surface; border.color: Tokens.border
                    Image { x: 8; y: 8; width: 60; height: 88; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 120
                            source: Images.src(modelData.posterUrl) }
                    Column {
                        anchors { left: parent.left; leftMargin: 80; right: useBtn.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 4
                        Text { width: parent.width; elide: Text.ElideRight; color: Tokens.text; font.pixelSize: 15; font.weight: Font.DemiBold
                               text: modelData.titulo + (modelData.anio ? " (" + modelData.anio + ")" : "") }
                        Text { visible: !!modelData.tituloOriginal && modelData.tituloOriginal !== modelData.titulo; width: parent.width; elide: Text.ElideRight
                               color: Tokens.textMuted; font.pixelSize: 12; text: modelData.tituloOriginal || "" }
                        Text { width: parent.width; color: Tokens.textFaint; font.pixelSize: 12; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; text: modelData.sinopsis || "" }
                    }
                    AdminButton { id: useBtn; text: "Usar esta"; primary: true; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        onClicked: view.call("POST", "/" + (tmdbMatch.pending.tipo === "serie" ? "series" : "items") + "/" + tmdbMatch.pending.id + "/tmdb", { tmdbId: modelData.id }, (st, d, err) => {
                            if (st === 200) {
                                pendingDlg.list = pendingDlg.list.filter(p => p.id !== tmdbMatch.pending.id)
                                tmdbMatch.close(); view.toast("Metadata asignada."); view.loadLibraries(); view.catalogChanged()
                            } else tmdbMatch.status = err || "No se pudo asignar." }) }
                }
            }
        }
    }

    // --- Títulos sin archivo (huérfanos) ---
    Modal {
        id: orphans
        property var library: ({ id: "", nombre: "", huerfanos: 0, disponible: false })
        property bool confirming: false
        property var list: []
        heading: "Sin archivo · " + (library.nombre || "")
        dialogWidth: 640
        onOpened: { confirming = false; list = []; err.text = ""; view.call("GET", "/bibliotecas/" + library.id + "/huerfanos", undefined, (st, d) => { if (st === 200) list = d }) }
        Column {
            width: parent.width; spacing: 12
            Text { width: parent.width; wrapMode: Text.WordWrap; color: Tokens.textMuted; font.pixelSize: 13; lineHeight: 1.3
                   text: "Estos títulos siguen en tu catálogo, pero su archivo ya no está en la carpeta. Si solo moviste o renombraste archivos, vuelve a escanear: se reconcilian por contenido sin perder progreso ni metadata. Eliminarlos del catálogo no borra ningún archivo." }
            ListView {
                width: parent.width; height: Math.min(contentHeight, 280); clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: orphans.list
                delegate: Text { width: ListView.view.width; height: 26; elide: Text.ElideMiddle; color: Tokens.text; font.pixelSize: 13; verticalAlignment: Text.AlignVCenter
                                 text: (modelData.serie ? modelData.serie + "  ›  " : "") + (modelData.titulo || modelData.rutaRelativa) }
            }
            Text { id: err; width: parent.width; wrapMode: Text.WordWrap; color: Tokens.danger; font.pixelSize: 13; visible: text !== "" }
            Rectangle { // confirmación explícita: quitar del catálogo borra progreso, historial y metadata de esos títulos
                visible: orphans.confirming
                width: parent.width; height: warnText.implicitHeight + 24; radius: Tokens.radiusSmall; color: "#1AE5484D"; border.color: "#66E5484D"
                Text { id: warnText; anchors { fill: parent; margins: 12 } wrapMode: Text.WordWrap; color: Tokens.text; font.pixelSize: 13; lineHeight: 1.3
                       text: "Se quitarán " + orphans.list.length + " títulos del catálogo junto con su progreso, historial y metadata. Esto no se puede deshacer (los archivos de video no se tocan)." }
            }
            Row { anchors.right: parent.right; spacing: 10
                AdminButton { text: orphans.confirming ? "Volver" : "Cerrar"; onClicked: orphans.confirming ? orphans.confirming = false : orphans.close() }
                AdminButton { visible: !orphans.confirming; text: "Escanear de nuevo"; enabled: orphans.library.disponible
                    onClicked: { orphans.close(); view.startJob("/bibliotecas/" + orphans.library.id + "/escanear", null, "Escaneo iniciado.") } }
                AdminButton { visible: !orphans.confirming; text: "Quitar " + orphans.list.length + " del catálogo…"; danger: true; enabled: orphans.list.length > 0
                    onClicked: orphans.confirming = true }
                AdminButton { visible: orphans.confirming; text: "Sí, quitar " + orphans.list.length; danger: true; primary: true
                    onClicked: view.call("DELETE", "/bibliotecas/" + orphans.library.id + "/huerfanos?confirm=" + orphans.list.length, null, (st, d, e) => {
                        if (st === 200) { orphans.close(); view.toast(d.eliminados + " títulos quitados del catálogo."); view.loadLibraries(); view.catalogChanged() }
                        else { orphans.confirming = false; err.text = e || "No se pudo completar." } }) }
            }
        }
    }
}
