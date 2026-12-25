# AYReader Agent Info

## Current Status
- **Type:** Flutter Windows Desktop eBook Reader.
- **Formats:** EPUB, PDF, FB2, TXT, DOCX.
- **Storage:** Library metadata stored in `%APPDATA%\library.json`. Books are not copied; paths are stored.
- **Auto-Scan:** Scans Downloads, Documents, Desktop, and D:\ on startup for supported files.

## Project Structure
- `lib/main.dart`: App bootstrap and ProviderScope setup.
- `lib/core/`: Shared theme and dialog utilities.
- `lib/features/library/models/`: Book and library state models.
- `lib/features/library/providers/`: Riverpod library persistence and filter providers.
- `lib/features/library/screens/`: Library UI and auto-scan logic.
- `lib/features/reader/screens/`: Reading views for different formats.
- `lib/services/document_parser.dart`: Document parsing logic.

## Instructions
- **Do not run the application (`flutter run`) unless explicitly instructed by the user.**
- Running multiple instances or running during build/asset generation can cause "AssetManifest.bin" errors or file locks.
- Always check for existing `flutter run` processes if issues occur.

## Planned / Next Steps
- Settings screen for auto-scan folder customization.
- UI button for manual library refresh/rescan.
- Support for MOBI, AZW3, DJVU, CBZ, CBR.
- Book cover extraction and display.
- Reading features: Read aloud (TTS), Translation, Split view.
- Highlighting and quotes management.
