pragma Singleton
import QtQuick

// Qué botón ⋯ abrió el menú que está abierto ahora. Los menús (ItemMenu) son compartidos entre tarjetas; así el botón que los abrió
// se mantiene visible mientras el menú está abierto, aunque el cursor salga de la tarjeta.
QtObject {
    property Item owner: null          // MoreButton que pidió el menú
    property int openCount: 0          // ItemMenu abiertos (el menú puede tardar en abrirse: espera a la API)
    property double closedAt: 0        // instante (ms) en que se cerró el último menú
    // Un clic en una opción del menú nunca debe «activar» la tarjeta que queda debajo: se ignoran los toques mientras hay un menú abierto
    // y un instante después de cerrarse.
    function blocksTap() { return openCount > 0 || Date.now() - closedAt < 400 }
}
