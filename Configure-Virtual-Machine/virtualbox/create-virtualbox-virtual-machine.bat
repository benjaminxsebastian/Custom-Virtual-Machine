@ECHO OFF

REM // Copyright 2023 Benjamin Sebastian
REM // 
REM // Licensed under the Apache License, Version 2.0 (the "License");
REM // you may not use this file except in compliance with the License.
REM // You may obtain a copy of the License at
REM // 
REM //     http://www.apache.org/licenses/LICENSE-2.0
REM // 
REM // Unless required by applicable law or agreed to in writing, software
REM // distributed under the License is distributed on an "AS IS" BASIS,
REM // WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
REM // See the License for the specific language governing permissions and
REM // limitations under the License.

SET invalidArgument=
IF [%~1] EQU [] SET "invalidArgument=true"
IF [%~2] EQU [] SET "invalidArgument=true"
IF [%~3] EQU [] SET "invalidArgument=true"
IF [%~4] EQU [] SET "invalidArgument=true"
IF [%~5] EQU [] SET "invalidArgument=true"
IF [%~6] EQU [] SET "invalidArgument=true"
IF [%~7] EQU [] SET "invalidArgument=true"
IF [%~8] EQU [] SET "invalidArgument=true"
IF [%invalidArgument%] NEQ [] (
    ECHO:
    ECHO Usage: create-virtualbox-virtual-machine [Virtual Machine Name] [Temporary Directory] [Memory Size In GB] [Hard Drive Size In GB] [Adudio Driver] [Audio Controller] [Login User Name] [Login User Password] [Path to Customized Install ISO]
    SET invalidArgument=
    EXIT /B 11001
)

SETLOCAL ENABLEDELAYEDEXPANSION
    SET "virtualMachineName=%~1"
    SET "virtualMachineDirectory=!USERPROFILE!\VirtualBox VMs"
    SET "dateToday=!DATE%:~4!"
    SET "dateToday=%dateToday: =%"
    SET "dateToday=%dateToday:/=%"
    SET "timeNow=!TIME!"
    SET "timeNow=%timeNow: =%"
    SET "timeNow=%timeNow::=.%"
    SET "temporaryVirtualMachineName=Temp!virtualMachineName!-!dateToday!-!timeNow!"
    SET "temporaryVirtualMachineDirectory=%~2\!temporaryVirtualMachineName!"
    SET /A memorySizeInMb=%3 * 1024
    SET /A hardDriveSizeInMb=%4 * 1024
    SET "audioDriver=%~5"
    SET "audioController=%~6"
    SET "snapshotName=BaseSnapshot"

    VBoxManage controlvm !virtualMachineName! shutdown --force

:CheckForRunningVirtualMachineAfterFirstShutdown
    FOR /F "usebackq delims==" %%R IN (`VBoxManage list runningvms`) DO (
        FOR /F "tokens=1 delims= " %%T IN ("%%R") DO (
            SET "running=%%T"
            SET "running=!running:%~1=!"
            IF [!running!] EQU [""] (
                TIMEOUT /T 10
                GOTO CheckForRunningVirtualMachineAfterFirstShutdown
            )
        )
    )
    VBoxManage modifyvm !virtualMachineName! --name !temporaryVirtualMachineName!
    VBoxManage movevm !temporaryVirtualMachineName! --folder "%~2" --type basic
    VBoxManage createvm --name "!virtualMachineName!" --basefolder "!virtualMachineDirectory!" --ostype Ubuntu_64 --register
    VBoxManage createmedium disk --filename "!virtualMachineDirectory!/!virtualMachineName!/!virtualMachineName!.vdi" --size !hardDriveSizeInMb! --format VDI --variant Fixed
    VBoxManage storagectl "!virtualMachineName!" --name "IDE" --add ide --controller PIIX4 --hostiocache on
    IF [%~9] EQU [] (
        VBoxManage storageattach "!virtualMachineName!" --storagectl "IDE" --port 1 --device 0 --type dvddrive --medium emptydrive
    ) ELSE (
        VBoxManage storageattach "!virtualMachineName!" --storagectl "IDE" --port 1 --device 0 --type dvddrive --medium "%~9"
    )
    VBoxManage storagectl "!virtualMachineName!" --name "SATA" --add sata --controller IntelAhci
    VBoxManage storageattach "!virtualMachineName!" --storagectl "SATA" --port 1 --device 0 --type hdd --medium "!virtualMachineDirectory!/!virtualMachineName!/!virtualMachineName!.vdi"
    VBoxManage modifyvm "!virtualMachineName!" --firmware efi --clipboard-mode  bidirectional --memory !memorySizeInMb! --rtc-use-utc on --cpus 1 --pae off --vram 16 --graphicscontroller vmsvga --audio-driver !audioDriver! --audio-controller !audioController! --audio-out on --nic1 nat --natdnsproxy1 on --usb-xhci on
    TIMEOUT /T 5
    VBoxManage startvm "!virtualMachineName!"

    SET attempt=0
