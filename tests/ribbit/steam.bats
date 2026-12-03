#!/usr/bin/env bats
# ribbit steam dgpu (Task 5).
load helpers

setup() {
    setup_ribbit; fixture_sistema
    export HOME="$BATS_TEST_TMPDIR/home"
    ST="$HOME/.local/share/Steam"; mkdir -p "$ST"
    cp -r "$BATS_TEST_DIRNAME/fixtures/steam/." "$ST/"
    sed -i "s|STEAMROOT|$ST|" "$ST/steamapps/libraryfolders.vdf"
    LC="$ST/userdata/12345678/config/localconfig.vdf"
}

# LaunchOptions de un appid tras ejecutar.
lo() {
    python3 -c 'import sys,vdf
d=vdf.load(open(sys.argv[1], encoding="utf-8"))
a=d["UserLocalConfigStore"]["Software"]["Valve"]["Steam"]["apps"]
print(a.get(sys.argv[2], {}).get("LaunchOptions", "<sin entrada>"))' "$LC" "$1"
}

@test "con Steam abierto sale 1 sin tocar nada" {
    export STUB_RUNNING="steam"
    antes=$(sha256sum < "$LC")
    run "$RIBBIT" steam dgpu
    [ "$status" -eq 1 ]
    [ "$(sha256sum < "$LC")" = "$antes" ]
}

@test "tabla de casos de LaunchOptions" {
    run "$RIBBIT" steam dgpu
    echo "$output"
    [ "$status" -eq 0 ]
    [ "$(lo 10)" = "ranitax-dgpu-run %command%" ]
    [ "$(lo 20)" = "ranitax-dgpu-run %command% -novid" ]
    [ "$(lo 30)" = "ranitax-dgpu-run %command% -novid" ]
    [ "$(lo 40)" = "VAR=1 ranitax-dgpu-run %command%" ]
    [ "$(lo 50)" = "prime-run %command%" ]
    # instalado sin entrada en localconfig: se crea
    [ "$(lo 60)" = "ranitax-dgpu-run %command%" ]
    # no instalado: no se toca; herramientas de Steam: no se tocan
    [ "$(lo 999)" = "-desinstalado" ]
    [ "$(lo 1628350)" = "<sin entrada>" ]
}

@test "conserva el resto del archivo" {
    run "$RIBBIT" steam dgpu
    grep -q '"PersonaName"' "$LC"
    grep -q '"Playtime"' "$LC"
    grep -q '"SmallMode"' "$LC"
}

@test "una segunda ejecución no cambia nada (idempotencia)" {
    run "$RIBBIT" steam dgpu
    uno=$(sha256sum < "$LC")
    run "$RIBBIT" steam dgpu
    [ "$status" -eq 0 ]
    [ "$(sha256sum < "$LC")" = "$uno" ]
}

@test "crea la copia de seguridad antes de cambiar" {
    orig=$(sha256sum < "$LC")
    run "$RIBBIT" steam dgpu
    b=$(ls "$LC".ribbit-* | head -1)
    [ -n "$b" ]
    [ "$(sha256sum < "$b")" = "$orig" ]
}

@test "el resultado se vuelve a leer con vdf sin error" {
    run "$RIBBIT" steam dgpu
    python3 -c 'import sys,vdf; vdf.load(open(sys.argv[1], encoding="utf-8"))' "$LC"
}

@test "sin NVIDIA no modifica nada y sale 0" {
    sin_nvidia
    antes=$(sha256sum < "$LC")
    run "$RIBBIT" steam dgpu
    [ "$status" -eq 0 ]
    [ "$(sha256sum < "$LC")" = "$antes" ]
    ! ls "$LC".ribbit-* 2>/dev/null || false
}

@test "--quiet no imprime nada si todo va bien" {
    run "$RIBBIT" steam dgpu --quiet
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "sin Steam instalado sale 0" {
    rm -rf "$ST"
    run "$RIBBIT" steam dgpu
    [ "$status" -eq 0 ]
}

@test "steam sin subcomando válido sale 2" {
    run "$RIBBIT" steam
    [ "$status" -eq 2 ]
}

@test "localconfig con claves repetidas no se modifica (no se pierden datos)" {
    printf '"UserLocalConfigStore"\n{\n\t"x"\t"1"\n\t"x"\t"2"\n\t"Software"\n\t{\n\t}\n}\n' > "$LC"
    antes=$(sha256sum < "$LC")
    run "$RIBBIT" steam dgpu
    [[ $output == *"claves repetidas"* ]]
    [ "$(sha256sum < "$LC")" = "$antes" ]
}
