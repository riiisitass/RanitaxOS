# RanitaxOS: arnés de VirtualBox para probar la ISO (Task 11). Se ejecuta en Windows (PowerShell 5.1+).
# Uso:  powershell -ExecutionPolicy Bypass -File vm\vm.ps1 <acción> [argumento]
#
#   create            crea la VM RanitaxOS-test (EFI, 4 vCPU, 6144 MB, VMSVGA 128 MB, NAT 2222 -> 22)
#                     Sin 3D: con 3D, VirtualBox se cae dentro del driver AMD del anfitrión (amdxx64.dll) al abrir apps.
#   fakewin           crea (en WSL) el disco de 40 GB con un Windows falso y lo conecta como disco de la VM
#   pantalla          deja la VM a 1920x1080, escala 1 y pantalla completa (como el portátil real)
#   boot [iso]        mete la ISO (por defecto la más nueva out\ranitaxos-*-test-x86_64.iso) y arranca la VM
#   shot <nombre>     captura de pantalla en out\shots\<AAAA-MM-DD>\<nombre>.png (una carpeta por día)
#   ssh "<cmd>"       ejecuta un comando en la VM (usuario: liveuser o, con -User, el del sistema instalado)
#   push <archivo>    copia un archivo al HOME del usuario en la VM
#   eject             saca la ISO (para arrancar el sistema instalado)
#   reset             reinicia la VM en frío
#   stop              apaga la VM
#   destroy           borra la VM y sus discos
#
# La llave SSH de pruebas es vm\ranitax-test (no está en git; la pública la instala ranitax-testkit, solo en ISOs -test).
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet('create', 'fakewin', 'pantalla', 'boot', 'shot', 'ssh', 'push', 'eject', 'reset', 'stop', 'destroy')]
    [string]$Action,
    [Parameter(Position = 1)]
    [string]$Arg,
    [string]$User = 'liveuser',
    [switch]$Gui
)
$ErrorActionPreference = 'Stop'

$Name = 'RanitaxOS-test'
$Repo = Split-Path -Parent $PSScriptRoot
$VBox = Join-Path $env:ProgramFiles 'Oracle\VirtualBox\VBoxManage.exe'
$VmDir = Join-Path $env:USERPROFILE "VirtualBox VMs\$Name"
$Disk = Join-Path $VmDir 'ranitax-disk.vdi'
$Port = 2222

function Invoke-VBox {
    & $VBox @args
    if ($LASTEXITCODE -ne 0) { throw "VBoxManage $($args -join ' ') falló ($LASTEXITCODE)" }
}

# Para llamadas que pueden fallar sin problema (p. ej. soltar un disco que no está): en PowerShell 5.1 la salida
# de error de un programa con ErrorActionPreference=Stop corta el script.
function Invoke-VBoxQuiet {
    $ErrorActionPreference = 'Continue'
    & $VBox @args 2>&1 | Out-Null
}

function Get-VmExists { (& $VBox list vms) -match "^`"$Name`"" }

# Pantalla igual a la del portátil real (1920x1080, escala 1): sin esto VirtualBox copia el 125 % de Windows
# (GUI/ScaleFactor 1.26) y la VM usa el tamaño de su ventana (~1523x732), así que todo se ve enorme.
# Pantalla completa (Host+F para salir) para que quepan los 1920x1080 sin reescalar.
function Set-VmPantalla {
    Invoke-VBox setextradata $Name GUI/ScaleFactor 1
    Invoke-VBox setextradata $Name GUI/Fullscreen true
    Invoke-VBox setextradata $Name GUI/LastGuestSizeHint '1920,1080'
    Invoke-VBox setextradata $Name VBoxInternal2/EfiGraphicsResolution 1920x1080
}

function Get-SshKey {
    # ssh rechaza llaves legibles por otros: se usa una copia con permisos solo para el usuario actual.
    $src = Join-Path $PSScriptRoot 'ranitax-test'
    if (-not (Test-Path $src)) { throw "Falta la llave privada $src" }
    $dir = Join-Path $env:LOCALAPPDATA 'RanitaxOS'
    $dst = Join-Path $dir 'ranitax-test'
    New-Item -ItemType Directory -Force $dir | Out-Null
    # Solo el usuario actual, con control total (para poder reemplazarla la próxima vez).
    if (Test-Path $dst) { icacls $dst /grant:r "$($env:USERNAME):(F)" | Out-Null }
    Copy-Item -Force $src $dst
    icacls $dst /inheritance:r /grant:r "$($env:USERNAME):(F)" | Out-Null
    return $dst
}

function Invoke-Ssh([string]$Cmd) {
    $key = Get-SshKey
    & ssh -i $key -p $Port -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 `
        -o LogLevel=ERROR "$User@127.0.0.1" $Cmd
    exit $LASTEXITCODE
}

