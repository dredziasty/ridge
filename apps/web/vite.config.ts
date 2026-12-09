import { fileURLToPath, URL } from "node:url";
import { defineConfig } from "vite";
import tailwindcss from "@tailwindcss/vite";
import { svelte } from "@sveltejs/vite-plugin-svelte";

export default defineConfig({
  plugins: [tailwindcss(), svelte()],
  resolve: {
    alias: {
      "@": fileURLToPath(new URL("./src", import.meta.url)),
    },
  },
  optimizeDeps: {
    exclude: ["maplibre-gl"],
  },
  build: {
    rolldownOptions: {
      output: {
        codeSplitting: {
          groups: [
            {
              name: "three",
              test: /[\\/]node_modules[\\/]three[\\/]/,
            },
            {
              name: "maplibre",
              test: /[\\/]node_modules[\\/](maplibre-gl|pmtiles)[\\/]/,
            },
            {
              name: "otel",
              test: /[\\/]node_modules[\\/](@opentelemetry|web-vitals)[\\/]/,
            },
          ],
        },
      },
    },
  },
  server: {
    host: "127.0.0.1",
    strictPort: true,
    proxy: {
      "/api/": {
        target: "http://127.0.0.1:3001",
        changeOrigin: true,
        ws: true,
        rewrite: (path) => path.slice("/api".length),
      },
    },
  },
});
