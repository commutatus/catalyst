import { themes as prismThemes } from "prism-react-renderer";
import type { Config } from "@docusaurus/types";
import type * as Preset from "@docusaurus/preset-classic";
import fs from "node:fs";
import path from "node:path";
import { caseOnlyRedirects, redirects } from "./redirects";

const caseSensitiveFs = !fs.existsSync(
  path.join(__dirname, "DOCUSAURUS.CONFIG.TS"),
);

const config: Config = {
  title: "Catalyst Docs",
  tagline: "Documentation for Catalyst",
  favicon: "img/favicon.ico",

  future: {
    v4: {
      removeLegacyPostBuildHeadAttribute: true,
      useCssCascadeLayers: true,
      siteStorageNamespacing: true,
      mdx1CompatDisabledByDefault: true,
    },
  },

  url: "https://docs.catalyst.commutatus.com",
  baseUrl: "/",

  organizationName: "commutatus",
  projectName: "Catalyst",
  deploymentBranch: "main",
  trailingSlash: false,

  onBrokenLinks: "throw",

  i18n: {
    defaultLocale: "en",
    locales: ["en"],
  },

  markdown: {
    mermaid: true,
  },

  presets: [
    [
      "classic",
      {
        docs: {
          sidebarPath: "./sidebars.ts",
          async sidebarItemsGenerator({
            defaultSidebarItemsGenerator,
            ...args
          }) {
            const items = await defaultSidebarItemsGenerator(args);
            if (args.item.dirName !== ".") return items;
            return items.filter(
              (item) =>
                !(item.type === "category" && item.customProps?.ownSidebar),
            );
          },
        },
        blog: false,
        theme: {
          customCss: "./src/css/custom.css",
        },
      } satisfies Preset.Options,
    ],
  ],

  plugins: [
    [
      "@docusaurus/plugin-client-redirects",
      {
        redirects: caseSensitiveFs
          ? [...redirects, ...caseOnlyRedirects]
          : redirects,
      },
    ],
    [
      require.resolve("docusaurus-plugin-search-local"),
      {
        indexDocs: true,
        indexBlog: false,
        indexPages: false,
        docsRouteBasePath: "/docs",
        hashed: true,
      },
    ],
    [
      "docusaurus-plugin-llms",
      {
        title: "Catalyst",
        description:
          "Ruby on Rails admin panel gem. These docs also ship inside the gem: run `bundle show Catalyst` and read `docs-site/docs/` for docs matching the installed version.",
        generateMarkdownFiles: true,
      },
    ],
  ],

  themes: ["@docusaurus/theme-mermaid"],

  themeConfig: {
    colorMode: {
      respectPrefersColorScheme: true,
    },
    navbar: {
      title: "Catalyst",
      logo: {
        alt: "Commutatus Logo",
        src: "img/logo.png",
      },
      items: [
        {
          type: "docSidebar",
          sidebarId: "docsSidebar",
          position: "left",
          label: "Docs",
        },
        {
          type: "docSidebar",
          sidebarId: "releaseNotesSidebar",
          position: "left",
          label: "Release Notes",
        },
        {
          type: "docSidebar",
          sidebarId: "contributingSidebar",
          position: "left",
          label: "Contributing",
        },
        {
          href: "https://github.com/commutatus/catalyst",
          label: "GitHub",
          position: "right",
        },
      ],
    },
    prism: {
      theme: prismThemes.github,
      darkTheme: prismThemes.dracula,
      additionalLanguages: ["ruby", "scss"],
    },
  } satisfies Preset.ThemeConfig,
};

export default config;
