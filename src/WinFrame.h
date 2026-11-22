#pragma once

#include <QObject>

class QWindow;

/**
 * Maximizar/restaurar desde la barra de título propia. En Windows usa la orden nativa (ShowWindow), que restaura siempre a la posición
 * «normal» que recuerda el sistema, también cuando se maximizó arrastrando al borde (ajuste del sistema). Con `visibility = Windowed`
 * Qt restauraba a una geometría suya que no existe si no fue Qt quien maximizó, y la ventana quedaba pequeña, negra y aún «maximizada».
 */
class WindowTools : public QObject
{
    Q_OBJECT
public:
    using QObject::QObject;
    Q_INVOKABLE void maximize(QWindow *window);
    Q_INVOKABLE void restore(QWindow *window);
};

/**
 * Windows: hace que la ventana sin marco (barra de título propia) se comporte como una ventana normal del sistema: ajuste a los
 * bordes (arrastrar arriba = maximizar, a los lados = mitad de pantalla), «sacudir», etc. Para ello Windows necesita que la ventana
 * sea redimensionable y maximizable (WS_THICKFRAME/WS_MAXIMIZEBOX), pero sin dibujar el marco: se anula el área no cliente
 * (WM_NCCALCSIZE). En otras plataformas no hace nada.
 */
void installNativeFrame(QWindow *window);
