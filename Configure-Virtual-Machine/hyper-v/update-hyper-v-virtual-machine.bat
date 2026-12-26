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
IF [%invalidArgument%] NEQ [] (
    ECHO:
    ECHO Usage: update-hyper-v-virtual-machine [Scripts Directory] [Virtual Machine Name] [Login User Name] [SSH Private Key Path] [Snapshot Name]
    SET invalidArgument=
    EXIT /B 11001
)

NET SESSION >NUL 2>&1
IF %ERRORLEVEL% NEQ 0 (
    POWERSHELL -Command "Start-Process -FilePath '%~f0' -ArgumentList '%*' -Verb RunAs"
    EXIT /B
)

SETLOCAL ENABLEDELAYEDEXPANSION
    SET "scriptsDirectory=%~1"
    SET "virtualMachineName=%~2"
    SET "loginUserName=%~3"
    SET "sshPrivateKeyPath=%~4"
    SET "snapshotName=%~5"

    CALL "!scriptsDirectory!\reimage-hyper-v-virtual-machine.bat" "!virtualMachineName!" "!snapshotName!"
    TIMEOUT /T 5

    ECHO "Updating virtual machine: !virtualMachineName! ..."
    SET "hvcBinary=%SystemRoot%\System32\hvc.exe"
    IF EXIST "%SystemRoot%\Sysnative\hvc.exe" (
        SET "hvcBinary=%SystemRoot%\Sysnative\hvc.exe"
    )
    IF NOT EXIST "!scriptsDirectory!\ssh" (
        MKDIR "!scriptsDirectory!\ssh"
    )
    SET "sshPrivateKeyFileName=id_ed25519"
    COPY /Y "!sshPrivateKeyPath!" "!scriptsDirectory!\ssh\!sshPrivateKeyFileName!"
    ICACLS "!scriptsDirectory!\ssh\!sshPrivateKeyFileName!" /inheritance:r
    ICACLS "!scriptsDirectory!\ssh\!sshPrivateKeyFileName!" /grant:r "SYSTEM:(R)"

    SET "sshConnectionStatusLog=!scriptsDirectory!\ssh-connection-status.log"

    DEL /F "!sshConnectionStatusLog!"
:SendUpdateCommand
    !hvcBinary! ssh -i "!scriptsDirectory!\ssh\!sshPrivateKeyFileName!" -o StrictHostKeyChecking=off -v !loginUserName!@!virtualMachineName! "exit" >> "!sshConnectionStatusLog!" 2>&1
    IF !ERRORLEVEL! NEQ 0 (
        TIMEOUT /T 2 /NOBREAK >NUL
        GOTO SendUpdateCommand
    )
    TIMEOUT /T 2
    ECHO !hvcBinary! ssh -i "!scriptsDirectory!\ssh\!sshPrivateKeyFileName!" -o StrictHostKeyChecking=off -v !loginUserName!@!virtualMachineName! "printf -- --update > /home/!loginUserName!/host_command && sync" >> "!sshConnectionStatusLog!"
    !hvcBinary! ssh -i "!scriptsDirectory!\ssh\!sshPrivateKeyFileName!" -o StrictHostKeyChecking=off -v !loginUserName!@!virtualMachineName! "printf -- --update > /home/!loginUserName!/host_command && sync" >> "!sshConnectionStatusLog!" 2>&1
    ECHO "Update command sent to virtual machine: !virtualMachineName!." >> "!sshConnectionStatusLog!"
    TIMEOUT /T 2
    POWERSHELL -Command "Restart-VM -Name !virtualMachineName! -Force -Confirm:$false"

    SET attempt=0
:CheckForRunningVirtualMachineAfterReimaging
    FOR /F "usebackq delims==" %%R IN (`POWERSHELL -Command "Get-VM | where {$_.State -eq 'Running'} | select Name"`) DO (
        FOR /F "tokens=1 delims= " %%T IN ("%%R") DO (
            SET "running=%%T"
            SET "running=!running:%virtualMachineName%=!"
            IF ["!running!"] EQU [""] (
                SET attempt=0
                TIMEOUT /T 120
                GOTO CheckForRunningVirtualMachineAfterReimaging
            )
        )
    )
    IF !attempt! LSS 2 (
        SET /A attempt=!attempt!+1
        TIMEOUT /T 10
        GOTO CheckForRunningVirtualMachineAfterReimaging
    ) ELSE (
        POWERSHELL -Command "Set-VMDvdDrive -VMName !virtualMachineName! -ControllerNumber 0 -ControllerLocation 1 -Path $null"
        POWERSHELL -Command "Checkpoint-VM -Name !virtualMachineName! -SnapshotName '!snapshotName!'"
        TIMEOUT /T 10
        POWERSHELL -Command "Set-VM -Name !virtualMachineName! -AutomaticStartAction StartIfRunning"
        POWERSHELL -Command "Start-VM -Name !virtualMachineName!"
        ECHO "Updated virtual machine: !virtualMachineName!."
    )

:End

ENDLOCAL
