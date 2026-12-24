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
    echo "Snapshot name NOT specified!"
else
    virtualMachineName="$1"
    snapshotName="$2"

    sudo virsh destroy "$virtualMachineName" --graceful
    sudo virsh snapshot-revert --domain "$virtualMachineName" --snapshotname "$snapshotName"
    sudo virsh start "$virtualMachineName"
fi
