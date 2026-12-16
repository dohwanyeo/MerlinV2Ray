import { defineConfig } from "astro/config";
import tailwindcss from "@tailwindcss/vite";

const isPages = process.env.PUBLIC_SITE_TARGET === "pages";

export default defineConfig({
  site: isPages ? "https://dohwanyeo.github.io" : "https://merlinv2ray.com",
  base: isPages ? "/MerlinV2Ray" : "/",
  trailingSlash: "always",
  build: {
    format: "directory",
  },
  vite: {
    plugins: [tailwindcss()],
  },
});
