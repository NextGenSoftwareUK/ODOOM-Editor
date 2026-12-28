# Ultimate Doom Builder

## System requirements
- 2.4 GHz CPU or faster (multi-core recommended)
- Windows 7, 8, 10, or 11
- Graphics card with OpenGL 3.2 support

### Required software on Windows
- [Microsoft .Net Framework 4.7.2](https://dotnet.microsoft.com/download/dotnet-framework/net472)

## Building on Linux

__Note:__ this is experimental. None of the main developers are using Linux as a desktop OS, so you're pretty much on your own if you encounter any problems with running the application.

### Manual build

These instructions are for Debian-based distros and were tested with Ubuntu 24.04 LTS and Arch.

- Install Mono
  - **Ubuntu:** The `mono-complete` package from the Debian repo doesn't include `msbuild`, so you have to install `mono-complete` by following the instructions on the Mono project's website: https://www.mono-project.com/download/stable/#download-lin
  - **Arch:** mono (and msbuild which is also required) is in the *extra/* repo, which is enabled by default. `sudo pacman -S mono mono-msbuild`
- Install additional required packages
  - **Ubuntu:** `sudo apt install make g++ git libx11-dev libxfixes-dev mesa-common-dev`
  - **Arch:** `sudo pacman -S base-devel`
    - If you're using X11 display manager you may need to install these packages: `libx11 libxfixes`
    - If you are not using the proprietary nvidia driver you may need to install `mesa`
- Go to a directory of your choice and clone the repository (it'll automatically create an `UltimateDoomBuilder` directory in the current directory): `git clone https://github.com/UltimateDoomBuilder/UltimateDoomBuilder.git`
- Compile UDB: `cd UltimateDoomBuilder && make`
- Run UDB: `cd Build && ./builder`
- Alternatively, to compile UDB in debug mode:
  - Run `make BUILDTYPE=Debug` in the root project directory
  - This includes a debug output terminal in the bottom panel

### Flatpak build

The advantage of using Flatpak to build a package is that you do not need to install Mono directly into your system, since everything in the build process will be self-contained. This also means that this works on Linux distributions that do not have `msbuild` in their repository.

- To build UDB using Flatpak you need both **Flatpak** and **Flatpak Builder**. How they are installed depends on your distribution. For example on Debian-based distributions they can be installed using `sudo apt install flatpak flatpak-builder`. Check your distro's documentation for information on how to install them.
- Go to a directory of your choice and clone the repository (it'll automatically create an UltimateDoomBuilder directory in the current directory):
  ```
  git clone https://github.com/UltimateDoomBuilder/UltimateDoomBuilder.git
  ``` 
- Go to the cloned directory:
  ```
  cd UltimateDoomBuilder
  ```

- Build the Flatpak. This will also download all required dependencies:
  ```
  ./build_flatpak.sh
  ```

- This will create a file in the format `ultimatedoombuilder-<version>.flatpak` in the `Releases` directory. You can now install and run the Flatpak:

  ```
  flatpak install --user Releases/ultimatedoombuilder-<version>.flatpak
  flatpak run io.github.ultimatedoombuilder.ultimatedoombuilder
  ```
### Flatpak build using WSL2

You can also build the flatpak on Windows using WSL2.

#### Initial setup
- Create the instance. Requires entering a user name and password:
  ```powershell
  wsl --install Ubuntu-24.04 --name udb-flatpak-builder
  ```
- Install required Flatpak packages and clone the repository, then exit the insance. Requires entering the user password from the previous step:
  ```bash
  sudo apt update && sudo apt -y install flatpak flatpak-builder
  cd ~
  git clone https://github.com/UltimateDoomBuilder/UltimateDoomBuilder.git
  exit
  ```

#### Building the flatpak
- Update the repository and build the flatpak:
  ```powershell
  wsl --distribution udb-flatpak-builder --cd ~/UltimateDoomBuilder -- git pull `&`& ./build_flatpak.sh
  ```
- Get the flatpak from the UNC path `\\wsl.localhost\udb-flatpak-builder\home\$env:username\UltimateDoomBuilder\Releases`.
- Stop the instance (optional, it should shut itself down after some time):
  ```powershell
  wsl --terminate udb-flatpak-builder
  ```


# Links
- [Official thread link](https://forum.zdoom.org/viewtopic.php?f=232&t=66745)
- [Git builds at DRDTeam.org](https://devbuilds.drdteam.org/ultimatedoombuilder/) 

More detailed info can be found in the **editor documentation** (Refmanual.chm)


## Importing a map for editing

Choose **File → OGEditor: Import map as WAD**. Pick the source game in the file type list because several formats share the .map extension. Save the draft separately, then open the WAD and choose the level shown in the conversion report. The importer reads the output back and checks for sectors before replacing an existing draft.

The SDK has adapters for Quake I–III source maps, Doom 3, BUILD v7, Wolf3D and UDMF text. Compiled BSP files are unsupported. The older STAR commands still export object lists. The new importer approximates 3D geometry as 2D sectors. Review heights, overlapping rooms, materials, triggers and player starts, then rebuild nodes. Keep your source files.

Run `pwsh -File Tests/MapImportSmoke.ps1` to check a simple brush and player start through the three Quake readers and a UDMF text round trip. This fixture covers the shared source syntax. Full levels and the other formats need separate playtests.

## Creating quests in STARNET and OGEditor

Open the [STARNET Quest Builder](https://store.starnet.oasisomniverse.one/quest-builder) in a browser or choose **Open STARNET Quest Builder (WebView2)** in OGEditor. Both entry points use the web app. Sign in to save a draft. Use the same STARNET account and environment to reopen it. STARNET also has a separate OAPP Builder.

Use Quest Builder to define the story, objective order, rewards and cross-game events. Use the native **Quest Weaver** panel for map triggers. For example, the quest defines what opening a door means, and the map supplies the door tag. Configure Weaver with the STAR API serving the same STARNET environment. Select **Refresh quests** after saving, then select a quest to load its own objectives in order. The editor reads the public list and may not see private drafts. Writing a link requires a server providing POST /api/quests/{id}/bind-objective. The development server did not expose that route at last check. Weaver sends the current level name, so check the level matches the intended game before linking. Only the quest owner should write links. For development, supply a short-lived STAR bearer token through OGEDITOR_STAR_TOKEN in the editor process environment. The SDK sends it only to https://dev.api.starnet.oasisomniverse.one with automatic redirects disabled. Do not put tokens in maps, project files or source control.

## Exporting Rift portals for ODOOM and OQUAKE

Keep portal centres more than 80 horizontal map units apart, even across floors. Export checks the destination and trigger spacing before replacing the installed file. The game reads files up to 1 MiB.

Save your level before placing a portal. Open STAR → Open Portal Panel and choose a destination. Use a map ID such as e1m2 or MAP01. Zero destination coordinates use the normal spawn point. OURWORLD opens the signed-in avatar's Rift story on the Windows map. It cannot move a GPS location or grant a key.

For example, a project named Rift.wad with two levels saves work in Rift.portals/oasis_MAP01.json and Rift.portals/oasis_MAP02.json. The files live beside the archive in its own project folder. Keep these files with the map when sharing the project.

1. Select **Place portal at cursor** and click on the map. Save the level.
2. Select **Export level portals** and choose the directory containing the source game's executable. The game reads oasis_MAP01.json for MAP01, regardless of the archive name. Export each level separately. One installed file applies to every archive that uses that same level ID.
3. Launch through the HUB with matching OGEngineClient builds. Load the level again after exporting. Start outside the marker, walk at least 64 map units away, then enter its 40-unit radius. The current trigger checks horizontal distance only. Avoid placing markers on vertically stacked floors.
4. Check the destination and the quest objective separately. A teleport alone does not prove that the player earned the required key.

Older versions wrote a single oasis_Rift.json beside Rift.wad. Keep a backup. If it belongs only to MAP01, copy it into Rift.portals as oasis_MAP01.json before adding new portals. For mixed archives, re-place each portal on its correct level. Check the links again after reordering things or changing their indices. Export matches markers by their editor index and uses current positions.

## Native editor integration

The player keeps one identity and adventure across engines. STARNET owns quest definitions. Native editors own their geometry and coordinates. OGEditor links the two through OGAdventure and IOGEditorHost. The Hub handles transitions and OGEngineClient carries shared progress. A map marker cannot grant a reward by itself.

Try the example with an original Quake source file named rift.map and a new output directory.

    pwsh -File Tools/Export-QuakeDraft.ps1 Tools/rift.example.json OQUAKE ./rift.map ./draft
    pwsh -File Tests/NativeAdventureSmoke.ps1

Edit Tools/rift.example.json in a copy. Match Game and Level exactly to the selected game and source filename stem. Set X, Y and Z in each game's local units. Portal.Destination references an Arrival ID in the same document. Regenerate from the original when coordinates change. Keep the JSON alongside source control. Reimport of edits to generated entities is pending.

The example produces rift.map and oasis_rift.json. The Quake I–III adapter appends native pickups and info_null editor markers. The sidecar supplies horizontal portal triggers. Compile the map separately and install the sidecar with the matching runtime. Verify arrival and inventory in both games. Doom shells become native Quake shells with the original catalog ID retained in source. This is an equivalent pickup, not a port of weapon logic. Unsupported items and objective scripts fail explicitly. Objective records carry Quest and Objective GUIDs plus TriggerType and TriggerValue for hosts supporting those events. Never run arbitrary script text from an imported adventure.

### OQUAKE quest locations

The sample also generates oasis_rift.objectives.json. Replace the sample Quest and Objective IDs with your own STAR IDs and bind that objective to OQUAKE, rift, ThingTag 17. Install the generated objective file beside the matching OGEngineClient runtime. The game checks the local player's position within 40 map units in three dimensions while the quest is tracked and in progress. Place the marker at player height. Keep a portal at least 80 units away so entering it cannot interrupt the objective. This location check is currently for local OQUAKE sessions, excluding demo playback. It does not verify remote multiplayer movement.
