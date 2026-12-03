// RanitaxOS: pantalla "Antes de empezar" (pasos de §3.9 del diseño y docs/instalar-junto-a-windows.md).
import io.calamares.ui 1.0
import QtQuick 2.7
import QtQuick.Controls 2.2

Item {
    width: 800
    height: 480

    Rectangle { anchors.fill: parent; color: "#1a1b26" }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.margins: 16
        contentHeight: texto.implicitHeight
        clip: true
        ScrollBar.vertical: ScrollBar { id: barra; policy: ScrollBar.AsNeeded }

        Text {
            id: texto
            width: flick.width - barra.width - 8
            color: "#c0caf5"
            font.pixelSize: 15
            wrapMode: Text.WordWrap
            textFormat: Text.RichText
            text: "<h2 style='color:#9ece6a'>Antes de empezar</h2>" +
                  "<p>Si este PC tiene Windows, haz esto <b>desde Windows</b> antes de instalar. " +
                  "Si el disco está vacío (por ejemplo, una máquina virtual), puedes seguir.</p>" +
                  "<ol>" +
                  "<li><b>BitLocker / Cifrado de dispositivo.</b> En una terminal de administrador: " +
                  "<tt>manage-bde -status</tt>. Si está activo, guarda la <b>clave de recuperación</b> " +
                  "(cuenta Microsoft o <tt>manage-bde -protectors -get C:</tt>) <b>fuera de este PC</b>.</li>" +
                  "<li><b>Desactiva el Inicio rápido</b> y la hibernación de Windows: <tt>powercfg /h off</tt>.</li>" +
                  "<li><b>Reloj en UTC</b> (terminal de administrador, después del paso 2):<br/>" +
                  "<tt>reg add \"HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation\" " +
                  "/v RealTimeIsUniversal /t REG_DWORD /d 1 /f</tt></li>" +
                  "<li><b>Copia de seguridad</b> de tus datos y un <b>USB de recuperación de Windows</b> " +
                  "(Crear unidad de recuperación).</li>" +
                  "<li><b>Encoge C:</b> desde Administración de discos (al menos 60 GB) y deja ese espacio " +
                  "<b>sin asignar</b>.</li>" +
                  "<li>En la pantalla de particiones elige <b>Reemplazar</b> y haz clic en el " +
                  "<b>espacio libre</b>. Si hay Windows, \"Borrar disco\" no aparece.</li>" +
                  "</ol>" +
                  "<p style='color:#e0af68'>El instalador <b>nunca</b> redimensiona ni borra particiones de Windows: " +
                  "la EFI se comparte (solo se añade <tt>EFI/RanitaxOS</tt>) y las de Windows, Recuperación " +
                  "y la de fábrica no se tocan.</p>"
        }
    }
}
