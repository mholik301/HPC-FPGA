I had to install
sudo apt-get install: libncurses5-dev libncursesw5-dev
sudo apt install: git, curl, python-pip, screen, cmake, device-tree-compiler
pip install: pyserial, esptool


a lot of usefull binaries:
https://github.com/emard/ulx3s-bin

for a Debian installer which will add stuff like ujprog and ftx_prog to path so you can use them from anywhere:
https://github.com/alpin3/ulx3s/releases #ulx3s-toolchain_2020.10.12-2_amd64.deb, download, run once







@/etc/udev/rules.d/
>sudo cat > 80-fpga-ulx3s.rules
copy-paste the contents of .rules from https://github.com/emard/ulx3s-bin
dont forget an empty line at the end
ctrl+d to save&exit

This allows serial programming without sudo



manual (no esp) saxonsoc build manual:

0)
unplug the ulx3s, remove the sd card

flash the neccessary data to eeprom:
>yes | ftx_prog --manufacturer "FER-RADIONA-EMARD
>yes | ftx_prog --product "ULX3S FPGA 12K v3.0.3
>yes | ftx_prog --new-serial-number 120001
>yes | ftx_prog --cbus 2 TxRxLED
>yes | ftx_prog --cbus 3 SLEEP
>ftx_prog --dump #displays the ulx eeprom, should return the newly entered values
>ujprog -r #returns the name and location of connected ulx if ujprog programmer managed to detect the board

>ftx_prog --dump


-------------------
make the necessary files automatically (for default Buildroot config):
1)
@home
>mkdir dist
>sudo chmod a+rw dist

@anypath
>git clone https://github.com/dok3r/ulx3s-saxonsoc.git
>cd ulx3s-saxonsoc
>./wrap.sh -e FPGA_SIZE=25 -e SDRAM_SIZE=32 -e DIST_OUT=/dist/ulx3s-25-32 #enter your actual FPGA and SDRAM values; it runs for about 30 min

results will be inside /home/dist

-------------------
optionally make buildroot files manually:
1b)
@anypath

>git clone https://github.com/SpinalHDL/buildroot.git -b saxon buildroot
>git clone https://github.com/SpinalHDL/linux.git -b vexriscv --depth 100 linux
>cd buildroot/

ako radimo redoviti build:
>make spinal_saxon_ulx3s_defconfig
>make menuconfig # Choose extra options you require
[>make busybox-menuconfig]

ako radimo isti build kakav je koriste za testiranje:
kopirati '.config' prilozen uz ovu datoteku u .../buildroot

>make linux-rebuild all -j$(nproc)
>output/host/bin/riscv32-linux-objcopy  -O binary output/images/vmlinux output/images/Image
>sudo snap install device-tree-compiler #only first time
>dtc -O dtb -o output/images/dtb board/spinal/saxon_ulx3s/spinal_saxon_ulx3s.dts
>output/host/bin/mkimage -A riscv -O linux -T kernel -C none -a 0x80000000 -e 0x80000000 -n Linux -d output/images/Image output/images/uImage

rezultati su u .../buildroot/output/images
dovoljno je uzeti samo rootfs.tar, ostale datoteke mogu se samo prekopirati iz starog /dist generiranog u koraku 1)
upute kako samo ucitati novi rootfs su dolje


-------------------
2) 
place sd into cardreader, insert into laptop

assuming the sd is /dev/sda1 (check with 'df -x squashfs')
@/home/dist

automatic oneliner (if SD card has 2 or fewer partitions):
>( echo d echo echo d echo echo n echo p echo 1 echo echo +100M echo w ) | sudo fdisk /dev/sda1

manual:
---case 1:
there was an error with the sd card, so i had to manually/focefuly clear the partition table:
>sudo dd if=/dev/zero of=/dev/sda1 bs=2048 count=32

after that, fdisk will detect that the table is missing and will automatically run:
>( echo o ) | sudo fdisk /dev/sda1

after that, the 'd' commands are unnecessary since 'there are no partitions', so
>sudo fdisk /dev/sda1
>n
>p
>1
> (empty enter == default value == 4)
>+100M
>w


---case 2:
if the dd command in case 1 wasnt used:
>sudo fdisk /dev/sda1

delete all the existing partitions
>d
>
...run this until no partitions exist, then:
>n
>p
>1
> (empty enter == default value == 4)
>+100M
>w
>ctrl+d to exit

---end case

