#!/usr/bin/env bats
# MÓDULO 6 (cobertura): asserts estáticos de los módulos QML grandes que no tenían un test
# propio de comportamiento: Dashboard, ControlCenter, Island y StoreWindow. No reemplazan a
# un test en vivo (hace falta Quickshell), pero fijan contratos que una regresión rompería.

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    Q=pkgs/ranitax-interfaz/files/ranitax
}

# ---------------------------------------------------------------- Dashboard
@test "Dashboard: abre por IPC, sigue mapeado durante la animación de cierre y no sondea oculto" {
    f=$Q/modules/dashboard/Dashboard.qml
    grep -q 'readonly property bool open: Shell.dashboardOpen' "$f"
    # Se mantiene visible mientras la animación de cierre no terminó (si no, se corta el fundido).
    grep -q 'visible: open || progress > 0.001' "$f"
    # Handler IPC «dashboard.open(tab)».
    grep -q 'target: "dashboard"' "$f"
    grep -qE 'function open\(tab: int\)' "$f"
    # SysInfo solo se activa con el panel abierto y en su pestaña: no gasta CPU oculto.
    grep -q 'target: SysInfo; property: "active"; value: win.open && win.tab === 1' "$f"
}

# ---------------------------------------------------------------- ControlCenter
@test "ControlCenter: estado por Shell, luz nocturna delega en Shell y expone los tiles conocidos" {
    f=$Q/modules/controlcenter/ControlCenter.qml
    grep -q 'readonly property bool open: Shell.controlCenterOpen' "$f"
    # El tile de luz nocturna no toca Settings directo: pasa por Shell (que reinicia hyprsunset).
    grep -q 'case "night": Shell.toggleNightLight();' "$f"
    grep -q 'case "dnd": return Settings.notifications.dnd;' "$f"
    # La lista de tiles incluye los del plan.
    for t in dark dnd night game mode tiling dynamic kbd screenshot clipboard wallpapers; do
        grep -q "\"$t\"" "$f" || { echo "falta tile $t"; return 1; }
    done
}

# ---------------------------------------------------------------- Island
@test "Island: cede al dashboard y al reloj de escritorio, se oculta en pantalla completa y refleja flashes" {
    f=$Q/modules/island/Island.qml
    grep -q 'readonly property bool yieldToDashboard: Shell.dashboardOpen' "$f"
    grep -q 'yieldToDesktopClock: mode === "idle" && Shell.desktopClockVisibleOn' "$f"
    # No se muestra sobre una ventana a pantalla completa ni cuando cede al dashboard.
    grep -q 'visible: enabled_ && !(Wm.active?.fullscreen ?? false) && !yieldToDashboard' "$f"
    # Reacciona a volumen, brillo y modo juego.
    grep -q 'target: Audio; function onChanged()' "$f"
    grep -q 'target: Brightness; function onChanged()' "$f"
    grep -q 'target: Shell; function onGameModeChanged()' "$f"
    # IPC de demostración (para el tour de bienvenida).
    grep -qE 'function demo\(kind: string, level: real\)' "$f"
}

# ---------------------------------------------------------------- StoreWindow
@test "StoreWindow: al cerrarse corta todos los procesos y guarda contra doble acción" {
    f=$Q/modules/store/StoreWindow.qml
    grep -q 'Component.onDestruction:' "$f"
    for p in opProc catalogProc detailProc refreshProc; do
        grep -q "if ($p.running) $p.running = false;" "$f" || { echo "no corta $p"; return 1; }
    done
    # No se lanza otra acción mientras hay una en curso ni sin app seleccionada.
    grep -q 'if (opBusy || !app) return;' "$f"
}
