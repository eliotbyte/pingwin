#!/bin/bash
# Create a reference Windows VM that installs itself (no clicks).
#
#   tools/vm/create-windows.sh NAME ISO IMAGE_INDEX UI_LANG [DISK_GB]
#   MANUAL_PE=1 tools/vm/create-windows.sh win10 ~/VMs/iso/ru-ru_windows_10_*.iso 4 ru-RU
#   tools/vm/create-windows.sh win11 ~/VMs/iso/Win11_24H2_English_x64.iso 6 en-US
#
# IMAGE_INDEX is the edition inside sources/install.wim (Pro: 4 on the ru
# Windows 10 22H2 consumer DVD, 6 on Windows 11 24H2). UI_LANG must be a
# language the ISO has; input, region and time zone are Russian regardless.
#
# Creates $VM_ROOT/NAME/ (default ~/VMs): disk.qcow2, unattend.iso (the
# autounattend.xml Setup picks up from any drive), credentials (mode 600),
# vm.conf (OS=windows, read by run.sh). Then: tools/vm/run.sh NAME --headless
# and wait; Setup reboots a few times and ends on the desktop, logged in.
#
# Reference VMs are for watching and measuring Windows only (VISION.md):
# nothing from them goes into the repository but numbers and descriptions.
# No product key: Windows stays unactivated, which is fine for that. Setup
# then stops on its product key page and the licence page (an answer file
# without a key makes Windows 10 Setup fail outright, so there is no UserData
# at all): click "I don't have a product key", tick the licence, Next
# (tools/vm/vmctl.py VM shot / click X Y). We never put a key in here.
# Windows 11: BIOS boot without TPM, so Setup's TPM / Secure Boot / RAM checks
# are switched off (HKLM\SYSTEM\Setup\LabConfig) in the windowsPE pass.
set -euo pipefail

NAME=${1:?name}
ISO=$(realpath "${2:?iso}")
INDEX=${3:?image index}
UI=${4:?ui language, e.g. ru-RU}
DISK_GB=${5:-64}
VM_ROOT=${VM_ROOT:-$HOME/VMs}
DIR=$VM_ROOT/$NAME
USER_NAME=tester

[[ -e $DIR/disk.qcow2 ]] && { echo "$DIR/disk.qcow2 already exists" >&2; exit 1; }
mkdir -p "$DIR"
chmod 700 "$DIR"

password=$(openssl rand -base64 12 | tr -d '/+=')
printf 'login: %s\npassword: %s\n' "$USER_NAME" "$password" > "$DIR/credentials"
chmod 600 "$DIR/credentials"
cat > "$DIR/vm.conf" <<EOF
OS=windows
INSTALL_ISO=$ISO
USER_NAME=$USER_NAME
EOF

qemu-img create -q -f qcow2 "$DIR/disk.qcow2" "${DISK_GB}G"

ARCH='processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS" xmlns:wcm="http://schemas.microsoft.com/WMIConfig/2002/State"'

