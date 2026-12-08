import js from "@eslint/js";
import { defineConfig, globalIgnores } from "eslint/config";
import prettier from "eslint-config-prettier";
import compat from "eslint-plugin-compat";
import importPlugin from "eslint-plugin-import";
import noUnsanitized from "eslint-plugin-no-unsanitized";
import unicorn from "eslint-plugin-unicorn";
import globals from "globals";

// Globals provided by importmap-pinned or vendored dependencies, or set on
// `window` by host apps / Slim templates at runtime.
const catalystGlobals = {
  $: "readonly",
  jQuery: "readonly",
  bootstrap: "readonly",
  echarts: "readonly",
  flatpickr: "readonly",
  intlTelInput: "readonly",
  LocalTime: "readonly",
  moment: "readonly",
  pako: "readonly",
  select2: "readonly",
  Sortable: "readonly",
  Stimulus: "readonly",
  toastMessage: "readonly",
  TomSelect: "readonly",
  Turbo: "readonly",
  TurndownService: "readonly",
};

export default defineConfig([
  globalIgnores([
    "node_modules/",
    "vendor/",
    "app/assets/stylesheets/catalyst/dependency/",
    "docs-site/",
    "tmp/",
    "coverage/",
    "feature-app/{vendor,gemfiles,public,tmp,storage,log,coverage}/",
    "feature-app/app/assets/builds/",
    "**/*.min.js",
  ]),
  js.configs.recommended,
  // Flags Web/ES APIs unsupported by our browserslist targets. This repo ships
  // untranspiled ESM to the browser, so this check replaces a transpiler.
  compat.configs["flat/recommended"],
  {
    languageOptions: {
      ecmaVersion: "latest",
      sourceType: "module",
      globals: {
        ...globals.browser,
        ...globals.es2024,
        ...catalystGlobals,
      },
    },
    linterOptions: {
      // Flag eslint-disable comments that no longer suppress anything so the
      // annotated exceptions below don't silently go stale.
      reportUnusedDisableDirectives: "warn",
    },
    plugins: {
      import: importPlugin,
      "no-unsanitized": noUnsanitized,
      unicorn,
    },
    settings: {
      "import/internal-regex": "^catalyst/",
    },
    rules: {
      "no-unused-vars": [
        "error",
        {
          argsIgnorePattern: "^_",
          caughtErrorsIgnorePattern: "^_",
          destructuredArrayIgnorePattern: "^_",
        },
      ],
      "no-empty": ["error", { allowEmptyCatch: true }],
      eqeqeq: ["error", "always", { null: "ignore" }],
      "no-var": "error",
      "prefer-const": "error",
      "no-nested-ternary": "error",
      "no-unneeded-ternary": "error",
      "prefer-template": "error",
      "dot-notation": "error",
      "prefer-rest-params": "error",
      "prefer-arrow-callback": "error",
      "object-shorthand": "error",
      radix: "error",
      "no-else-return": "error",
      "no-lonely-if": "error",
      "operator-assignment": "error",
      "logical-assignment-operators": "error",
      "no-console": ["error", { allow: ["warn", "error"] }],
      "default-case": "error",
      "no-alert": "warn",
      "max-depth": ["warn", 4],
      // DOM XSS: flags unsanitized values assigned to innerHTML/outerHTML and
      // passed to insertAdjacentHTML/document.write.
      "no-unsanitized/method": "error",
      "no-unsanitized/property": "error",
      "import/order": [
        "error",
        {
          groups: [
            "builtin",
            "external",
            "internal",
            "parent",
            "sibling",
            "index",
          ],
          "newlines-between": "always",
          alphabetize: { order: "asc", caseInsensitive: true },
        },
      ],
      // Advisory nudges toward modern DOM APIs; kept at warn so the legacy
      // jQuery modules don't fail CI while they're being phased out.
      "unicorn/prefer-add-event-listener": "warn",
      "unicorn/prefer-dom-node-text-content": "warn",
      "unicorn/prefer-modern-dom-apis": "warn",
      "unicorn/prefer-query-selector": "warn",
    },
  },
  {
    files: ["app/assets/javascripts/catalyst/controllers/**/*.js"],
    rules: {
      "no-restricted-imports": [
        "error",
        {
          paths: [
            {
              name: "jquery",
              message:
                "jQuery is legacy-only (modules/). Stimulus controllers use DOM APIs.",
            },
          ],
        },
      ],
    },
  },
  prettier,
]);
