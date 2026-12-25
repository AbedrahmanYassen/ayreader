# AYReader (Windows)
Needs: Flutter (stable), Visual Studio with "Desktop development with C++", and Windows Developer Mode on (required for plugins).

Run: double-click `setup_and_run.bat`. It generates the `windows/` folder, sets the icon and starts the app.
Release build: `flutter build windows` (output in build\windows\x64\runner\Release; ship the whole folder).

Formats: EPUB, PDF, FB2, TXT, DOCX. Text books are read as text only (no images or rich styling).
Reader: select text and right-click to save a quote. Keys: arrows / PageUp / PageDown scroll, Esc goes back.
Books are not copied; the library stores their paths in %APPDATA%.

Not yet: MOBI/AZW3, DJVU, DOC/RTF/ODT, CBZ/CBR, covers, read aloud, translation, split view.
