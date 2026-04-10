######################
####  buildroot  #####
######################
.PHONY: buildroot/build
buildroot/build:
	@ git clone git@github.com:buildroot/buildroot.git
	@ cd buildroot && git checkout 56c6862bc81ef41c0fe012677eafa24381b1f76c
	@ cd buildroot && make qemu_riscv64_virt_defconfig
	@ cd buildroot && sed -i 's/^BR2_TARGET_ROOTFS_EXT2_2=y/# BR2_TARGET_ROOTFS_EXT2_2 is not set/' .config
	@ cd buildroot && sed -i 's/.*BR2_TARGET_ROOTFS_EXT2_4.*/BR2_TARGET_ROOTFS_EXT2_4=y/' .config
	@ cd buildroot && make olddefconfig
	@ cd buildroot && make -j$(shell nproc)

#########################
####  linux kernel  #####
#########################
.PHONY: linux/build
linux/build:
	@ git clone --depth 1 -b v6.8 https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git
	@ cd linux && make ARCH=riscv CROSS_COMPILE=$(realpath ./buildroot/output/host/bin)/riscv64-buildroot-linux-gnu- defconfig
	@ cd linux && make ARCH=riscv CROSS_COMPILE=$(realpath ./buildroot/output/host/bin)/riscv64-buildroot-linux-gnu- vmlinux Image -j$(shell nproc)

###########################
########  OpenSBI  ########
###########################
# We need to build linux kernel before building OpenSBI
.PHONY: opensbi/build
opensbi/build:
	@ git clone https://github.com/riscv-software-src/opensbi.git
	@ cd opensbi && git checkout 0b041e58c0787f76325da5081e41a13bf304d328
	@ cd opensbi && make CROSS_COMPILE=$(realpath ./buildroot/output/host/bin)/riscv64-buildroot-linux-gnu- PLATFORM=generic  FW_TEXT_START=0x80000000 -j$(shell nproc)

##########################
#########  QEMU ##########
##########################
.PHONY: qemu/build
qemu/build:
	@ git clone git@github.com:qemu/qemu.git
	@ cd qemu && git checkout v10.0.0
	@ cd qemu && python -m venv ./my-venv
	@ cd qemu && source ./my-venv/bin/activate && \
		pip install --upgrade setuptools && \
		pip install --upgrade distlib && \
		./configure --target-list=riscv64-softmmu && \
		make -j$(nproc)

.PHONY: qemu/run
qemu/run:
	@ $(PWD)/qemu/build/qemu-system-riscv64 \
     -M virt \
     -bios $(PWD)/opensbi/build/platform/generic/firmware/fw_jump.elf \
     -kernel $(PWD)/linux/arch/riscv/boot/Image \
     -append "root=/dev/vda ro console=ttyS0" \
     -drive file=$(PWD)/buildroot/output/images/rootfs.ext4,format=raw,id=hd0,if=none \
     -device virtio-blk-device,drive=hd0 \
     -netdev user,id=net0 \
     -device virtio-net-device,netdev=net0 \
     -nographic

