import { bindings, defineConfig, triggers } from "cf/config";

export default defineConfig(({ mode }) => {
  const isProd = !mode || mode === "production";
  return {
    worker: {
      name: isProd ? "merlinv2ray" : `merlinv2ray-${mode}`,
      entrypoint: "./worker/index.mjs",
      compatibilityDate: "2026-11-01",
      assets: {
        binding: "ASSETS",
        runWorkerFirst: true,
      },
      env: {
        SITE_ORIGIN: bindings.text("https://merlinv2ray.com"),
      },
      triggers: isProd
        ? [
            triggers.fetch({ pattern: "merlinv2ray.com/*" }),
            triggers.fetch({ pattern: "www.merlinv2ray.com/*" }),
          ]
        : [],
    },
  };
});
