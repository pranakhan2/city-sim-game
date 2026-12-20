## The game's name and version, read from Project Settings (static helpers).
##
## The working title lives in ONE place - Project Settings > Application >
## Config > Name ([code]application/config/name[/code]) - and the version in
## [code]application/config/version[/code]. Everything that shows them (the
## logo, the About panel, the corner version label) asks here, so renaming
## the game later is a one-line change in project.godot.
class_name GameInfo
extends RefCounted

## Project setting holding the game's (working) title.
const TITLE_SETTING: String = "application/config/name"

## Project setting holding the version string, e.g. "0.1.0".
const VERSION_SETTING: String = "application/config/version"

## Shown if a setting is missing, so the UI never displays an empty string.
const FALLBACK_TITLE: String = "Untitled Game"
const FALLBACK_VERSION: String = "0.0.0"

## Prefix of the short version label ("v0.1.0").
const VERSION_LABEL_FORMAT: String = "v%s"


## The game's title, e.g. "City Sim Game".
static func get_title() -> String:
	var title: String = String(ProjectSettings.get_setting(TITLE_SETTING, ""))
	return title if not title.is_empty() else FALLBACK_TITLE


## The bare version string, e.g. "0.1.0".
static func get_version() -> String:
	var version: String = String(ProjectSettings.get_setting(VERSION_SETTING, ""))
	return version if not version.is_empty() else FALLBACK_VERSION


## The short version label for screen corners, e.g. "v0.1.0".
static func get_version_label() -> String:
	return VERSION_LABEL_FORMAT % get_version()