:CheckForRunningVirtualMachineAfterSecondShutdown
    FOR /F "usebackq delims==" %%R IN (`VBoxManage list runningvms`) DO (
        FOR /F "tokens=1 delims= " %%T IN ("%%R") DO (
            SET "running=%%T"
            SET "running=!running:%~1=!"
            IF [!running!] EQU [""] (
                SET attempt=0
                TIMEOUT /T 120
                GOTO CheckForRunningVirtualMachineAfterSecondShutdown
            )
        )
    )
    IF !attempt! LSS 2 (
        SET /A attempt=!attempt!+1
        TIMEOUT /T 10
        GOTO CheckForRunningVirtualMachineAfterSecondShutdown
    )
    VBoxManage storageattach "!virtualMachineName!" --storagectl "IDE" --port 1 --device 0 --type dvddrive --medium additions
    TIMEOUT /T 5
    VBoxManage startvm "!virtualMachineName!"

:CheckForRunningVirtualMachineAfterThirdShutdown
    FOR /F "usebackq delims==" %%R IN (`VBoxManage list runningvms`) DO (
        FOR /F "tokens=1 delims= " %%T IN ("%%R") DO (
            SET "running=%%T"
            SET "running=!running:%~1=!"
            IF [!running!] EQU [""] (
                TIMEOUT /T 30
                GOTO CheckForRunningVirtualMachineAfterThirdShutdown
            )
        )
    )
    TIMEOUT /T 5
    VBoxManage startvm "!virtualMachineName!"
    TIMEOUT /T 180

:SetUpVirtualMachineCommandListener
    SET "scriptsDirectory=C:\Scripts"
    SET "virtualMachineCommandsListenerScript=!scriptsDirectory!\virtual-machine-commands-listener.bat"
    SET "ruleName=Ncat"
    SET "listenerPort=23039"

    IF NOT EXIST "!scriptsDirectory!" (
        MKDIR "!scriptsDirectory!"
    )
    COPY /Y "%~dp0reimage-virtualbox-virtual-machine.bat" "!scriptsDirectory!\reimage-virtualbox-virtual-machine.bat"
    COPY /Y "%~dp0update-virtualbox-virtual-machine.bat" "!scriptsDirectory!\update-virtualbox-virtual-machine.bat"
    (
        ECHO @ECHO OFF
        ECHO.
        ECHO SETLOCAL EnableExtensions
        ECHO     SET "virtualMachineCommand="
        ECHO     SET /P "virtualMachineCommand="
        ECHO.
        ECHO     IF NOT DEFINED virtualMachineCommand EXIT /B
        ECHO.
        ECHO     FOR /F "tokens=1,2 delims=:" %%%%A IN ^("%%virtualMachineCommand%%"^) DO ^(
        ECHO         SET "action=%%%%A"
        ECHO         SET "virtualMachineName=%%%%B"
        ECHO     ^)
        ECHO.
        ECHO     SET "virtualMachineName=%%virtualMachineName:~1%%"
        ECHO.
        ECHO     IF /I "%%action%%"=="Reimage" ^(
        ECHO         ECHO %%DATE%% %%TIME%%: Received REIMAGE command for: %%virtualMachineName%%. Reimaging ...
        ECHO         CALL "!scriptsDirectory!\reimage-virtualbox-virtual-machine.bat" "%%virtualMachineName%%" "!snapshotName!"
        ECHO     ^) ELSE IF /I "%%action%%"=="Update" ^(
        ECHO         ECHO %%DATE%% %%TIME%%: Received UPDATE command for: %%virtualMachineName%%. Updating ...
        ECHO         CALL "!scriptsDirectory!\update-virtualbox-virtual-machine.bat" "!scriptsDirectory!" "%%virtualMachineName%%" "%~7" "%~8" "!snapshotName!"
        ECHO     ^) ELSE ^(
        ECHO         ECHO %%DATE%% %%TIME%%: Unknown command: %%action%%. Ignoring ...
        ECHO     ^)
        ECHO.
        ECHO ENDLOCAL
    ) > "!virtualMachineCommandsListenerScript!"
    NETSH advfirewall firewall show rule name="!ruleName!" >NUL 2>&1
    IF !ERRORLEVEL! NEQ 0 (
        NETSH advfirewall firewall add rule name="!ruleName!" dir=in action=allow protocol=TCP localport=!listenerPort!
    )
    SCHTASKS /Create /TN "VirtualMachineCommandsListener" /TR "'C:\Program Files (x86)\Nmap\ncat.exe' -l -k -p !listenerPort! -e !virtualMachineCommandsListenerScript!" /SC ONSTART /RU SYSTEM /RL HIGHEST /F
    SCHTASKS /Run /TN "VirtualMachineCommandsListener"
    TIMEOUT /T 5
    VBoxManage guestcontrol "!virtualMachineName!" run --exe "/bin/sh" --username="%~7" --password="%~8" --wait-stdout --wait-stderr -- -c "echo !listenerPort! > /var/tmp/host_listener_port"
    TIMEOUT /T 3
    VBoxManage controlvm !virtualMachineName! shutdown --force

:CheckForRunningVirtualMachineAfterFourthShutdown
    FOR /F "usebackq delims==" %%R IN (`VBoxManage list runningvms`) DO (
        FOR /F "tokens=1 delims= " %%T IN ("%%R") DO (
            SET "running=%%T"
            SET "running=!running:%~1=!"
            IF [!running!] EQU [""] (
                TIMEOUT /T 30
                GOTO CheckForRunningVirtualMachineAfterFourthShutdown
            )
        )
    )
    VBoxManage snapshot "!virtualMachineName!" take "!snapshotName!"
    TIMEOUT /T 5
    VBoxManage startvm "!virtualMachineName!"

:End

ENDLOCAL