# Disk layout and edition. Windows 10 Setup refuses an answer file that names
# an image but no product key, so with MANUAL_PE=1 these pages are left to
# the person (or tools/vm/vmctl.py): edition, "I don't have a product key",
# licence, Custom install on the empty disk. Everything after that is still
# unattended.
PE_INSTALL=$(cat <<'XML'
      <DiskConfiguration>
        <Disk wcm:action="add">
          <DiskID>0</DiskID>
          <WillWipeDisk>true</WillWipeDisk>
          <CreatePartitions>
            <CreatePartition wcm:action="add"><Order>1</Order><Type>Primary</Type><Size>500</Size></CreatePartition>
            <CreatePartition wcm:action="add"><Order>2</Order><Type>Primary</Type><Extend>true</Extend></CreatePartition>
          </CreatePartitions>
          <ModifyPartitions>
            <ModifyPartition wcm:action="add"><Order>1</Order><PartitionID>1</PartitionID><Format>NTFS</Format><Label>System Reserved</Label><Active>true</Active></ModifyPartition>
            <ModifyPartition wcm:action="add"><Order>2</Order><PartitionID>2</PartitionID><Format>NTFS</Format><Letter>C</Letter></ModifyPartition>
          </ModifyPartitions>
        </Disk>
      </DiskConfiguration>
      <ImageInstall>
        <OSImage>
          <InstallFrom><MetaData wcm:action="add"><Key>/IMAGE/INDEX</Key><Value>@INDEX@</Value></MetaData></InstallFrom>
          <InstallTo><DiskID>0</DiskID><PartitionID>2</PartitionID></InstallTo>
        </OSImage>
      </ImageInstall>
XML
)
PE_INSTALL=${PE_INSTALL//@INDEX@/$INDEX}
PE_SETUP=$(cat <<XML
    <component name="Microsoft-Windows-Setup" $ARCH>
      <RunSynchronous>
        <RunSynchronousCommand wcm:action="add"><Order>1</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassTPMCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add"><Order>2</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassSecureBootCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add"><Order>3</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassRAMCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
      </RunSynchronous>
$PE_INSTALL
    </component>
XML
)
# Any Microsoft-Windows-Setup component in windowsPE makes Windows 10 Setup
# ask the answer file for a product key, so MANUAL_PE drops it whole (the
# LabConfig bypasses in it are only needed by Windows 11).
[[ ${MANUAL_PE:-0} == 1 ]] && PE_SETUP=""

seed=$(mktemp -d)
trap 'rm -rf "$seed"' EXIT
cat > "$seed/autounattend.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend">
  <settings pass="windowsPE">
    <component name="Microsoft-Windows-International-Core-WinPE" $ARCH>
      <SetupUILanguage><UILanguage>$UI</UILanguage></SetupUILanguage>
      <InputLocale>0409:00000409;0419:00000419</InputLocale>
      <SystemLocale>ru-RU</SystemLocale>
      <UILanguage>$UI</UILanguage>
      <UserLocale>ru-RU</UserLocale>
    </component>
$PE_SETUP
  </settings>
  <settings pass="specialize">
    <component name="Microsoft-Windows-Shell-Setup" $ARCH>
      <ComputerName>$NAME</ComputerName>
      <TimeZone>Russian Standard Time</TimeZone>
    </component>
    <component name="Microsoft-Windows-Deployment" $ARCH>
      <RunSynchronous>
        <RunSynchronousCommand wcm:action="add"><Order>1</Order><Path>reg add HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE /v BypassNRO /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
      </RunSynchronous>
    </component>
  </settings>
  <settings pass="oobeSystem">
    <component name="Microsoft-Windows-International-Core" $ARCH>
      <InputLocale>0409:00000409;0419:00000419</InputLocale>
      <SystemLocale>ru-RU</SystemLocale>
      <UILanguage>$UI</UILanguage>
      <UserLocale>ru-RU</UserLocale>
    </component>
    <component name="Microsoft-Windows-Shell-Setup" $ARCH>
      <OOBE>
        <HideEULAPage>true</HideEULAPage>
        <HideOEMRegistrationScreen>true</HideOEMRegistrationScreen>
        <HideOnlineAccountScreens>true</HideOnlineAccountScreens>
        <HideWirelessSetupInOOBE>true</HideWirelessSetupInOOBE>
        <HideLocalAccountScreen>true</HideLocalAccountScreen>
        <ProtectYourPC>3</ProtectYourPC>
      </OOBE>
      <UserAccounts>
        <LocalAccounts>
          <LocalAccount wcm:action="add">
            <Name>$USER_NAME</Name>
            <DisplayName>Test User</DisplayName>
            <Group>Administrators</Group>
            <Password><Value>$password</Value><PlainText>true</PlainText></Password>
          </LocalAccount>
        </LocalAccounts>
      </UserAccounts>
      <AutoLogon>
        <Enabled>true</Enabled>
        <Username>$USER_NAME</Username>
        <Password><Value>$password</Value><PlainText>true</PlainText></Password>
        <LogonCount>9999999</LogonCount>
      </AutoLogon>
      <FirstLogonCommands>
        <SynchronousCommand wcm:action="add"><Order>1</Order><CommandLine>powercfg /change monitor-timeout-ac 0</CommandLine></SynchronousCommand>
        <SynchronousCommand wcm:action="add"><Order>2</Order><CommandLine>powercfg /change standby-timeout-ac 0</CommandLine></SynchronousCommand>
        <SynchronousCommand wcm:action="add"><Order>3</Order><CommandLine>reg add "HKCU\Control Panel\Desktop" /v ScreenSaveActive /t REG_SZ /d 0 /f</CommandLine></SynchronousCommand>
      </FirstLogonCommands>
    </component>
  </settings>
</unattend>
EOF
genisoimage -quiet -output "$DIR/unattend.iso" -volid UNATTEND -joliet -rock "$seed/autounattend.xml"

echo "Created $DIR. Install with: tools/vm/run.sh $NAME --headless (Setup takes 20-40 min)"