>sudo mkfs.ext2 -q /dev/sda1
note: might take a couple of minutes

>mkdir -p sdcard
this creates 'sdcard' folder in the shell's current folder (/home/$usr/dist)
sd card will mount here later, nothing else

unmount sd card:
> sudo umount /dev/sda1 #make sure no terminals or file explorer windows are in SD or this wont work
#note: if you get a 'device busy' wait a sec and try again
#and make sure no terminals or file explorer windows are in the mounted folder!

>sudo mount /dev/sda1 sdcard
>sudo mkdir -p sdcard/boot
>sudo cp ulx3s-25-32/uImage sdcard/boot/uImage
>sudo cp ulx3s-25-32/dtb sdcard/boot/dtb
>sudo tar xf ulx3s-25-32/rootfs.tar -C sdcard
>cd sdcard
>sudo mkdir home #needs to be done only once after sd format since extracting the new fs doesnt delete this folder
>cd ../..
>sudo umount /dev/sda1


3)
place the sd card into ulx3s and plug it in

4)
this step needs to be done only once after sd format
@/home/mh/dist/ulx3s-25-32 (if you're following the steps, just 'cd ulx3s-25-32')

>ujprog -j FLASH -f 0x300000 bios.bin@0x300000.img
>ujprog -j FLASH -f 0x310000 u-boot.bin@0x310000.img
these might take a second to start flashing, but both take less then a minute once they get going
>cd ..

5)
>ujprog saxonsoc-ulx3s-linux-25.bit
if you see a 'open(saxonsoc-ulx3s-linux-25.bit) failed', or something like that, just try again until it succeedes

the boot process starts automatically

then, connect to buildroot linux terminal inside ulx
>screen /dev/ttyUSB0 115200


