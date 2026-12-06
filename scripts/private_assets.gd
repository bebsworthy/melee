## The git-ignored `assets/_private/` folder (prototype-only assets that
## can't be redistributed: mocap takes, AI-generated sounds). Everything that
## reads it must work without it, as in a fresh clone of the public repo.
## `tools/run_tests.sh --no-private` sets MELEE_NO_PRIVATE=1 to test that here.
class_name PrivateAssets
extends RefCounted

const ROOT := "res://assets/_private"


## True if private assets may be used (the folder can still lack a file).
static func enabled() -> bool:
	return OS.get_environment("MELEE_NO_PRIVATE") == ""


static func exists(path: String) -> bool:
	return enabled() and ResourceLoader.exists(path)


static func dir_exists(path: String) -> bool:
	return enabled() and DirAccess.dir_exists_absolute(path)
