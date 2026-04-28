# Inform the location to install the modules
LUAPATH  ?= /usr/share/lua/5.5
LUACPATH ?= /usr/lib/lua/5.5

# Compile with build-in LuaSocket's help files.
# Comment this lines if you will link with non-internal LuaSocket's help files
#  and edit INCDIR and LIBDIR properly.
EXTRA = luasocket
DEFS  = -DWITH_LUASOCKET -DOPENSSL_API_COMPAT=0x10101000L

# Lua version for header files (default: 5.5)
LUA_VERSION ?= 5.5

# Edit the lines below to inform new path, if necessary.
# Path below points to internal LuaSocket's help files.
# For Lua 5.5 compiled from source: -I$(HOME)/lua-5.5.0/src
INC_PATH ?= -I/usr/include -I/usr/include/lua$(LUA_VERSION)
LIB_PATH ?= -L/usr/lib
INCDIR    = -I. $(INC_PATH)
LIBDIR    = -L./luasocket $(LIB_PATH)

# For Mac OS X: set the system version
MACOSX_VERSION=10.11

#----------------------
# Do not edit this part

.PHONY: all clean install none linux bsd macosx

all: none

none:
	@echo "Usage: $(MAKE) <platform>"
	@echo "  * linux"
	@echo "  * bsd"
	@echo "  * macosx"

install:
	@cd src && $(MAKE) LUACPATH="$(LUACPATH)" LUAPATH="$(LUAPATH)" install

linux:
	@echo "---------------------"
	@echo "** Build for Linux **"
	@echo "---------------------"
	@cd src && $(MAKE) INCDIR="$(INCDIR)" LIBDIR="$(LIBDIR)" DEFS="$(DEFS)" EXTRA="$(EXTRA)" $@

bsd:
	@echo "-------------------"
	@echo "** Build for BSD **"
	@echo "-------------------"
	@cd src && $(MAKE) INCDIR="$(INCDIR)" LIBDIR="$(LIBDIR)" DEFS="$(DEFS)" EXTRA="$(EXTRA)" $@

macosx:
	@echo "------------------------------"
	@echo "** Build for Mac OS X $(MACOSX_VERSION) **"
	@echo "------------------------------"
	@cd src && $(MAKE) INCDIR="$(INCDIR)" LIBDIR="$(LIBDIR)" MACVER="$(MACOSX_VERSION)" DEFS="$(DEFS)" EXTRA="$(EXTRA)" $@

clean:
	@cd src && $(MAKE) clean
