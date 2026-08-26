SWIFT ?= swift

.PHONY: build test check app clean

build:
	$(SWIFT) build

test:
	$(SWIFT) run UllageCoreTests

check: test build

app:
	Scripts/package-app.sh

clean:
	$(SWIFT) package clean
