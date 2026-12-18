# SparkyOS

ISO propia de Leo: CachyOS (KDE Plasma) + kit gamer + estilo minimalista ámbar.

- `construir.sh`: compila la ISO dentro de Arch (WSL2 o Arch real). Uso: `bash construir.sh /mnt/d/carpeta-salida`.
- `overlay/`: lo que se agrega a la receta oficial de CachyOS (CachyOS-Live-ISO).
  - `sparky-calamares-hook`: suma un paso al instalador que copia el kit al sistema instalado.
  - `sparky-bienvenida`: en el primer inicio de sesión abre una terminal y corre `post-instalacion.sh`.
  - `fondo-sparky.png`: fondo de pantalla.

Instalar: grabar la ISO en un pendrive (Rufus en modo DD, o Ventoy), arrancar, "Install CachyOS".
El instalador es online: baja paquetes frescos, así que hace falta internet.
Si el paso extra no se pudo enganchar, el kit está en el pendrive en /usr/local/share/sparky.

## Compilar en GitHub (sin instalar nada)

Pestaña **Actions** > "Compilar ISO de SparkyOS" > **Run workflow**. Tarda alrededor de una hora.
Al terminar, la ISO aparece abajo de todo en esa ejecución, en "Artifacts" (se descarga como .zip).
