import { themes as prismThemes } from "prism-react-renderer";
import type { Config } from "@docusaurus/types";
import type * as Preset from "@docusaurus/preset-classic";
import fs from "node:fs";
import path from "node:path";
import { caseOnlyRedirects, redirects } from "./redirects";

const caseSensitiveFs = !fs.existsSync(
  path.join(__dirname, "DOCUSAURUS.CONFIG.TS"),
);

const trackingId = (name: string, pattern: RegExp): string | undefined => {
  const id = process.env[name]?.trim();
  return id && pattern.test(id) ? id : undefined;
};
const gtmContainerId = trackingId("DOCS_GTM_CONTAINER_ID", /^GTM-[A-Z0-9]+$/);
const clarityProjectId = trackingId("DOCS_CLARITY_PROJECT_ID", /^[a-z0-9]+$/i);

const config: Config = {
  title: "Catalyst Docs",
  tagline: "Documentation for Catalyst",
  favicon: "img/favicon.ico",

  future: {
    v4: true,
  },

  url: "https://docs.catalyst.betterplatforms.net",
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
        ...(gtmContainerId && {
          googleTagManager: { containerId: gtmContainerId },
        }),
      } satisfies Preset.Options,
    ],
  ],

  headTags: clarityProjectId
    ? [
        {
          tagName: "script",
          attributes: {},
          innerHTML: `(function(c,l,a,r,i,t,y){c[a]=c[a]||function(){(c[a].q=c[a].q||[]).push(arguments)};t=l.createElement(r);t.async=1;t.src="https://www.clarity.ms/tag/"+i;y=l.getElementsByTagName(r)[0];y.parentNode.insertBefore(t,y);})(window,document,"clarity","script","${clarityProjectId}");`,
        },
      ]
    : [],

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
          "Ruby on Rails admin panel gem. These docs also ship inside the gem: run `bundle show better-platforms-catalyst` and read `docs-site/docs/` for docs matching the installed version.",
        generateMarkdownFiles: true,
        // The page an agent needs first; the rest follow in the default order.
        includeOrder: [
          "docs/getting-started/agents.md",
          "docs/getting-started/*.md",
        ],
      },
    ],
  ],

  themeConfig: {
    colorMode: {
      respectPrefersColorScheme: true,
    },
    navbar: {
      title: "Catalyst",
      logo: {
        alt: "BetterPlatforms",
        src: "img/better-platforms-mark.svg",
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
