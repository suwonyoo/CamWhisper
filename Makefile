.PHONY: run check dmg
run:
	./scripts/package.sh run
check:
	./scripts/check.sh
dmg:
	./scripts/package.sh dmg

.PHONY: smoke preflight distribution
smoke:
	./scripts/check-launch.sh
preflight:
	./scripts/preflight.sh
distribution:
	./scripts/distribution.sh

.PHONY: preview
preview: preflight
	./scripts/installer/preview.sh

.PHONY: release-check verify-release
release-check:
	python3 -B scripts/release.py
	python3 -B -m unittest discover -s Tests -p 'test_release.py'
verify-release: release-check
	python3 -B scripts/release.py github
