#!/usr/bin/env bats
# Task 2: repositorio [ranitax] firmado y ranitax-keyring.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/repo/test_repo.bats
# Requiere haber ejecutado antes: scripts/gpg-key.sh y scripts/build-repo.sh --testing

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    export GNUPGHOME="$HOME/.ranitax/gnupg"
    FPR=$(cat keys/FINGERPRINT 2>/dev/null || true)
}

@test "la base del repo está firmada" {
    [ -f out/repo/ranitax.db.sig ]
    run gpg --verify out/repo/ranitax.db.sig out/repo/ranitax.db
    [ "$status" -eq 0 ]
    [[ $output == *"$FPR"* ]]
}

@test "cada paquete tiene firma válida" {
    shopt -s nullglob
    pkgs=(out/repo/*.pkg.tar.zst)
    [ "${#pkgs[@]}" -gt 0 ]
    for p in "${pkgs[@]}"; do
        run pacman-key --verify "$p.sig" "$p"
        [ "$status" -eq 0 ] || { echo "firma inválida: $p"; return 1; }
    done
}

@test "pacman instala ranitax-keyring con SigLevel Required" {
    grep -A2 '^\[ranitax\]' scripts/chroot-pacman.conf | grep -q 'SigLevel = Required'
    tmp=$(mktemp -d)
    sudo mkarchroot -C scripts/chroot-pacman.conf "$tmp/root" base >/dev/null
    sudo install -m644 /etc/pacman.d/cachyos-mirrorlist "$tmp/root/etc/pacman.d/cachyos-mirrorlist"
    run sudo arch-nspawn -C scripts/chroot-pacman.conf "$tmp/root" \
        --bind-ro="$PWD/out/repo:/srv/ranitax-repo" pacman -Sy --noconfirm ranitax-keyring
    sudo rm -rf "$tmp"
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "la copia de la llave existe fuera de git" {
    winprofile=$(wslpath "$(cmd.exe /c 'echo %USERPROFILE%' 2>/dev/null | tr -d '\r')")
    compgen -G "$winprofile/Desktop/RanitaxOS-backup/ranitax-private-*.gpg" >/dev/null
    run bash -c "git ls-files keys/ | grep -v '^keys/FINGERPRINT$'"
    [ -z "$output" ]
    git ls-files --error-unmatch keys/FINGERPRINT
}

@test "--testing produce repo-testing firmado y el repo normal no contiene testkit" {
    [ -f out/repo-testing/ranitax-testing.db.sig ]
    run gpg --verify out/repo-testing/ranitax-testing.db.sig out/repo-testing/ranitax-testing.db
    [ "$status" -eq 0 ]
    run bash -c "ls out/repo | grep -E '^ranitax-(testkit|break)-'"
    [ "$status" -ne 0 ]
}
