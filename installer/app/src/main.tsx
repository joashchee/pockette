import React from "react";
import ReactDOM from "react-dom/client";
import "./App.css";
import "./ui/progress/progress.css";
import "./ui/errors/errors.css";
import "./ui/glyphs/glyphs.css";
import "./ui/theme/palettes.css";
import "./ui/theme/ansiapps-base.css";
import "./ansiapps-theme.css";
import App from "./App";
import { theme } from "./theme";

theme.applyPalette(theme.loadPalette());
theme.applyTheme(theme.loadTheme());

ReactDOM.createRoot(document.getElementById("root") as HTMLElement).render(
  <React.StrictMode>
    <App />
  </React.StrictMode>,
);
