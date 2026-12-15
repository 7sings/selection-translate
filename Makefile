.PHONY: build test install check-service
build:
	Scripts/build.sh

test:
	Scripts/test.sh

install:
	Scripts/install.sh

check-service:
	swift Scripts/CheckService.swift
