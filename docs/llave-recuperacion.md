# Llave de firma de `[ranitax]`: recuperación y rotación

La llave `RanitaxOS Packaging <packaging@ranitaxos.invalid>` (ed25519) firma todos los paquetes y la base de datos
de `[ranitax]`. Su huella está en `keys/FINGERPRINT`.

| Qué | Dónde | ¿En git? |
|---|---|---|
| Llavero privado | WSL: `~/.ranitax/gnupg` (usuario `builder`) | No |
| Contraseña | WSL: `~/.ranitax/passphrase` (modo 600) | No |
| Copia de la privada (cifrada con la contraseña) | Windows: `%USERPROFILE%\Desktop\RanitaxOS-backup\ranitax-private-<fecha>.gpg` | No |
| Llave pública, `ranitax-trusted`, `ranitax-revoked` | `pkgs/ranitax-keyring/` | Sí |
| Huella | `keys/FINGERPRINT` | Sí |

**La copia no sirve sin la contraseña.** Guarda la contraseña fuera del PC (gestor de contraseñas o papel).
Para verla, en una terminal de Windows:

```
wsl -d archlinux -u builder -- cat ~/.ranitax/passphrase
```

## Restaurar la llave (WSL reinstalado o `~/.ranitax` perdido)

1. Preparar WSL: `wsl -d archlinux -u root -- bash scripts/wsl-bootstrap.sh`.
2. Dentro de WSL, como `builder`, desde la raíz del repositorio:
   ```bash
   install -d -m 700 ~/.ranitax ~/.ranitax/gnupg
   printf '%s' 'LA-CONTRASEÑA' > ~/.ranitax/passphrase && chmod 600 ~/.ranitax/passphrase
   export GNUPGHOME=~/.ranitax/gnupg
   gpg --batch --pinentry-mode loopback --passphrase-file ~/.ranitax/passphrase \
       --import "/mnt/c/Users/$WINUSER/Desktop/RanitaxOS-backup/ranitax-private-<fecha>.gpg"
   echo "$(cat keys/FINGERPRINT):6:" | gpg --import-ownertrust
   bash scripts/gpg-key.sh        # reexporta lo público e importa la llave en el llavero de pacman
   ```
   (`$WINUSER` = tu carpeta de usuario de Windows.)
3. Comprobar: `bash scripts/build-repo.sh && bats tests/repo/test_repo.bats`.

## Rotar la llave (comprometida, perdida sin copia o por renovación)

1. Apartar la llave vieja: `mv ~/.ranitax ~/.ranitax-vieja` (si todavía existe).
2. Anotar la huella vieja: `VIEJA=$(cat keys/FINGERPRINT)`.
3. Crear la nueva: `bash scripts/gpg-key.sh` (genera llave, contraseña, copia y `keys/FINGERPRINT` nuevos).
4. En `pkgs/ranitax-keyring/`:
   - `ranitax-revoked`: añadir la huella vieja (`echo "$VIEJA" >> ranitax-revoked`);
   - subir `pkgver` (fecha del día), ejecutar `updpkgsums`.
5. Borrar el estado y reconstruir todo firmado con la nueva: `rm -f out/.built-state && sudo rm -rf /srv/ranitax-repo &&
   bash scripts/build-repo.sh`.
6. Los sistemas ya instalados solo confían en la llave vieja, así que no pueden verificar nada firmado con la nueva:
   - **Renovación (la vieja es segura)**: el `.sig` de ese `ranitax-keyring` debe llevar las dos firmas (importar la
     privada vieja en `~/.ranitax/gnupg` y volver a firmarlo con `gpg --detach-sign -u <huella-nueva> -u $VIEJA`).
     Publicar primero solo ese paquete; tras instalarlo, los sistemas confían en la nueva y aceptan lo demás.
     Este paso no está probado todavía: hacerlo primero en la VM.
   - **Compromiso (la vieja no es fiable)**: no firmar nada más con la vieja. En cada sistema, importar la nueva a mano,
     comprobando la huella por un canal aparte (no el mismo repositorio):
     `sudo pacman-key --add ranitax.gpg && sudo pacman-key --lsign-key <huella-nueva>`, y después `ribbit update`.
