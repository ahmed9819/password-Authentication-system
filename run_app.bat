@echo off
set PATH=%PATH%;c:\tools\masm\masm
echo Assembling and linking auth.asm...
ml.exe auth.asm
if errorlevel 1 goto err
echo Running auth.exe...
auth.exe
exit
:err
echo Assembly or Linking failed!
pause
exit
:end
