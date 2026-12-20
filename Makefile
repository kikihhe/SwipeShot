CC := xcrun clang
FLAGS := -std=gnu17 -mmacosx-version-min=15.2 -fblocks -Wall -Wextra -Werror -Os
GUI := -fobjc-arc -framework AppKit -framework ScreenCaptureKit -framework CoreGraphics -framework QuartzCore
TRACKPAD := Sources/Swipe.c Sources/Trackpad.c
APP := build/SwipeShot.app
BIN := $(APP)/Contents/MacOS/SwipeShot
DEST := $(HOME)/Applications/SwipeShot.app

.PHONY: all test check-trackpad install
all: $(BIN)
	codesign --verify --strict "$(APP)"

$(BIN): $(wildcard Sources/*) Info.plist SwipeShot.icns Makefile
	plutil -lint Info.plist
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	cp Info.plist "$(APP)/Contents/"
	cp SwipeShot.icns "$(APP)/Contents/Resources/"
	$(CC) $(FLAGS) $(GUI) -framework CoreFoundation -framework ServiceManagement $(TRACKPAD) Sources/*.m -o "$@"
	codesign --force --sign - --timestamp=none "$(APP)"

test:
	mkdir -p build
	$(CC) $(FLAGS) -fsanitize=undefined Sources/Swipe.c Tests/swipe.c -o build/test-swipe
	build/test-swipe
	$(CC) $(FLAGS) $(GUI) Sources/Capture.m Tests/clipboard.m -o build/test-clipboard
	build/test-clipboard

check-trackpad:
	mkdir -p build
	$(CC) $(FLAGS) $(TRACKPAD) Tests/trackpad.c -framework CoreFoundation -o build/test-trackpad
	build/test-trackpad

install: all
	@test ! -e "$(DEST)" || { echo 'SwipeShot 已安装。请退出并移走旧版后再安装。'; exit 1; }
	mkdir -p "$(HOME)/Applications"
	ditto "$(APP)" "$(DEST)"
	codesign --verify --strict "$(DEST)"
	open -g "$(DEST)"
