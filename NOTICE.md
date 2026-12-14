# Notice

The packaging in this repository (Dockerfile, entrypoint, healthcheck and
automation) is licensed under **GNU Affero General Public License v3.0 only**
(`AGPL-3.0-only`). The full license text is in [`LICENSE`](LICENSE).

This repository is an independent container packaging project. It is not an
official DeepSeek distribution.

## Upstream software

- **DeepSeek Harness** (`@deepseek-ai/dsh`) is developed by DeepSeek and is
  licensed under the MIT License. Its license text is preserved in
  [`licenses/DEEPSEEK-HARNESS-MIT.txt`](licenses/DEEPSEEK-HARNESS-MIT.txt).
- The container is based on the official `node:26.13.1-bookworm-slim` image
  from Docker Official Images. Node.js and its bundled dependencies, Debian
  packages, and the npm dependencies installed into the image retain their own
  respective licenses and notices.

The AGPL license for this packaging does not replace or override any upstream
license. Redistributing the built image should preserve the applicable license
and notice files from the image's software components.
