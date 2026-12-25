# Companions and garden

Luna, Miso, Maple and Pip are the approved original soft clay characters. The
untouched artwork is in `tool/pets/original` and is not shipped.

- `rig/`: each character cut into layers (`.webp`) with its mesh and landmarks
  (`.json`), moved by `lib/features/pet/rig/pet_rig_engine.dart`.
- `still/`: the same artwork at 512 px, for pickers, for the moment before a rig
  has loaded, and in case one cannot be read.
- `garden/`: plants in three stages of growth, 24 found things and a few props,
  rendered in the same clay. `GardenArt` draws simple versions without them.
