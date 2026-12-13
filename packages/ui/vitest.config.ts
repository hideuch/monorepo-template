import path from "node:path";

import react from "@vitejs/plugin-react";
import { defineProject } from "vite-plus";
import { playwright } from "vite-plus/test/browser-playwright";

export default defineProject({
  plugins: [react()],
  resolve: {
    alias: {
      "@": path.resolve(import.meta.dirname, "./src"),
    },
  },
  test: {
    name: "ui-browser",
    include: ["src/**/*.browser.test.tsx"],
    browser: {
      enabled: true,
      headless: true,
      provider: playwright(),
      instances: [{ browser: "chromium" }],
    },
  },
});
