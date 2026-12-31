# Languang Campus Unreal

Unreal Engine 5.5.x flagship client for the Languang Middle School R2 digital twin.

## Current scaffold

- `FR2CoordinateConfig` preserves the R2 pixel-to-world conversion constants.
- `UR2CoordinateSubsystem` exposes Blueprint and C++ conversion functions.
- `ALanguangCampusWorld` is the world-level integration point for future World Partition/Data Layers.
- `ALanguangCampusGameMode` is the minimal runtime entry point.

## R2 coordinate and aerial pose contract

R2/glTF stores a right-handed Y-up point as `(x, y, z)` in meters, where
`+x` is east, `+z` is south, and `+y` is up. Unreal stores centimeters in a
Z-up world, so the exact conversion is

```text
UE centimeters = (R2.x, R2.z, R2.y) * 100
R2 pixels      = (UE.x / 100 / metresPerPixel + originPxX,
                  UE.y / 100 / metresPerPixel + originPxZ,
                  UE.z / 100 / uniformScale)
```

`UR2CoordinateSubsystem::AerialPoseToWorldTransform` follows
`godot-campus/scripts/aerial_sync.gd`. It computes the inverse of the
Rodrigues-plus-translation transform, applies `diag(1,-1,-1)`, changes the
world axes to Unreal, converts the meter translation to centimeters, and converts focal length with
`FOV = 2 * atan(225 / focal)` in degrees. The camera-local basis conversion is
included so the handedness change still produces a proper Unreal rotation.

`UR2TruthDataSubsystem` loads `lab/R2/layout.json`,
`lab/R2/registration.json`, `lab/R2/航拍相机.json`, and
`walk-src/r2-trees-data.json`. It rejects cardinalities other than 21 shots,
5,143 poses, and 698 trees.

The UE-independent GTA state transitions live in `Source/LanguangCampus/Public/CampusCoreMath.h`.
They are used by `UCampusGtaVStateSubsystem` and by the standalone test:

```text
python3 unreal-campus/Tests/verify_r2.py
g++ -std=c++20 -Iunreal-campus/Source/LanguangCampus/Public \
  unreal-campus/Tests/CampusCoreMathTests.cpp -o /tmp/campus-core-tests
/tmp/campus-core-tests
```

Large models, videos and cooked output stay outside Git. They are downloaded by the remote build workflow from GitHub Releases or Actions Artifacts.

## Current build boundary

The Unreal directory currently contains the C++ scaffold only. It does not yet contain an imported `.umap` startup map or `.uasset` versions of the GLB release assets. The workflow downloads source files into the runner's temporary directory, but an Unreal importer step still needs to be added before Windows or Android packaging can be treated as release-ready. The local machine used for this checkout does not have Unreal Engine 5.5 installed, so native Cook and Package results have not been claimed here.
