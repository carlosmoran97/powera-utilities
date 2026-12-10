# PowerA Utilities

Utilidad de barra de menús escrita en Swift para el mando inalámbrico PowerA estilo GameCube. Cuando el mando se conecta por Bluetooth y aparece como **Lic Pro Controller**, la app fija la luz del jugador 1. El punto del ícono se rellena cuando el mando confirma el cambio.

## Compilar y abrir

Requiere macOS 13 o posterior y las herramientas de línea de comandos de Xcode.

```sh
./build.sh
open "dist/PowerA Utilities.app"
```

La compilación genera los íconos y firma la app localmente. Para conservarla, puedes mover **PowerA Utilities.app** a Aplicaciones.

## Usar

Abre la app y conecta el mando desde los ajustes de Bluetooth. La app aplica el cambio también si el mando ya está conectado. Pulsa el ícono de la barra de menús para ver el estado de la conexión y las cuatro luces en el panel. Puedes repetir el ajuste con **Volver a fijar la luz**.
