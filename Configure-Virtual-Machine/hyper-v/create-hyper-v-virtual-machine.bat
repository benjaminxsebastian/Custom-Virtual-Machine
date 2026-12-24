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
IF [%invalidArgument%] NEQ [] (
    ECHO:
    ECHO Usage: create-hyper-v-virtual-machine [Virtual Machine Name] [Temporary Directory] [Memory Size In GB] [Hard Drive Size In GB] [Login User Name] [SSH Private Key Path] [Path to Customized Install ISO]
    SET invalidArgument=
    EXIT /B 11001
)

SETLOCAL ENABLEDELAYEDEXPANSION
    SET "virtualMachineName=%~1"
    SET "virtualMachineDirectory=!USERPROFILE!\Documents\Virtual Machines\!virtualMachineName!"
    SET "dateToday=!DATE%:~4!"
    SET "dateToday=%dateToday: =%"
    SET "dateToday=%dateToday:/=%"
    SET "timeNow=!TIME!"
    SET "timeNow=%timeNow: =.%"
    SET "timeNow=%timeNow::=.%"
    SET "temporaryVirtualMachineName=Temp!virtualMachineName!-!dateToday!-!timeNow!"
    SET "temporaryVirtualMachineDirectory=%~2\!temporaryVirtualMachineName!"
    SET memorySizeInGb=%3
    SET hardDriveSizeInGb=%4
    SET "snapshotName=BaseSnapshot"

    POWERSHELL -Command "Get-VM -Name !temporaryVirtualMachineName! | Remove-VM -Force"
    POWERSHELL -Command "Get-ChildItem '!temporaryVirtualMachineDirectory!' | Remove-Item -Recurse -Force"
    RMDIR /S /Q "!temporaryVirtualMachineDirectory!"
    POWERSHELL -Command "Move-VMStorage -Name !virtualMachineName! -DestinationStoragePath '!temporaryVirtualMachineDirectory!'"
    POWERSHELL -Command "Get-VM !virtualMachineName! | Rename-VM -NewName !temporaryVirtualMachineName! -PassThru"
    POWERSHELL -Command "New-VM -Name !virtualMachineName! -MemoryStartupBytes !memorySizeInGb!GB -BootDevice VHD -NewVHDPath '!virtualMachineName!.vhdx' -Path ('{0}\Virtual Machines' -f [Environment]::GetFolderPath('MyDocuments')) -NewVHDSizeBytes !hardDriveSizeInGb!GB -Generation 2 -Switch 'Default Switch'"
    POWERSHELL -Command "Set-VMMemory !virtualMachineName! -DynamicMemoryEnabled $false"
    POWERSHELL -Command "Set-VMProcessor !virtualMachineName! -Count 2"
    IF [%~7] EQU [] (
        POWERSHELL -Command "Add-VMDvdDrive -VMName !virtualMachineName!"
    ) ELSE (
        POWERSHELL -Command "Add-VMDvdDrive -VMName !virtualMachineName! -Path \"%~7%\""
    )
    POWERSHELL -Command "Set-VMFirmware !virtualMachineName! -FirstBootDevice (Get-VMFirmware !virtualMachineName!).bootOrder[2] -EnableSecureBoot Off"
    POWERSHELL -Command "Set-VM -Name !virtualMachineName! -AutomaticStartAction Start
    IF [%~7] NEQ [] (
        POWERSHELL -Command "Start-VM -Name !virtualMachineName!"
        GOTO CheckForRunningVirtualMachineAfterShutdown
    ) ELSE (
        GOTO End
    )

    SET attempt=0
:CheckForRunningVirtualMachineAfterShutdown
    FOR /F "usebackq delims==" %%R IN (`POWERSHELL -Command "Get-VM | where {$_.State -eq 'Running'} | select Name"`) DO (
        FOR /F "tokens=1 delims= " %%T IN ("%%R") DO (
            SET "running=%%T"
            SET "running=!running:%~1=!"
            IF ["!running!"] EQU [""] (
                SET attempt=0
                TIMEOUT /T 120
                GOTO CheckForRunningVirtualMachineAfterShutdown
            )
        )
    )
    IF !attempt! LSS 2 (
        SET /A attempt=!attempt!+1
        TIMEOUT /T 10
        GOTO CheckForRunningVirtualMachineAfterShutdown
    ) ELSE (
        POWERSHELL -Command "Set-VMDvdDrive -VMName !virtualMachineName! -ControllerNumber 0 -ControllerLocation 1 -Path $null"
        POWERSHELL -Command "Checkpoint-VM -Name %~1 -SnapshotName '%~1 - !snapshotName! (!DATE! - !TIME!)'"
        TIMEOUT /T 10
        POWERSHELL -Command "Set-VM -Name !virtualMachineName! -AutomaticStartAction StartIfRunning"
        POWERSHELL -Command "Start-VM -Name !virtualMachineName!"
        TIMEOUT /T 10
    )

