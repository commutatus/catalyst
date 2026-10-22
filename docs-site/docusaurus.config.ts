import { themes as prismThemes } from "prism-react-renderer";
import type { Config } from "@docusaurus/types";
import type * as Preset from "@docusaurus/preset-classic";

const config: Config = {
  title: "CM Admin Docs",
  tagline: "Documentation for CM Admin",
  favicon: "img/favicon.ico",

  future: {
    v4: true
  },

  url: "https://docs.cm-admin.commutatus.com",
  baseUrl: "/",

  organizationName: "commutatus",
  projectName: "cm-admin",
  deploymentBranch: "main",
  trailingSlash: false,

  onBrokenLinks: "throw",

  i18n: {
    defaultLocale: "en",
    locales: ["en"]
  },

  presets: [
    [
      "classic",
      {
        docs: {
          sidebarPath: "./sidebars.ts"
        },
        blog: false,
        theme: {
          customCss: "./src/css/custom.css"
        }
      } satisfies Preset.Options
    ]
  ],

  plugins: [
    [
      require.resolve("docusaurus-plugin-search-local"),
      {
        indexDocs: true,
        indexBlog: false,
        indexPages: false,
        docsRouteBasePath: "/docs",
        hashed: true
      }
    ],
    [
      "docusaurus-plugin-llms",
      {
        title: "CM Admin (Catalyst)",
        description:
          "Ruby on Rails admin panel gem. These docs also ship inside the gem: run `bundle show cm-admin` and read `docs-site/docs/` for docs matching the installed version.",
        generateMarkdownFiles: true
      }
    ]
  ],

  themeConfig: {
    colorMode: {
      respectPrefersColorScheme: true
    },
    navbar: {
      title: "CM Admin",
      logo: {
        alt: "Commutatus Logo",
        src: "img/logo.png"
      },
      items: [
        {
          type: "docSidebar",
          sidebarId: "tutorialSidebar",
          position: "left",
          label: "Docs"
        },
        {
          to: "/docs/cm-graphql",
          label: "CM GraphQL",
          position: "left"
        },
        {
          to: "/docs/Deployment/",
          label: "Deployment Docs",
          position: "left"
        },
        {
          href: "https://github.com/commutatus/cm-admin",
          label: "GitHub",
          position: "right"
        }
      ]
    },
    prism: {
      theme: prismThemes.github,
      darkTheme: prismThemes.dracula,
      additionalLanguages: ["ruby", "scss"]
    }
  } satisfies Preset.ThemeConfig
};

export default config;
