import type { Metadata, Viewport } from "next";
import { PublicSiteHeader } from "@/components/public-site-header";
import { PublicSiteFooter } from "@/components/public-site-footer";
import { siteConfig } from "@/lib/site";
import "./globals.css";

export const metadata: Metadata = {
  metadataBase: new URL(siteConfig.url),
  title: {
    default: "Mukalp Healing | Counselling and Wellbeing",
    template: "%s | Mukalp Healing",
  },
  description: siteConfig.description,
  applicationName: siteConfig.name,
  openGraph: {
    type: "website",
    siteName: siteConfig.name,
    title: "Mukalp Healing | Counselling and Wellbeing",
    description: siteConfig.description,
    url: siteConfig.url,
    images: [{ url: siteConfig.logo, alt: "Mukalp Healing Space logo" }],
  },
  twitter: {
    card: "summary_large_image",
    title: "Mukalp Healing | Counselling and Wellbeing",
    description: siteConfig.description,
    images: [siteConfig.logo],
  },
  icons: { icon: siteConfig.logo, apple: siteConfig.logo },
};

export const viewport: Viewport = {
  themeColor: "#f7f6f1",
  width: "device-width",
  initialScale: 1,
};

const organizationJsonLd = {
  "@context": "https://schema.org",
  "@type": "Organization",
  name: siteConfig.name,
  url: siteConfig.url,
  logo: siteConfig.url + siteConfig.logo,
  description: siteConfig.description,
};

const websiteJsonLd = {
  "@context": "https://schema.org",
  "@type": "WebSite",
  name: siteConfig.name,
  url: siteConfig.url,
  inLanguage: "en-IN",
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en-IN">
      <body>
        <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(organizationJsonLd) }} />
        <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(websiteJsonLd) }} />
        <PublicSiteHeader />
        {children}
        <PublicSiteFooter />
      </body>
    </html>
  );
}
