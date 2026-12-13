// vp migrate: merged .oxlintrc.json (866b759ff484837cf27d05d3113f00c2).
import { defineConfig } from "vite-plus";

export default defineConfig({
  fmt: {
    ignorePatterns: ["apps/web/src/routeTree.gen.ts", "apps/web/src/styles.css"],
    tabWidth: 2,
    useTabs: false,
    singleQuote: false,
    sortImports: true,
  },
  lint: {
    categories: {
      correctness: "error",
    },
    ignorePatterns: ["apps/web/src/routeTree.gen.ts"],
    overrides: [
      {
        files: ["infra/sst.config.ts"],
        rules: {
          "typescript/triple-slash-reference": "off",
        },
      },
    ],
    options: {
      typeAware: true,
    },
    jsPlugins: [
      {
        name: "vite-plus",
        specifier: "vite-plus/oxlint-plugin",
      },
    ],
    rules: {
      "vite-plus/prefer-vite-plus-imports": "error",
    },
  },
});
