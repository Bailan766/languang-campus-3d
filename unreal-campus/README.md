# Languang Campus Unreal

Unreal Engine 5.5.x flagship client for the Languang Middle School R2 digital twin.

## Current scaffold

- `FR2CoordinateConfig` preserves the R2 pixel-to-world conversion constants.
- `UR2CoordinateSubsystem` exposes Blueprint and C++ conversion functions.
- `ALanguangCampusWorld` is the world-level integration point for future World Partition/Data Layers.
- `ALanguangCampusGameMode` is the minimal runtime entry point.

Large models, videos and cooked output stay outside Git. They are downloaded by the remote build workflow from GitHub Releases or Actions Artifacts.

## Current build boundary

The Unreal directory currently contains the C++ scaffold only. It does not yet contain an imported `.umap` startup map or `.uasset` versions of the GLB release assets. The workflow downloads source files into the runner's temporary directory, but an Unreal importer step still needs to be added before Windows or Android packaging can be treated as release-ready. The local machine used for this checkout does not have Unreal Engine 5.5 installed, so native Cook and Package results have not been claimed here.
