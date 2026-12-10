# PowerA Utilities

A Swift menu bar utility for the PowerA wireless GameCube-style controller. When macOS detects it over Bluetooth as **Lic Pro Controller**, the app sets the Player 1 light to stay on. The dot in the menu bar icon fills in when the controller confirms the change.

## Build and run

Requires macOS 13 or later and the Xcode Command Line Tools.

```sh
./build.sh
open "dist/PowerA Utilities.app"
```

The build generates the icons and signs the app locally. You can move **PowerA Utilities.app** to your Applications folder.

## Use

Open the app and connect the controller in Bluetooth settings. The app also applies the setting if the controller is already connected. Click the menu bar icon to see the connection status and the four controller LEDs. Use **Set Player 1 Light** to apply the setting again.
