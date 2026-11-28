#include "WinFrame.h"

#include <QtGlobal>   // define Q_OS_WIN (debe ir antes de usarlo)

#ifdef Q_OS_WIN
#include <QAbstractNativeEventFilter>
#include <QGuiApplication>
#include <QWindow>
#include <windows.h>

namespace {

class FrameFilter : public QAbstractNativeEventFilter
{
public:
    FrameFilter(HWND hwnd, QWindow *window) : m_hwnd(hwnd), m_window(window) {}

    bool nativeEventFilter(const QByteArray &eventType, void *message, qintptr *result) override
    {
        if (eventType != "windows_generic_MSG")
            return false;
        MSG *msg = static_cast<MSG *>(message);
        if (msg->hwnd != m_hwnd)
            return false;
        if (msg->message == WM_GETMINMAXINFO) {
            // Tamaño al maximizar: exactamente el área de trabajo del monitor. Sin esto Windows (con los márgenes que supone Qt para
            // el estilo con marco) hacía la ventana más grande que el área de trabajo y su parte sobrante tapaba la barra de tareas.
            auto *mmi = reinterpret_cast<MINMAXINFO *>(msg->lParam);
            MONITORINFO mi{sizeof(mi)};
            if (GetMonitorInfo(MonitorFromWindow(m_hwnd, MONITOR_DEFAULTTONEAREST), &mi)) {
                mmi->ptMaxPosition.x = mi.rcWork.left - mi.rcMonitor.left;
                mmi->ptMaxPosition.y = mi.rcWork.top - mi.rcMonitor.top;
                mmi->ptMaxSize.x = mi.rcWork.right - mi.rcWork.left;
                mmi->ptMaxSize.y = mi.rcWork.bottom - mi.rcWork.top;
                mmi->ptMaxTrackSize.x = GetSystemMetrics(SM_CXVIRTUALSCREEN);
                mmi->ptMaxTrackSize.y = GetSystemMetrics(SM_CYVIRTUALSCREEN);
            }
            // Tamaño mínimo (el de la ventana QML): sin área no cliente, el tamaño de ventana es el del contenido.
            const qreal dpr = m_window ? m_window->devicePixelRatio() : 1.0;
            if (m_window) {
                mmi->ptMinTrackSize.x = qRound(m_window->minimumWidth() * dpr);
                mmi->ptMinTrackSize.y = qRound(m_window->minimumHeight() * dpr);
            }
            *result = 0;
            return true;
        }
        if (msg->message == WM_NCACTIVATE) {
            // Al ganar/perder el foco (p. ej. al interactuar con otras ventanas) Windows repinta el marco no cliente con el tema
            // clásico/blanco, y queda un borde visible alrededor del contenido. lParam = -1 impide ese repintado; se conserva
            // el cambio de estado activo/inactivo.
            *result = DefWindowProc(m_hwnd, WM_NCACTIVATE, msg->wParam, -1);
            return true;
        }
        if (msg->message == WM_NCPAINT) {
            *result = 0;   // no hay marco que pintar: lo dibuja QML
            return true;
        }
        if (msg->message == WM_NCCALCSIZE && !msg->wParam) {
            *result = 0;   // variante con un solo RECT: el área cliente es toda la ventana
            return true;
        }
        if (msg->message != WM_NCCALCSIZE || !msg->wParam)
            return false;
        // Sin área no cliente: el contenido ocupa toda la ventana (la barra de título la dibuja QML).
        auto *p = reinterpret_cast<NCCALCSIZE_PARAMS *>(msg->lParam);
        if (IsZoomed(m_hwnd)) {
            // Maximizada, Windows puede extender la ventana más allá del monitor por el grosor del marco (y en otras transiciones,
            // p. ej. al salir de pantalla completa, no lo hace): en vez de suponerlo, el contenido ocupa siempre el área de
            // trabajo del monitor (sin tapar la barra de tareas ni salirse de la pantalla). En pantalla completa (la ventana
            // ocupa el monitor entero) se respeta el rectángulo tal cual.
            MONITORINFO mi{sizeof(mi)};
            if (GetMonitorInfo(MonitorFromWindow(m_hwnd, MONITOR_DEFAULTTONEAREST), &mi)) {
                const RECT &w = p->rgrc[0];
                const RECT &m = mi.rcMonitor;
                const bool fullscreen = w.left == m.left && w.top == m.top && w.right == m.right && w.bottom == m.bottom;
                if (!fullscreen)
                    p->rgrc[0] = mi.rcWork;
            }
        }
        *result = 0;
        return true;
    }

private:
    HWND m_hwnd;
    QWindow *m_window;
};

} // namespace

void installNativeFrame(QWindow *window)
{
    if (!window)
        return;
    const HWND hwnd = reinterpret_cast<HWND>(window->winId());
    if (!hwnd)
        return;
    static FrameFilter *filter = nullptr;
    if (filter)
        return;   // una sola ventana principal
    filter = new FrameFilter(hwnd, window);
    QGuiApplication::instance()->installNativeEventFilter(filter);
    LONG_PTR style = GetWindowLongPtr(hwnd, GWL_STYLE);
    style |= WS_THICKFRAME | WS_MAXIMIZEBOX | WS_MINIMIZEBOX | WS_SYSMENU;
    SetWindowLongPtr(hwnd, GWL_STYLE, style);
    SetWindowPos(hwnd, nullptr, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);

    // Windows 11: con WS_THICKFRAME el DWM dibuja por su cuenta un borde de 1 px alrededor de la ventana (blanco/gris al perder
    // el foco, hasta que se repinta). No pasa por WM_NCPAINT, así que se quita pidiéndoselo al DWM: DWMWA_BORDER_COLOR (34) =
    // DWMWA_COLOR_NONE (0xFFFFFFFE). En Windows 10 el atributo no existe y la llamada falla sin efecto. Se carga dinámicamente
    // para no añadir dwmapi como dependencia de enlace.
    if (HMODULE dwm = LoadLibraryW(L"dwmapi.dll")) {
        using SetAttrFn = HRESULT(WINAPI *)(HWND, DWORD, LPCVOID, DWORD);
        if (auto setAttr = reinterpret_cast<SetAttrFn>(GetProcAddress(dwm, "DwmSetWindowAttribute"))) {
            const DWORD colorNone = 0xFFFFFFFE;
            setAttr(hwnd, 34 /* DWMWA_BORDER_COLOR */, &colorNone, sizeof(colorNone));
        }
    }
}
void WindowTools::maximize(QWindow *window)
{
    if (window)
        ShowWindow(reinterpret_cast<HWND>(window->winId()), SW_MAXIMIZE);
}

void WindowTools::restore(QWindow *window)
{
    if (!window)
        return;
    const HWND hwnd = reinterpret_cast<HWND>(window->winId());
    if (IsZoomed(hwnd))
        ShowWindow(hwnd, SW_RESTORE);
    else
        window->showNormal();   // maximizada «a mano» por Qt (sin WS_MAXIMIZE): Qt conoce su geometría normal
}
#else
#include <QWindow>
void installNativeFrame(QWindow *) {}
void WindowTools::maximize(QWindow *window) { if (window) window->showMaximized(); }
void WindowTools::restore(QWindow *window) { if (window) window->showNormal(); }
#endif
