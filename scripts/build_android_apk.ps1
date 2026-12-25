param(
  [ValidateSet("debug", "release")]
  [string]$Mode = "release"
)

$ErrorActionPreference = "Stop"

flutter pub get
flutter build apk "--$Mode"
