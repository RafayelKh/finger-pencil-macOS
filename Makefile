BINARY = .build/release/FingerPencil
APP    = FingerPencil.app

.PHONY: build app run grant clean

build:
	swift build -c release

app: build
	mkdir -p "$(APP)/Contents/MacOS"
	rsync --checksum "$(BINARY)" "$(APP)/Contents/MacOS/"
	rsync --checksum Info.plist   "$(APP)/Contents/"

run: app
	xattr -d com.apple.quarantine "$(APP)" 2>/dev/null || true
	# Sign with local cert if available so macOS tracks by bundle ID, not binary hash.
	# One-time setup: create "FingerPencilDev" cert in Keychain Access → Certificate Assistant.
	codesign --sign "Apple Development: Arut Arutyn (P6P6HRN9T7)" --force --deep "$(APP)"
	pkill -x FingerPencil 2>/dev/null || true
	sleep 0.3
	open "$(APP)"

grant:
	tccutil reset Accessibility com.fingerpencil.macos
	$(MAKE) run

clean:
	rm -rf .build "$(APP)"
