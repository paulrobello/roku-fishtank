import { defineConfig } from "@playwright/test";

// Local gate only (browser tests do not run in CI). Renders on the real GPU; PW_GPU=swiftshader opts into
// software GL. Port 8139 is reserved for this isolated server, separate from `make dev` on 8138.
const gpu: string = process.env.PW_GPU ?? "metal";
const gpuArgs: string[] =
  gpu === "metal"
    ? ["--use-angle=metal", "--enable-gpu", "--ignore-gpu-blocklist"]
    : ["--use-angle=swiftshader", "--enable-unsafe-swiftshader"];
// PW_PORT moves the isolated server off 8139 when another worktree's gate holds it.
const port: string = process.env.PW_PORT ?? "8139";

export default defineConfig({
  testDir: "tests/visual",
  outputDir: "test-results",
  snapshotPathTemplate: "{testDir}/__screenshots__/{arg}{ext}",
  workers: 1,
  fullyParallel: false,
  retries: 0,
  reporter: [["list"]],
  timeout: 60_000,
  expect: {
    // The canvas can lag several seconds behind the preview's "frozen" signal when the host is
    // busy, so a screenshot waits longer than the default for a stable frame.
    toHaveScreenshot: { maxDiffPixelRatio: 0.001, threshold: 0.02, timeout: 15_000 },
  },
  use: {
    baseURL: `http://localhost:${port}`,
    channel: "chromium",
    headless: true,
    viewport: { width: 1920, height: 1080 },
    deviceScaleFactor: 1,
    launchOptions: { args: gpuArgs },
  },
  webServer: {
    command: `bunx --bun vite --config preview/vite.config.ts --port ${port} --strictPort`,
    url: `http://localhost:${port}/`,
    reuseExistingServer: false,
    timeout: 30_000,
  },
});
