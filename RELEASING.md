Releasing EkiBoot
=================

Releases are built and attached automatically by GitHub Actions. You do not need to build the app on your Mac.

Create a release
----------------

1. Push your changes to the default branch on GitHub.
2. On the repository page, click **Releases** in the right sidebar.
3. Click **Draft a new release**.
4. In **Choose a tag**, type a version such as `v1.0.0`, then click **Create new tag: v1.0.0 on publish**. If the tag already exists, select it instead.
5. Set the title, for example `EkiBoot 1.0.0`.
6. Write a few lines about what changed.
7. Click **Publish release**.
8. Wait a couple of minutes. The **Release** workflow builds a universal app and attaches:
   * `EkiBoot-v1.0.0-macOS.dmg` — recommended; open it and double-click `EkiBoot.app`, or drag it to Applications
   * `EkiBoot-v1.0.0-macOS.zip`
   * `SHA256SUMS.txt`

   Refresh the release page if the files do not appear immediately.

Change the app version
----------------------

The tag name does not change the version shown by macOS. Before publishing, update `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist` and commit that change.

If the upload fails
-------------------

* Open the **Actions** tab and read the failed **Release** run.
* Check **Settings → Actions → Workflow permissions** and make sure **Read and write permissions** is selected.
* Re-run the job from the Actions page. The workflow uses `--clobber`, so it safely replaces existing assets.

What users download
-------------------

Both downloads contain `EkiBoot.app` and `INSTALL.txt`. The DMG also includes an `Applications` shortcut. They run on Apple Silicon and Intel Macs with macOS 12 or later. Because the app is ad-hoc signed, macOS may ask users to right-click and choose **Open**, or to run:

```bash
xattr -cr /Applications/EkiBoot.app
```
