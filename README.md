# Build fragments

Make fragments for cim workspaces. cim includes `build/<git>.mk` for every git in a
workspace, so a fragment is named after the git it belongs to.

| Fragment | Git | Provides |
|---|---|---|
| `datax-rt-framework.mk` | `datax-rt-framework` | `datax-rt-framework-{build,clean,test,flash,help,run}`, west and Zephyr setup, example discovery |

The phase targets (`datax-rt-framework-<phase>`) are wired to the workspace `sdk-<phase>`
targets by cim, so the manifest does not repeat them.

Use it from a target's `sdk.yml`:

```yaml
gits:
  - name: build
    url: <url of this repository>
    commit: <branch or tag>
```
