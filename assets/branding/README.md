# RiseRep branding

Original supplied artwork is kept as JPEG in this directory. Native PNG sizes are generated without redesigning the logo.

Regenerate from the project root on Windows:

    powershell -NoProfile -ExecutionPolicy Bypass -File tools/generate-branding.ps1

The launcher uses app_icon.jpg. Startup screens use startup_logo.jpg on white because the supplied JPEG has no alpha channel. Android adaptive icons and Android 12+ startup images include mask padding. iOS catalogs are prepared; an iOS build still needs macOS/Xcode and platform implementation.
