import type { MetadataRoute } from "next";
import { siteConfig } from "@/lib/site";

export default function sitemap(): MetadataRoute.Sitemap {
  const publicRoutes = ["", "/about", "/services", "/approach", "/faqs", "/contact"];
  return publicRoutes.map((route) => ({
    url: siteConfig.url + route,
    changeFrequency: route === "" ? "weekly" : "monthly",
    priority: route === "" ? 1 : 0.7,
  }));
}
