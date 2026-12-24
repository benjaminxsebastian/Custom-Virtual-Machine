#!/bin/sh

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

source "/home/<USER NAME>/custom-scripts/power-manager.sh"
source "/home/<USER NAME>/custom-scripts/configure-firefox.sh"

if command -v pacmd &> /dev/null; then
    for SINK in $(pacmd list-sinks | grep 'index:' | cut -b12-)
    do
        pactl -- set-sink-volume $SINK 100%
    done
fi

runCommandFileBaseName="run-command"
runCommandScriptSourcePath="/home/<USER NAME>/custom-scripts/$runCommandFileBaseName.sh"
runCommandScriptDestinationPath="/etc/local.d/$runCommandFileBaseName.start"
doas cp "$runCommandScriptSourcePath" "$runCommandScriptDestinationPath"

triggerCommandScript="trigger-command.sh"
triggerCommandScriptSourcePath="/home/<USER NAME>/custom-scripts/"$triggerCommandScript""
triggerCommandScriptDestinationPath="/home/<USER NAME>/"$triggerCommandScript""
cp "$triggerCommandScriptSourcePath" "$triggerCommandScriptDestinationPath"
chmod +x "$triggerCommandScriptDestinationPath"

triggerReimageScriptLauncher="trigger-reimage.desktop" 
triggerReimageScriptLauncherSourcePath="/home/<USER NAME>/custom-scripts/"$triggerReimageScriptLauncher""
triggerReimageScriptLauncherDestinationPath="/home/<USER NAME>/Desktop/"$triggerReimageScriptLauncher""
cp "$triggerReimageScriptLauncherSourcePath" "$triggerReimageScriptLauncherDestinationPath"
chmod +x "$triggerReimageScriptLauncherDestinationPath"
gio set -t string "$triggerReimageScriptLauncherDestinationPath" metadata::xfce-exe-checksum "$(sha256sum /home/<USER NAME>/Desktop/trigger-reimage.desktop | awk '{print $1}')"

triggerUpdateScriptLauncher="trigger-update.desktop" 
triggerUpdateScriptLauncherSourcePath="/home/<USER NAME>/custom-scripts/"$triggerUpdateScriptLauncher""
triggerUpdateScriptLauncherDestinationPath="/home/<USER NAME>/Desktop/"$triggerUpdateScriptLauncher""
cp "$triggerUpdateScriptLauncherSourcePath" "$triggerUpdateScriptLauncherDestinationPath"
chmod +x "$triggerUpdateScriptLauncherDestinationPath"
gio set -t string "$triggerUpdateScriptLauncherDestinationPath" metadata::xfce-exe-checksum "$(sha256sum /home/<USER NAME>/Desktop/trigger-update.desktop | awk '{print $1}')"

launchCustomizationScriptPath="/home/<USER NAME>/.config/autostart/launch-customize-virtual-machine-manager-alpine-linux-xfce-installation-script.desktop"
if [ -f  "$launchCustomizationScriptPath" ]
then
    rm -rf "$launchCustomizationScriptPath"
fi

doas sed -i 's/autologin-user=/#autologin-user=/g' "/etc/lightdm/lightdm.conf"
doas sed -i 's/permit nopass <USER NAME> as root//g' "/etc/doas.d/doas.conf" &
sleep 3

xfce4-session-logout --halt
