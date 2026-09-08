# Authoring Guide

This document defines how to author app manifests consumed by `BWAppManager`.

## Manifest Location

Place one of these files under discovery roots:

- `bw_app_manifest.json`
- `manifest.json`

Discovery roots can be set with:

- `openBWAppManager('<path1>;<path2>')` on Windows
- environment variable `BW_APP_MANIFEST_DIRS`

## Minimal Manifest

```json
{
  "version": 1,
  "apps": [
    {
      "id": "bw_example_app",
      "name": "BW Example App",
      "type": "matlab_function",
      "launchTarget": "openBWExampleApp",
      "sourcePath": ".",
      "workingDir": ".",
      "enabled": true
    }
  ]
}
```

Use `resources/bw_app_manifest.template.json` as the canonical template.

## Key App Fields

- `id`: stable unique ID
- `name`: display name
- `description`: card tooltip text
- `type`: `matlab_function`, `matlab_command`, `matlab_script`, `executable`, or `command`
- `launchTarget`: function/script/exe target depending on `type`
- `sourcePath`: base folder for app content
- `workingDir`: working directory for launch
- `iconPath`: optional icon file path
- `enabled`: `true` or `false`

Relative paths are resolved relative to the manifest file folder.

## Beta and Release Flagging

`BWAppManager` supports both explicit flags and inferred version metadata.

### Preferred explicit flags

- `isBeta`
- `beta`
- `betaFlag`
- `metadata.beta` / `metadata.isBeta`
- `meta.beta` / `meta.isBeta`

### Version-based inference

The manager can infer beta from `version` object/text fields, including:

- `version.channel` / `releaseChannel`
- `version.stage`
- `version.status`
- `version.tag`
- `version.label`

Typical classifications:

- Beta: `13a`, `2.5.0-beta`, `alpha`, `preview`, `rc1`, `dev`
- Released: `2.52`, `2.5.0`, `release`, `stable`, `ga`, `R2024b`

## Manifest-Level Defaults

If app entries omit beta/version metadata, manifest-level fields are inherited where present:

- top-level `version` object/text
- top-level `isBeta` / `beta` / `betaFlag`
- top-level `metadata` / `meta`

## Authoring Recommendations

1. Keep `id` stable across releases.
2. Prefer explicit `isBeta` for deterministic behavior.
3. Use `version.channel` with `release` or `beta` if you want metadata-driven filtering.
4. Keep icon paths local to the repo and validate they exist.
5. Test discovery with:

```matlab
openBWAppManager('C:\ProgramData\BowersWilkins\Apps');
```