:SetUpVirtualMachineCommandListener
    SET "scriptsDirectory=C:\Scripts"
    SET "virtualMachineCommandsListenerScript=!scriptsDirectory!\virtual-machine-commands-listener.bat"
    SET "ruleName=Ncat"
    SET "listenerPort=23039"

    IF NOT EXIST "!scriptsDirectory!" (
        MKDIR "!scriptsDirectory!"
    )
    COPY /Y "%~dp0reimage-hyper-v-virtual-machine.bat" "!scriptsDirectory!\reimage-hyper-v-virtual-machine.bat"
    COPY /Y "%~dp0update-hyper-v-virtual-machine.bat" "!scriptsDirectory!\update-hyper-v-virtual-machine.bat"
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
        ECHO         CALL "!scriptsDirectory!\reimage-hyper-v-virtual-machine.bat" "%%virtualMachineName%%" "!snapshotName!"
        ECHO     ^) ELSE IF /I "%%action%%"=="Update" ^(
        ECHO         ECHO %%DATE%% %%TIME%%: Received UPDATE command for: %%virtualMachineName%%. Updating ...
        ECHO         CALL "!scriptsDirectory!\update-hyper-v-virtual-machine.bat" "!scriptsDirectory!" "%%virtualMachineName%%" "%~5" "%~6" "!snapshotName!"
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
    POWERSHELL -NoProfile -ExecutionPolicy Bypass -Command ^
        "$Action = New-ScheduledTaskAction -Execute 'C:\Program Files (x86)\Nmap\ncat.exe' -Argument ('-l -k -p !listenerPort! -e ' + [char]34 + '!virtualMachineCommandsListenerScript!' + [char]34);" ^
        "$Trigger = New-ScheduledTaskTrigger -AtStartup;" ^
        "$Principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest;" ^
        "$Settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Seconds 0) -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1);" ^
        "Register-ScheduledTask -TaskName 'VirtualMachineCommandsListener' -Action $Action -Trigger $Trigger -Principal $Principal -Settings $Settings -Force;" ^
        "Stop-ScheduledTask -TaskName 'VirtualMachineCommandsListener' -ErrorAction SilentlyContinue;" ^
        "Start-ScheduledTask -TaskName 'VirtualMachineCommandsListener'"
    ECHO "Updating host listener port: !listenerPort! on virtual machine: !virtualMachineName! ..."
    POWERSHELL -NoProfile -ExecutionPolicy Bypass -Command ^
        "$vmMgmt = Get-WmiObject -Namespace 'root\virtualization\v2' -Class 'Msvm_VirtualSystemManagementService';" ^
        "$vm = Get-WmiObject -Namespace 'root\virtualization\v2' -Class 'Msvm_ComputerSystem' -Filter \"ElementName='!virtualMachineName!'\";" ^
        "$kvpData = ([WmiClass]'root\virtualization\v2:Msvm_KvpExchangeDataItem').CreateInstance();" ^
        "$kvpData.Name = 'HostListenerPort';" ^
        "$kvpData.Data = '!listenerPort!';" ^
        "$kvpData.Source = 0;" ^
        "$vmMgmt.AddKvpItems($vm.Path.Path, $kvpData.GetText(1))"

    SET attempt=0
:CheckForRunningVirtualMachineAfterRestart
    FOR /F "usebackq delims==" %%R IN (`POWERSHELL -Command "Get-VM | where {$_.State -eq 'Running'} | select Name"`) DO (
        FOR /F "tokens=1 delims= " %%T IN ("%%R") DO (
            SET "running=%%T"
            SET "running=!running:%~1=!"
            IF ["!running!"] EQU [""] (
                SET attempt=0
                TIMEOUT /T 120
                GOTO CheckForRunningVirtualMachineAfterRestart
            )
        )
    )
    IF !attempt! LSS 2 (
        SET /A attempt=!attempt!+1
        TIMEOUT /T 10
        GOTO CheckForRunningVirtualMachineAfterRestart
    ) ELSE (
        POWERSHELL -Command "Set-VMDvdDrive -VMName !virtualMachineName! -ControllerNumber 0 -ControllerLocation 1 -Path $null"
        POWERSHELL -Command "Checkpoint-VM -Name %~1 -SnapshotName '!snapshotName!'"
        TIMEOUT /T 10
        POWERSHELL -Command "Set-VM -Name !virtualMachineName! -AutomaticStartAction StartIfRunning"
        POWERSHELL -Command "Start-VM -Name !virtualMachineName!"
    )

:End

ENDLOCAL
