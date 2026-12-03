#!/usr/bin/env bats
# ribbit firewall y anticheat (Task 5).
load helpers

setup() { setup_ribbit; }

@test "firewall allow Foo inexistente sale 1" {
    run "$RIBBIT" firewall allow Foo
    [ "$status" -eq 1 ]
    [[ $output == *"LocalSend"* ]]
    ! called "ufw allow" || false
}

@test "firewall allow LocalSend llama ufw allow" {
    run "$RIBBIT" firewall allow LocalSend
    [ "$status" -eq 0 ]
    called "ufw allow LocalSend"
}

@test "firewall sin perfil sale 2" {
    run "$RIBBIT" firewall allow
    [ "$status" -eq 2 ]
    run "$RIBBIT" firewall abrir x
    [ "$status" -eq 2 ]
}

@test "anticheat muestra estado y anticheat en español" {
    export STUB_CURL_BODY="$BATS_TEST_DIRNAME/fixtures/anticheat/games.json"
    run "$RIBBIT" anticheat halo
    [ "$status" -eq 0 ]
    [[ $output == *"Halo: The Master Chief Collection"*"Funciona"*"Easy Anti-Cheat"* ]]
    [[ $output == *"Halo Infinite"*"Roto"* ]]
    run "$RIBBIT" anticheat VALORANT
    [[ $output == *"Bloqueado"*"Vanguard"* ]]
}

@test "anticheat sin coincidencias sale 1; sin red sale 1; sin juego sale 2" {
    export STUB_CURL_BODY="$BATS_TEST_DIRNAME/fixtures/anticheat/games.json"
    run "$RIBBIT" anticheat zzzz
    [ "$status" -eq 1 ]
    export STUB_NET=fail
    run "$RIBBIT" anticheat halo
    [ "$status" -eq 1 ]
    run "$RIBBIT" anticheat
    [ "$status" -eq 2 ]
}
