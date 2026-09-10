# Convenience wrappers around scripts/.

.PHONY: app install preview uninstall clean

app:
	./scripts/build_app.sh

install: app
	./scripts/install.sh

# Play the transition once, then quit — no install needed.
preview: app
	./build/MacFold.app/Contents/MacOS/MacFold --preview

uninstall:
	./scripts/uninstall.sh

clean:
	rm -rf .build build
