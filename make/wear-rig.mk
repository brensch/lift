# The Wear rig: a phone emulator and a Wear OS emulator running the debug
# apps, the watch's heart rate flowing to the phone through the debug
# builds' relay, and checks of what lands in Health Connect.
# scripts/wear-rig.sh does the work; "Wear rig" in docs/android_dev.md.
# Split from the top-level Makefile; variables live there.

.PHONY: wear-rig-start wear-rig-login wear-rig-workout wear-rig-hr \
	wear-rig-health-check wear-rig-kill-check wear-rig-screenshot \
	wear-rig-status wear-rig-stop wear-rig-ci

WEAR_RIG = scripts/wear-rig.sh

# The backend gets the same settings as `make run-backend`.
wear-rig-start:
	$(BACKEND_DEV_ENV) $(WEAR_RIG) start

# NAME=<username> to sign in as someone; a new account otherwise.
wear-rig-login:
	$(WEAR_RIG) login $(NAME)

wear-rig-workout:
	$(WEAR_RIG) workout

# HR_SECONDS=<n> to stop after n seconds; until Ctrl-C otherwise.
wear-rig-hr:
	$(WEAR_RIG) hr $(HR_SECONDS)

# The latest workout in Health Connect. KILL=1 instead ends workouts and
# kills the app mid-save (see wear-rig-kill-check).
wear-rig-health-check:
	$(WEAR_RIG) $(if $(filter 1,$(KILL)),kill-check,health-check)

# RIG_KILL=force-stop|remove-task, RIG_KILL_DELAYS="60 90 120" (ms).
wear-rig-kill-check:
	$(WEAR_RIG) kill-check

wear-rig-screenshot:
	$(WEAR_RIG) screenshot $(NAME)

wear-rig-status:
	$(WEAR_RIG) status

# Everything CI checks on a release (.github/workflows/wear-rig.yml), from
# start to kill-check. RIG_WIPE=1 to start the AVDs as new.
wear-rig-ci:
	$(BACKEND_DEV_ENV) $(WEAR_RIG) ci

wear-rig-stop:
	$(WEAR_RIG) stop
