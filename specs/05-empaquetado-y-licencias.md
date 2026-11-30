# 05 · Empaquetado y licencias

Requisito heredado: **build autocontenido**, sin dependencias externas en runtime (`specs/heredadas/00`, principios). Nada de instalar Qt, mpv ni ffmpeg.

## 1. Windows (x64)

- Compilador: MSVC (Visual Studio 2022 Build Tools) con Qt 6 para MSVC 2022 64-bit.
- `windeployqt` copia las DLL de Qt y los plugins necesarios (platforms, imageformats, qml). Revisar que no arrastre módulos no usados.
- **libmpv**: `libmpv-2.dll` (o `mpv-2.dll`) de una compilación para Windows con soporte de libass, ffmpeg y los *hwdec* (D3D11VA/DXVA2). Se vendoriza en `third_party/` con su checksum; el script `fetch:libmpv` la descarga y verifica.
- Distribución: **ZIP portable** (`CinemaLove-Qt-Windows-x64-<versión>.zip`) e **instalador** (`CinemaLove-Setup-<versión>.exe`, Inno Setup 6, `scripts/CinemaLove.iss`): instala por usuario sin administrador en `%LOCALAPPDATA%\Programs\CinemaLove` (o para todos los usuarios si se elige), crea acceso en el menú Inicio (y en el escritorio, opcional) y desinstalador. Al desinstalar **no se borran** los datos del usuario ni `window.ini`. Ambos los genera `scripts/dist-win.ps1`; Inno Setup es herramienta de desarrollo (como MSVC o CMake), no dependencia del producto; si no está instalado, el script omite el instalador con un aviso (`-NoInstaller` lo salta a propósito).
- El backend va integrado en el ejecutable (C++): no hay Node ni proceso hijo.
- Si Node/MSVC requieren runtime de Visual C++, incluir `vcruntime`/`msvcp` junto al ejecutable (despliegue local de la app).

### Falso positivo de Windows Defender (`Trojan:Win32/Bearfoos.A!ml`)

Al instalar o ejecutar `cinemalove.exe`, Defender puede ponerlo en cuarentena con `Trojan:Win32/Bearfoos.A!ml` (visto el 29/11/2026). Es una detección heurística por aprendizaje automático (sufijo `!ml`), no una firma de malware: salta con ejecutables **nuevos y sin firmar**, y el instalador (`CinemaLove.iss`) no hace nada sospechoso. Para ver qué archivo marcó: `Get-MpThreatDetection | Select InitialDetectionTime, Resources`.

**Solución local** (PowerShell **como administrador**; excluye solo la salida de build y la carpeta de instalación):

```powershell
Add-MpPreference -ExclusionPath "D:\Coding\CinemaLove\qt6-version\dist","$env:LOCALAPPDATA\Programs\CinemaLove"
```

Después, restaurar lo puesto en cuarentena (Seguridad de Windows → *Historial de protección* → *Acciones* → *Restaurar*) o reinstalar con `dist\CinemaLove-Setup-<versión>.exe`. Para quitar las exclusiones: `Remove-MpPreference -ExclusionPath <mismas rutas>`.

**Solución de fondo:** enviar `cinemalove.exe` y el instalador a https://www.microsoft.com/wdsi/filesubmission (como «Desarrollador») y, para distribuir, firmar ambos con un certificado de firma de código.

## 2. Linux (x64)

- Build en una distro base antigua (p. ej. Ubuntu 22.04 en contenedor) para compatibilidad de glibc.
- **AppImage** con `linuxdeploy` + `linuxdeploy-plugin-qt` (Qt, plugins y QML) y libmpv incluida en el AppDir con sus dependencias (libass, ffmpeg, libplacebo si procede). **tar.gz** como alternativa.
- Probar en Ubuntu y Fedora, en **X11 y Wayland** (Qt usa `xcb` o `wayland`; comprobar el contexto OpenGL y los *hwdec* VAAPI/NVDEC en ambos).
- El backend va integrado en el ejecutable. TLS usa OpenSSL del sistema (libssl 3); es la única dependencia externa en runtime fuera de lo empaquetado.

## 3. Compilación de libmpv

Preferir una compilación **LGPL** de libmpv (ver §4). Para Windows existen builds precompilados de la comunidad; para Linux, compilar con Meson sin los componentes GPL o usar la de la distro en el contenedor de build. **Verificar la licencia concreta del binario elegido antes de distribuir** (algunos builds listos para usar son GPL).

## 4. Licencias

| Componente | Licencia | Implicación |
|---|---|---|
| Qt 6 (módulos usados) | LGPLv3 / comercial | Enlace **dinámico** (DLL/so de Qt sin modificar), aviso de licencia en «Acerca de» y poder sustituir Qt por el usuario. Sin módulos GPL-only |
| libmpv | LGPLv2.1+ (si se compila sin GPL) o GPLv2+ | Con un build **GPL**, toda la aplicación pasaría a obligaciones GPL al distribuirse. Usar build LGPL |
| ffmpeg (dentro de mpv y del sidecar) | LGPL/GPL según configuración | Igual: build LGPL sin `--enable-gpl` ni `--enable-nonfree` |
| Node.js | MIT | Incluir aviso |
| Material Symbols / fuentes | Apache 2.0 / OFL | Incluir avisos |

- La pantalla «Acerca de» (`specs/heredadas/20` Fase 7) lista todas las licencias y las versiones de Qt, libmpv, ffmpeg y Node.
- No es asesoría legal: validar el cumplimiento antes de una distribución pública.

## 5. Scripts previstos

| Script | Qué hace |
|---|---|
| `fetch:libmpv` | Descarga libmpv por plataforma con checksum |
| `build:backend` | Empaqueta el sidecar (esbuild + node + better-sqlite3) |
| `configure` / `build` | `cmake --preset …` / `cmake --build` |
| `test` | `ctest` (Qt Test + qmltestrunner) |
| `dist:win` | `windeployqt` + ZIP |
| `dist:linux` | AppImage + tar.gz |
