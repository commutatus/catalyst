import type { ReactNode } from "react";
import Link from "@docusaurus/Link";
import Layout from "@theme/Layout";
import Heading from "@theme/Heading";
import useBaseUrl from "@docusaurus/useBaseUrl";
import React from "react";

export default function Home(): ReactNode {
  const logoUrl = useBaseUrl("/img/logo.png");
  return (
    <Layout title="Catalyst Docs" description="Documentation for Catalyst">
      <main
        style={{
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          justifyContent: "center",
          minHeight: "60vh",
          padding: "2rem",
        }}
      >
        <img
          src={logoUrl}
          alt="Catalyst Logo"
          style={{ width: "120px", marginBottom: "1rem" }}
        />
        <Heading as="h1">This is Catalyst Docs</Heading>
        <p style={{ fontSize: "1.2rem", marginBottom: "2rem" }}>
          Documentation for the Catalyst gem
        </p>
        <Link className="button button--primary button--lg" to="/docs">
          View Documentation
        </Link>
      </main>

      <footer
        style={{
          width: "100%",
          textAlign: "center",
          padding: "1.5rem 0",
          borderTop: "1px solid var(--ifm-toc-border-color)",
          marginTop: "3rem",
          fontSize: "0.95rem",
          position: "absolute",
          bottom: "0",
        }}
      >
        © {new Date().getFullYear()} · Developed by{" "}
        <a
          href="https://www.commutatus.com/"
          target="_blank"
          rel="noopener noreferrer"
          style={{ color: "var(--ifm-link-color)", fontWeight: 500 }}
        >
          Commutatus
        </a>
      </footer>
    </Layout>
  );
}