switch ($Action) {
    'create' {
        if (Get-VmExists) { Write-Host "La VM $Name ya existe."; break }
        Invoke-VBox createvm --name $Name --ostype ArchLinux_64 --register --basefolder (Split-Path $VmDir)
        Invoke-VBox modifyvm $Name --firmware efi --cpus 4 --memory 6144 `
            --graphicscontroller vmsvga --accelerate3d off --vram 128 `
            --mouse usbtablet --usbxhci on --audio-enabled on --audio-controller hda --audio-driver default --audio-out on `
            --nic1 nat --natpf1 "ssh,tcp,127.0.0.1,$Port,,22"
        Invoke-VBox storagectl $Name --name SATA --add sata --controller IntelAhci --portcount 2 --bootable on
        Set-VmPantalla
        Write-Host "VM $Name creada. Siguiente: vm.ps1 fakewin"
    }
    'fakewin' {
        if (-not (Get-VmExists)) { throw "Primero: vm.ps1 create" }
        $tmp = Join-Path $Repo 'out\vm\fakewin.vdi'
        $wslRepo = (wsl -d archlinux -u builder -- wslpath -a ($Repo -replace '\\', '/')).Trim()
        wsl -d archlinux -u builder -- bash -c "cd '$wslRepo' && bash vm/fakewin.sh out/vm/fakewin.vdi"
        if ($LASTEXITCODE -ne 0) { throw "fakewin.sh falló" }
        Invoke-VBoxQuiet storageattach $Name --storagectl SATA --port 0 --device 0 --medium none
        if (Test-Path $Disk) { Invoke-VBoxQuiet closemedium disk $Disk --delete }
        New-Item -ItemType Directory -Force $VmDir | Out-Null
        Move-Item -Force $tmp $Disk
        Invoke-VBox internalcommands sethduuid $Disk
        Invoke-VBox storageattach $Name --storagectl SATA --port 0 --device 0 --type hdd --medium $Disk
        Write-Host "Disco con Windows falso conectado: $Disk"
    }
    'pantalla' {
        Set-VmPantalla
        Write-Host "VM $Name a 1920x1080 (escala 1, pantalla completa). Si está encendida: apágala y vuelve a arrancarla."
    }
    'boot' {
        $iso = $Arg
        if (-not $iso) {
            $iso = Get-ChildItem (Join-Path $Repo 'out') -Filter 'ranitaxos-*-test-x86_64.iso' |
                Sort-Object LastWriteTime | Select-Object -Last 1 -ExpandProperty FullName
            if (-not $iso) { throw "No hay ISO de prueba en out\ (COPY=1 TEST=1 bash scripts/build-iso.sh)" }
        }
        Invoke-VBox storageattach $Name --storagectl SATA --port 1 --device 0 --type dvddrive --medium (Resolve-Path $iso)
        Invoke-VBox modifyvm $Name --boot1 dvd --boot2 disk
        Set-VmPantalla
        $type = if ($Gui) { 'gui' } else { 'headless' }
        Invoke-VBox startvm $Name --type $type
    }
    'shot' {
        if (-not $Arg) { throw "Uso: vm.ps1 shot <nombre>" }
        $dir = Join-Path $Repo ('out\shots\' + (Get-Date -Format 'yyyy-MM-dd'))
        New-Item -ItemType Directory -Force $dir | Out-Null
        Invoke-VBox controlvm $Name screenshotpng (Join-Path $dir "$Arg.png")
        Write-Host (Join-Path $dir "$Arg.png")
    }
    'ssh' {
        if (-not $Arg) { throw 'Uso: vm.ps1 ssh "<comando>"' }
        Invoke-Ssh $Arg
    }
    'push' {
        if (-not $Arg) { throw "Uso: vm.ps1 push <archivo>" }
        $key = Get-SshKey
        & scp -i $key -P $Port -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR `
            $Arg "$User@127.0.0.1:"
        exit $LASTEXITCODE
    }
    'eject' {
        Invoke-VBox storageattach $Name --storagectl SATA --port 1 --device 0 --type dvddrive --medium emptydrive --forceunmount
        # Con la VM encendida modifyvm no se puede; el firmware EFI arranca igual desde el disco sin ISO.
        Invoke-VBoxQuiet modifyvm $Name --boot1 disk --boot2 none
    }
    'reset' { Invoke-VBox controlvm $Name reset }
    'stop' { Invoke-VBox controlvm $Name poweroff }
    'destroy' {
        if (Get-VmExists) {
            Invoke-VBoxQuiet controlvm $Name poweroff
            Start-Sleep 2
            Invoke-VBox unregistervm $Name --delete
        }
        Write-Host "VM $Name borrada."
    }
}
