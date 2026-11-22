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
    explicit FrameFilter(HWND hwnd) : m_hwnd(hwnd) {}

    bool nativeEventFilter(const QByteArray &eventType, void *message, qintptr *result) override
    {
        if (eventType != "windows_generic_MSG")
            return false;
        MSG *msg = static_cast<MSG *>(message);
        if (msg->hwnd != m_hwnd || msg->message != WM_NCCALCSIZE || !msg->wParam)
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
    filter = new FrameFilter(hwnd);
    QGuiApplication::instance()->installNativeEventFilter(filter);
    LONG_PTR style = GetWindowLongPtr(hwnd, GWL_STYLE);
    style |= WS_THICKFRAME | WS_MAXIMIZEBOX | WS_MINIMIZEBOX | WS_SYSMENU;
    SetWindowLongPtr(hwnd, GWL_STYLE, style);
    SetWindowPos(hwnd, nullptr, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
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
