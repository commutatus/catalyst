import type { ReactNode } from "react";
import Link from "@docusaurus/Link";
import Layout from "@theme/Layout";
import Heading from "@theme/Heading";
import CodeBlock from "@theme/CodeBlock";
import ThemedImage from "@theme/ThemedImage";
import useBaseUrl from "@docusaurus/useBaseUrl";
import React from "react";

import styles from "./index.module.css";

const EXAMPLE = `catalyst do
  actions only: %i[index show new create edit update destroy]

  index do
    filter %i[title], :search, placeholder: "Search"
    column :title
    column :status, field_type: :badge,
      badge_class: {
        draft: "ct-badge-yellow",
        published: "ct-badge-green"
      }
  end
end`;

type Feature = { title: string; description: string; to: string };

const FEATURES: Feature[] = [
  {
    title: "Views",
    description:
      "Index pages as tables, cards or kanban boards, plus show pages, forms, tabs and sections.",
    to: "/docs/views",
  },
  {
    title: "Fields",
    description:
      "Field types, selects, badges, conditional fields and nested forms, declared in one line each.",
    to: "/docs/fields",
  },
  {
    title: "Filters & Search",
    description:
      "Advanced filters, global search and saved views, so teams find the right records fast.",
    to: "/docs/filters-search",
  },
  {
    title: "Actions",
    description:
      "Custom, bulk and grouped actions, CSV imports, state machines and multi-step forms.",
    to: "/docs/actions",
  },
  {
    title: "Access Control",
    description:
      "Authentication, OTP login and role-based permissions down to individual actions.",
    to: "/docs/access-control",
  },
  {
    title: "Platform features",
    description:
      "Dashboards, record history, comments, webhooks, cron jobs, an MCP server and mobile apps.",
    to: "/docs/features",
  },
];

export default function Home(): ReactNode {
  return (
    <Layout
      title="Catalyst Docs"
      description="Catalyst is a Ruby on Rails engine that builds a complete admin panel from a DSL in your models."
    >
      <main>
        <section className={styles.hero}>
          <ThemedImage
            className={styles.brand}
            alt="BetterPlatforms"
            sources={{
              light: useBaseUrl("/img/better-platforms-logo-light.svg"),
              dark: useBaseUrl("/img/better-platforms-logo-dark.svg"),
            }}
          />
          <Heading as="h1" className={styles.title}>
            Catalyst
          </Heading>
          <p className={styles.tagline}>
            A Ruby on Rails engine that turns a few lines of DSL in your models
            into a complete admin panel: listings, forms, filters, actions,
            roles and more.
          </p>
          <div className={styles.buttons}>
            <Link
              className="button button--primary button--lg"
              to="/docs/getting-started/quickstart"
            >
              Get started
            </Link>
            <Link
              className="button button--secondary button--outline button--lg"
              to="/docs"
            >
              Read the docs
            </Link>
          </div>
        </section>

        <section className={styles.example}>
          <div className={styles.exampleText}>
            <Heading as="h2">Describe it once, get the whole panel</Heading>
            <p>
              Declare what each page shows in a concern on your model. Catalyst
              renders the index, show and form pages, wires up filters and
              actions, and enforces your roles, with no controllers or views to
              write.
            </p>
            <Link to="/docs/getting-started/installation">
              Install Catalyst →
            </Link>
          </div>
          <div className={styles.exampleCode}>
            <CodeBlock
              language="ruby"
              title="app/models/concerns/catalyst/admin/blog_post.rb"
            >
              {EXAMPLE}
            </CodeBlock>
          </div>
        </section>

        <section className={styles.features}>
          {FEATURES.map((feature) => (
            <Link key={feature.title} to={feature.to} className={styles.card}>
              <Heading as="h3">{feature.title}</Heading>
              <p>{feature.description}</p>
            </Link>
          ))}
        </section>
      </main>

      <footer className={styles.footer}>
        © {new Date().getFullYear()} · Developed by{" "}
        <a
          href="https://www.commutatus.com/"
          target="_blank"
          rel="noopener noreferrer"
        >
          Commutatus
        </a>
      </footer>
    </Layout>
  );
}
