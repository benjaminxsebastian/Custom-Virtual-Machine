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
    ECHO Usage: update-virtualbox-virtual-machine [Scripts Directory] [Virtual Machine Name] [Login User Name] [Login User Password] [Snapshot Name]
    SET invalidArgument=
    EXIT /B 11001
)

SETLOCAL ENABLEDELAYEDEXPANSION
    SET "scriptsDirectory=%~1"
    SET "virtualMachineName=%~2"
    SET "snapshotName=%~5"

    CALL "!scriptsDirectory!\reimage-virtualbox-virtual-machine.bat" "!virtualMachineName!" "!snapshotName!"
    TIMEOUT /T 5

:SendUpdateCommand
    VBoxManage guestcontrol "!virtualMachineName!" run --exe "/bin/true" --username="%~3" --password="%~4" -- /bin/true >NUL 2>&1
    IF !ERRORLEVEL! NEQ 0 (
        TIMEOUT /T 5 /NOBREAK >NUL
        GOTO SendUpdateCommand
    )
    TIMEOUT /T 2
    ECHO "Updating virtual machine: !virtualMachineName! ..."
    VBoxManage guestcontrol "!virtualMachineName!" run --exe "/bin/sh" --username="%~3" --password="%~4" --wait-stdout --wait-stderr -- -c "echo --update > /home/%~3/host_command && sync" --/bin/sh
    TIMEOUT /T 5
    VBoxManage controlvm "!virtualMachineName!" poweroff
    TIMEOUT /T 3
    VBoxManage startvm "!virtualMachineName!"

    SET attempt=0
:CheckForRunningVirtualMachineAfterUpdating
    FOR /F "usebackq delims==" %%R IN (`VBoxManage list runningvms`) DO (
        FOR /F "tokens=1 delims= " %%T IN ("%%R") DO (
            SET "running=%%T"
            SET "running=!running:%virtualMachineName%=!"
            IF [!running!] EQU [""] (
                SET attempt=0
                TIMEOUT /T 60
                GOTO CheckForRunningVirtualMachineAfterUpdating
            )
        )
    )
    IF !attempt! LSS 2 (
        SET /A attempt=!attempt!+1
        TIMEOUT /T 10
        GOTO CheckForRunningVirtualMachineAfterUpdating
    ) ELSE (
        VBoxManage snapshot "!virtualMachineName!" take "!snapshotName!"
        TIMEOUT /T 5
        VBoxManage startvm "!virtualMachineName!"
        ECHO "Updated virtual machine: !virtualMachineName!."
    )

:End

ENDLOCAL
