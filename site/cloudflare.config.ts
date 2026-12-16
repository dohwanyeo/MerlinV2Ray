import { bindings, defineConfig, triggers } from "cf/config";

export default defineConfig(({ mode }) => {
  const isProd = !mode || mode === "production";
  return {
    worker: {
      name: isProd ? "merlinv2ray" : `merlinv2ray-${mode}`,
      entrypoint: "./worker/index.mjs",
      compatibilityDate: "2026-12-15",
      assets: {
        htmlHandling: "auto-trailing-slash",
        notFoundHandling: "404-page",
        runWorkerFirst: true,
      },
      env: {
        ASSETS: bindings.assets(),
        SITE_ORIGIN: bindings.text("https://merlinv2ray.com"),
      },
      triggers: isProd
        ? [
            triggers.fetch({ pattern: "merlinv2ray.com/*", zone: "merlinv2ray.com" }),
            triggers.fetch({ pattern: "www.merlinv2ray.com/*", zone: "merlinv2ray.com" }),
          ]
        : [],
    },
  };
});
