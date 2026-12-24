#!/bin/bash

# Copyright 2023 Benjamin Sebastian
# 
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
# 
#     http://www.apache.org/licenses/LICENSE-2.0
# 
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

echo ""

if [ -z "$1" ]
then
    echo "Virtual machine name NOT specified!"
elif [ -z "$2" ]
then
    echo "Login user name NOT specified!"
elif [ -z "$3" ]
then
    echo "Snapshot name NOT specified!"
else
    virtualMachineName="$1"
    loginUserName="$2"
    snapshotName="$3"

    source "$HOME/reimage-virtual-machine-manager-virtual-machine.sh" "$virtualMachineName" "$snapshotName"

    echo ""
    echo "Waiting for QEMU guest agent to become responsive on "$virtualMachineName" ..."
    while true; do
        if sudo virsh qemu-agent-command "$virtualMachineName" "{\"execute\": \"guest-ping\"}" &>/dev/null; then
            echo "QEMU guest agent is connected and responding on "$virtualMachineName""
            break
        fi
        sleep 1
    done

    echo 'Updating virtual machine: "$virtualMachineName" ...'
    hostUpdateCommandInBase64=$(echo -n "--update" | base64 | tr -d '\n')
    filePathOnGuestVirtualMachine="/home/$2/host_command"
    fileOpenResult=$(sudo virsh qemu-agent-command "$virtualMachineName" "{\"execute\": \"guest-file-open\", \"arguments\": {\"path\": \""$filePathOnGuestVirtualMachine"\", \"mode\": \"w+\"}}")
    fileHandle=$(echo "$fileOpenResult" | jq -r '.return')
    if [ -n "$fileHandle" ]; then
        echo "Opened file $filePathOnGuestVirtualMachine on $virtualMachineName with handle $fileHandle"
        fileWriteResult=$(sudo virsh qemu-agent-command "$virtualMachineName" "{\"execute\": \"guest-file-write\", \"arguments\": {\"handle\": "$fileHandle", \"buf-b64\": \""$hostUpdateCommandInBase64"\"}}")
        echo "Wrote \""$hostUpdateCommandInBase64"\" into file $filePathOnGuestVirtualMachine on $virtualMachineName with handle $fileHandle: $fileWriteResult"
        fileCloseResult=$(sudo virsh qemu-agent-command "$virtualMachineName" "{\"execute\": \"guest-file-close\", \"arguments\": {\"handle\": "$fileHandle"}}")
        echo "Closed file $filePathOnGuestVirtualMachine on $virtualMachineName with handle $fileHandle: $fileCloseResult"
    else
        echo "Error opening file $filePathOnGuestVirtualMachine on $virtualMachineName: $fileOpenResult"
    fi
    echo ""
    sudo virsh reboot "$virtualMachineName"

    virtualMachineState=$(sudo virsh list --all --name | grep -w "$virtualMachineName" | xargs -r sudo virsh domstate 2>/dev/null)
    while [[ "$virtualMachineState" != "shut off" && "$virtualMachineState" != "crashed" ]]; do
        echo "The current state of $virtualMachineName is: $virtualMachineState. Sleeping ..."
        sleep 10
        virtualMachineState=$(sudo virsh list --all --name | grep -w "$virtualMachineName" | xargs -r sudo virsh domstate 2>/dev/null)
    done

    echo ""
    sudo virsh snapshot-create-as --domain "$virtualMachineName" --name "$snapshotName" --atomic
    echo ""
    sudo virsh start "$virtualMachineName"
    echo ""
    echo "Updated virtual machine: $virtualMachineName."
fi
