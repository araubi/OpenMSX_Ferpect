# Configuration for creating a Darwin app folder.
# In practice, this is used for Mac OS X; I'm not sure all of it applies to
# other Darwin-based systems.

# Does platform support symlinks?
USE_SYMLINK:=true

# The app folder will set a hi-res icon, so the openMSX process should not
# replace this with its own low-res icon.
SET_WINDOW_ICON:=false

ifeq ($(OPENMSX_TARGET_CPU),aarch64)
OSX_ARCH:=arm64
else
OSX_ARCH:=$(OPENMSX_TARGET_CPU)
endif
TARGET_FLAGS+=-arch $(OSX_ARCH)
CMAKE_TARGET_FLAGS+=-DCMAKE_OSX_ARCHITECTURES=$(OSX_ARCH)

# File name extension of executables.
EXEEXT:=
LIBRARYEXT:=.so

# Select the OS X version we want to be compatible with.
# In theory it is possible to compile against an OS X version number lower
# than the SDK version number, but in practice this doesn't seem to work
# since libraries such as libxml2 can change soname between OS X versions.
# For OS X 10.9 or later Clang uses libc++ by default.
#
# Version 13.3 required for std::format
#
# FERPECT: FERPECT_OSX_VER selects an older version (used for the macOS 10.13
# "High Sierra" package). The C++ library of such a system is too old for
# openMSX, so that build also needs FERPECT_LIBCXX: the install folder of a
# libc++ built as a static library for that same version (see
# .github/actions/libcxx-static), which is then linked into the executable.
# (written with "=" and "if" because the Python scripts of the build read
# this file too and only understand simple assignments)
OSX_VER=$(if $(FERPECT_OSX_VER),$(FERPECT_OSX_VER),13.3)
TARGET_FLAGS+=-mmacosx-version-min=$(OSX_VER)
CMAKE_TARGET_FLAGS+=-DCMAKE_OSX_DEPLOYMENT_TARGET=$(OSX_VER)
# COMPILE_FLAGS and LINK_FLAGS are only used for openMSX itself, not for the
# 3rdparty libraries (those are C and get TARGET_FLAGS).
# With an older version, a call to something of the system that it does not
# have is an error instead of a warning (advice of FX).
ifneq ($(FERPECT_LIBCXX),)
COMPILE_FLAGS+=-nostdinc++ -isystem $(FERPECT_LIBCXX)/include/c++/v1
COMPILE_FLAGS+=-Werror=unguarded-availability -Werror=unguarded-availability-new
LINK_FLAGS+=-nostdlib++ $(FERPECT_LIBCXX)/lib/libc++.a $(FERPECT_LIBCXX)/lib/libc++abi.a
# Frameworks that SDL uses when they exist, and that an old system does not
# have (CoreHaptics is from 10.15, UniformTypeIdentifiers from 11.0): they
# must be weak, or the program does not even start there.
LINK_FLAGS+=-Wl,-weak_framework,CoreHaptics -Wl,-weak_framework,UniformTypeIdentifiers
endif

# Select Clang as the compiler.
CXX:=clang++

# Enable automatic reference counting in Objective-C
ifneq ($(3RDPARTY_FLAG),true)
TARGET_FLAGS+=-fobjc-arc
endif

# Link against system frameworks.
LINK_FLAGS+= \
	-framework CoreFoundation -framework CoreServices \
	-framework ApplicationServices -framework CoreMIDI \
	-framework Foundation
