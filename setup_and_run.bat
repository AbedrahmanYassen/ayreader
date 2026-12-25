@echo off
cd /d "%~dp0"
call flutter config --enable-windows-desktop
call flutter create --platforms=windows --project-name ayreader . || goto :fail
if exist test\widget_test.dart del test\widget_test.dart
copy /y assets\app_icon.ico windows\runner\resources\app_icon.ico
powershell -NoProfile -Command "$f='windows\runner\main.cpp';(Get-Content $f) -replace 'L\"ayreader\"','L\"AYReader\"' | Set-Content $f"
call flutter pub get || goto :fail
call flutter run -d windows || goto :fail
exit /b 0
:fail
echo Setup failed. Copy the error above.
pause
