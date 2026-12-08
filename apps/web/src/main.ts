import { mount } from "svelte";
import "./app.css";

import App from "./App.svelte";
import { initWebTelemetry } from "@/shared/telemetry";

const app = mount(App, {
  target: document.getElementById("app")!,
});

export default app;

void initWebTelemetry();

if ("serviceWorker" in navigator) {
  navigator.serviceWorker.register("/sw.js").catch(console.error);
}