to run screen with log (doesn't log the buildroot console, but it does log the boot process)
>screen -L -Logfile newLogfile.txt /dev/ttyUSB0 115200


If you see a blank screen, press enter (maybe a couple of times)
If you see the "=>" u-boot prompt, type
>boot
If spamming enter didn't help, powercycle the board, flash saxon.bit, try 5) again


Else, you should see a buildroot boot sequence
once it reaches linux login screen, type:
>root
> (there is no password, so just press enter if it asks)

to log out:
>exit

note:
to reboot buildroot (not restart/powercycle the board):
press btn 0 (the one next to jumpers and USB2)




------------------- COMMONLY USED:

Reflashing after powercycle

since the dtb, uBoot and SD card are non-volatile, we only need to reflash the FPGA. Connect the board (with the SD) and:

>cd /home/mh/distN
>ujprog saxonsoc-ulx3s-linux-25.bit
>screen /dev/ttyUSB0 115200
>root
>

-------------------
How to copy new rootfs.tar to sd
@/home/$usr/dist
>sudo umount /dev/sda1
>sudo mount /dev/sda1 sdcard
>sudo tar xf ulx3s-25-32/rootfs.tar -C sdcard
>cd ..
>sudo umount /dev/sda1 (exit all terminals and file explorers from /sdcard)
eject sd, put in ulx, reflash as usual






------------------- DEFAULT BUILDROOT ACTIONS:


to turn on LED D0 and D1:
>cd /sys/class/gpio
>echo 488 > export
>echo 489 > export
>echo out > gpio488/direction
>echo out > gpio489/direction
>echo 1 > gpio488/value
D0 should now be on
>echo 1 > gpio489/value
D1 should now be on
>echo 0 > gpio488/value
D0 should now be off again
>echo 0 > gpio489/value
D1 should now be off again


get the system time:
date +"%T"


create a textfile:
>cd /
>cd home
>cat > fileNameOfChoice.txt
>write stuff, ctrl+d to save&exit


read a textfile:
>cd /
>cd home
>ls
this will show the present textfiles (which persist on the SD regardles of buildroot flashing)
>cat fileNameOfChoice


to log out of buildroot
>exit

to manually create a textfile on the SD (on host)
after the SD gets plugged in, it has a hash-like name ('cf33f297...')
>sudo -i
>cd /media/mh/cf33f297... (tab to autocomplete)
>cd home (this is the 'home' we manually created)
[>mkdir newOptionalFolder]
[>cd newOptionalFolder]
>cd cat > manuallyCreatedTextFileOnSD.txt
write something, save&exit with ctrl+d
>cd / 
this is to get the file explorer out of the mounted device
>umount /dev/sda1
>exit
just for quitting root console. Or press ctrl+d






------------------- REFS:

flash and connect/use
https://github.com/lawrie/saxonsoc-ulx3s-bin/tree/master/linux/u-boot/images
https://github.com/dok3r/ulx3s-saxonsoc/releases/tag/v2020.02.23


original guide
https://github.com/SpinalHDL/SaxonSoc/tree/dev/bsp/Ulx3sLinuxUboot


prebuilt binaries:
https://github.com/lawrie/saxonsoc-ulx3s-bin
note: the second link in the file is a subfolder of this


misc
https://saturn.ffzg.hr/rot13/index.cgi?action=display_html;page_name=ulx3s



multicore setup
https://github.com/SpinalHDL/SaxonSoc/tree/dev-0.1/bsp/radiona/ulx3s/smp






---------------------- ADDITIONAL NOTES:

screen notes: 
close screen with: 
>ctrl+a
>d

kill a screen with:
>ctrl+a
>k
>y

reopen the screen: 
>screen -ls'
this will list opened connections, and each will have a 5 digit code in the name
>screen -r said5digitCode

to end the entire screen process:
>pkill screen

to kill all the detached screens:
>screen -ls | grep detached | cut -d. -f1 | awk '{print $1}' | xargs kill

to kill all screens:
>screen -ls | grep pts | cut -d. -f1 | awk '{print $1}' | xargs kill


-------------------
if the files on sd get corrupted:

>sudo umount /dev/sda1
>sudo fsck.ext4 /dev/sda1
only sey 'y' to file related problems. Anything after and including "lost+found not found" say 'n'



-------------------
dd in short

sudo dd if=relativeFolder/inputFile of=/dev/sda1/outFolder status=progress

more info:
https://www.geeksforgeeks.org/dd-command-linux/




----------------------
how to find your SD identifier ('/dev/sda1' used earlier)
ref: https://www.howtogeek.com/414634/how-to-mount-and-unmount-storage-devices-from-the-linux-terminal/
ref: https://wiki.st.com/stm32mpu/wiki/How_to_populate_the_SD_card_with_dd_command

ran ˇˇ twice (with and without SD inserted)
>df -x squashfs

this is the diff:
Filesystem      1K-blocks     Used Available Use% Mounted on
/dev/sda1         7769088      160   7768928   1% /media/mh/ULXSD


quicker option if you know the SD size (around 7769088 in my case (8GB card))
>cat /proc/partitions 



another option
>sudo fdisk -l
...
Disk /dev/sda: 7,4 GiB, 7960788992 bytes, 15548416 sectors
Units: sectors of 1 * 512 = 512 bytes
Sector size (logical/physical): 512 bytes / 512 bytes
I/O size (minimum/optimal): 512 bytes / 512 bytes
Disklabel type: dos
Disk identifier: 0xaf516373

Device     Boot Start      End  Sectors  Size Id Type
/dev/sda1  *     2048 15548415 15546368  7,4G  c W95 FAT32 (LBA)



------------------------

SUDO:
>sudo -i
get superuser terminal
note: you won't have the users PATH available
workaround: sudo -E env "PATH=$PATH" command [params]


PERMISSIONS:
add/remove permissions (+/-)
sudo chmod a-rwx dist #removes read, write, execute rights from everyone except the file owner for file 'dist'
sudo chmod a+rwx dist #adds read, write, execute rights for everyone except the file owne for file 'dist'

set permissions (=)
sudo chmod u=rwx,go=rx dist #give owner (u) full permissions, allow group and others only read and execute permissions

-R #Recursive, i.e. include objects in subdirectories.

see permissions
ls -l | grep dist #displays current rwx permissions for file 'dist'
-rwxr-xr--  1 dist  staff  823
$ stat -c %a dist
754



NAVIGATION:
there is no need to manually cd to correct folder, you can just rmb/Open in terminal

>cd / 
opens root
>cd ..
go to parrent folder
>cd child
go to child folder
>ls -a
displays files and subfolders in current folder



USB INFO:
>lsusb
lists connected usb devices
"Bus 001 Device 006: ID 0403:6015 Future Technology Devices International, Ltd Bridge(I2C/SPI/UART/FIFO)" is the ulx usb controller

>ls -l /dev/ttyUSB0
>stat /dev/ttyUSB0
>stat --help


ls /dev/tty*
dmesg | grep ttyS
dmesg | grep tty
dmesg | grep Skriptarnica





