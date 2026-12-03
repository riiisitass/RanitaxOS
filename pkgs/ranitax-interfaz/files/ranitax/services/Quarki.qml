pragma Singleton

import QtQuick
import Quickshell

// RanitaxOS no trae a Quarki (la mascota y el asistente con IA de Quantum Linux): esto solo
// deja las propiedades que leen la barra y la isla, siempre en reposo.
Singleton {
    readonly property string mood: "sleep"
    readonly property bool working: false
    readonly property string jobKind: ""
    readonly property string jobName: ""
}
