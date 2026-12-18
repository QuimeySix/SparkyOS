# relevar-pc.ps1 - Relevamiento de la PC antes de instalar Linux.
# SOLO LEE: no cambia nada del sistema. Escribe un reporte en el Escritorio.
# Uso (PowerShell, no hace falta admin):
#   powershell -ExecutionPolicy Bypass -File .\relevar-pc.ps1

$reporte = Join-Path ([Environment]::GetFolderPath('Desktop')) 'relevamiento-pc.txt'
$out = New-Object System.Collections.Generic.List[string]
function Seccion($t) { $out.Add(''); $out.Add("=== $t ===") }

Seccion 'CPU'
Get-CimInstance Win32_Processor | ForEach-Object {
    $out.Add("$($_.Name) | $($_.NumberOfCores) nucleos / $($_.NumberOfLogicalProcessors) hilos")
}

Seccion 'GPU'
Get-CimInstance Win32_VideoController | ForEach-Object {
    $out.Add("$($_.Name) | driver $($_.DriverVersion)")
}

Seccion 'RAM'
$ram = (Get-CimInstance Win32_PhysicalMemory | Measure-Object Capacity -Sum).Sum / 1GB
$out.Add("{0:N0} GB" -f $ram)

Seccion 'Discos'
Get-PhysicalDisk | ForEach-Object {
    $out.Add("{0} | {1} | {2:N0} GB" -f $_.FriendlyName, $_.MediaType, ($_.Size / 1GB))
}
Seccion 'Particiones'
Get-Volume | Where-Object DriveLetter | ForEach-Object {
    $out.Add("{0}: {1} | {2} | libre {3:N0} de {4:N0} GB" -f $_.DriveLetter, $_.FileSystemLabel, $_.FileSystem, ($_.SizeRemaining / 1GB), ($_.Size / 1GB))
}

Seccion 'Arranque'
try { $sb = Confirm-SecureBootUEFI; $out.Add("Secure Boot: $sb") } catch { $out.Add('Secure Boot: no se pudo leer (requiere admin o BIOS legacy)') }
$tpm = (Get-CimInstance -Namespace root\cimv2\security\microsofttpm -ClassName Win32_Tpm -ErrorAction SilentlyContinue)
$out.Add("TPM presente: $([bool]$tpm)")
$out.Add('BitLocker: revisar en Configuracion > Privacidad y seguridad > Cifrado del dispositivo')

Seccion 'Juegos de Steam'
$steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
if ($steam) {
    $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
    $libs = @($steam) + (Select-String -Path $vdf -Pattern '"path"\s+"(.+)"' -ErrorAction SilentlyContinue | ForEach-Object { $_.Matches[0].Groups[1].Value -replace '\\\\', '\' })
    foreach ($lib in ($libs | Select-Object -Unique)) {
        $out.Add("Biblioteca: $lib")
        Get-ChildItem (Join-Path $lib 'steamapps\appmanifest_*.acf') -ErrorAction SilentlyContinue | ForEach-Object {
            $n = (Select-String -Path $_.FullName -Pattern '"name"\s+"(.+)"').Matches[0].Groups[1].Value
            $out.Add("  - $n")
        }
    }
} else { $out.Add('Steam no encontrado') }

Seccion 'Juegos de Epic'
$epic = 'C:\ProgramData\Epic\EpicGamesLauncher\Data\Manifests'
if (Test-Path $epic) {
    Get-ChildItem "$epic\*.item" | ForEach-Object {
        $j = Get-Content $_.FullName -Raw | ConvertFrom-Json
        $out.Add("  - $($j.DisplayName) | $($j.InstallLocation)")
    }
} else { $out.Add('Epic no encontrado') }

$out | Set-Content -Encoding UTF8 $reporte
Write-Host "Listo: $reporte"
