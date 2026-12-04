export interface DfmMetrics {
  min_wall_above_mount_mm: number | null;
  requested_wall_above_mount_mm: number | null;
  base_auto_thickened: boolean;
  effective_base_mm: number;
  groove_over_mount: boolean;
  label_mount_overlap: boolean;
  label_bottom_omitted: boolean;
  label_clipped_ratio: number;
  insert_width_mm: number;
  clearance_mm: number;
  total_height_mm: number;
  relief_height_mm: number;
  max_slope_deg: number;
  mount_pockets_placed: number;
  mount_pockets_requested: number;
}

export type DfmSeverity = "error" | "warning" | "info";

export interface DfmAlert {
  id: string;
  severity: DfmSeverity;
  badge: string;
  detail: string;
  fixHint: string;
}

export function evaluateDfmAlerts(dfm: DfmMetrics | null | undefined): DfmAlert[] {
  if (!dfm) return [];

  const alerts: DfmAlert[] = [];

  // 1. Grubość ścianki nad gniazdem magnesu / keyhole
  const wallCheck =
    dfm.requested_wall_above_mount_mm ?? dfm.min_wall_above_mount_mm;
  if (wallCheck !== null) {
    if (wallCheck < 0.4) {
      const autoNote = dfm.base_auto_thickened
        ? ` Generator automatycznie pogrubił bazę do ${dfm.effective_base_mm.toFixed(1)} mm, aby zapobiec przebiciu.`
        : "";
      const grooveNote = dfm.groove_over_mount
        ? " Rowek trasy przechodzi bezpośrednio nad gniazdem."
        : "";
      alerts.push({
        id: "thin-wall-critical",
        severity: "error",
        badge: `Ścianka nad gniazdem: ${wallCheck.toFixed(1)} mm`,
        detail: `Zbyt cienka ścianka między gniazdem mocowania a dnem rowka (< 0.4 mm).${grooveNote}${autoNote}`,
        fixHint: `Zwiększ „Grubość podstawy” do min. ${(dfm.effective_base_mm + 0.3).toFixed(1)} mm lub zmniejsz głębokość wnęki.`,
      });
    } else if (wallCheck < 1.0) {
      const grooveNote = dfm.groove_over_mount
        ? " Rowek trasy przebiega dokładnie nad wnęką."
        : "";
      alerts.push({
        id: "thin-wall-warn",
        severity: "warning",
        badge: `Cienka ścianka: ${wallCheck.toFixed(1)} mm`,
        detail: `Ścianka nad gniazdem mocowania ma poniżej 1.0 mm (${wallCheck.toFixed(2)} mm).${grooveNote}`,
        fixHint:
          "Zwiększ grubość podstawy o 0.5–1.0 mm lub zmniejsz głębokość wnęki, aby uzyskać solidne mostkowanie (min. 5 warstw przy 0.2 mm).",
      });
    }
  }

  // 2. Niedopasowanie liczby gniazd mocowania do rozmiaru / kształtu płytki
  if (
    dfm.mount_pockets_requested > 0 &&
    dfm.mount_pockets_placed < dfm.mount_pockets_requested
  ) {
    alerts.push({
      id: "mount-fit",
      severity: "warning",
      badge: `Mocowanie: ${dfm.mount_pockets_placed}/${dfm.mount_pockets_requested}`,
      detail:
        dfm.mount_pockets_placed === 0
          ? "Wybrane mocowanie nie mieści się bezpiecznie wewnątrz obrysu płytki."
          : `Zmieściło się tylko ${dfm.mount_pockets_placed} z ${dfm.mount_pockets_requested} gniazd na magnesy.`,
      fixHint:
        "Zwiększ „Dłuższy bok”, zmniejsz średnicę magnesu lub przełącz układ mocowania na 1× / 2×.",
    });
  }

  // 3. Kolizja graweru na spodzie z wnęką na magnes / krawędzią
  if (dfm.label_bottom_omitted) {
    alerts.push({
      id: "bottom-label-omitted",
      severity: "warning",
      badge: "Grawer na spodzie pominięty",
      detail:
        "Brak wystarczającego wolnego miejsca na spodzie modelu między krawędzią a wnęką mocowania.",
      fixHint:
        "Zmniejsz średnicę magnesu, wybierz 2×/4× magnesy lub przełącz napis na „Tabliczkę” czołową.",
    });
  } else if (dfm.label_mount_overlap) {
    const pct = Math.round(dfm.label_clipped_ratio * 100);
    alerts.push({
      id: "bottom-label-overlap",
      severity: "warning",
      badge: "Kolizja graweru z mocowaniem",
      detail:
        pct > 0
          ? `Około ${pct}% powierzchni graweru na spodzie zachodzi na gniazdo mocowania lub krawędź kształtu.`
          : "Grawer na spodzie jest mocno ściśnięty przez wnękę mocowania i może być nieczytelny na dyszy 0.4 mm.",
      fixHint:
        "Zmniejsz rozmiar liter, skróć napis albo przełącz umiejscowienie na „Tabliczkę”.",
    });
  }

  // 4. Szerokość wkładki / skrajny luz montażowy
  if (dfm.insert_width_mm < 1.6) {
    alerts.push({
      id: "thin-insert",
      severity: "warning",
      badge: `Krucha wkładka (${dfm.insert_width_mm.toFixed(1)} mm)`,
      detail:
        "Wkładka węższa niż 1.6 mm ma mniej niż 4 ścieżki na dyszy 0.4 mm i łatwo ją złamać przy wkładaniu.",
      fixHint: "Zwiększ „Szerokość wkładki” do 1.8–2.4 mm lub użyj dyszy 0.2 mm.",
    });
  }

  if (dfm.clearance_mm < 0.1) {
    alerts.push({
      id: "tight-clearance",
      severity: "warning",
      badge: `Ciasny luz (${dfm.clearance_mm.toFixed(2)} mm)`,
      detail:
        "Luz poniżej 0.10 mm na stronę na większości drukarek FDM wymaga szlifowania lub wciskania na siłę.",
      fixHint:
        "Ustaw luz 0.15–0.25 mm albo wydrukuj najpierw „Test pasowania 25×25 mm”.",
    });
  } else if (dfm.clearance_mm > 0.35) {
    alerts.push({
      id: "loose-clearance",
      severity: "info",
      badge: `Duży luz (${dfm.clearance_mm.toFixed(2)} mm)`,
      detail:
        "Luz powyżej 0.35 mm na stronę sprawi, że wkładka może być wyraźnie luźna bez kropli kleju.",
      fixHint:
        "Dla pasowania na wcisk zmniejsz luz do 0.15–0.25 mm (sprawdź klockiem testowym).",
    });
  }

  // 5. Wysoki relief / strome iglice przy wysokim z_scale
  if (
    (dfm.max_slope_deg > 72 && dfm.relief_height_mm > 18) ||
    dfm.total_height_mm > 45
  ) {
    alerts.push({
      id: "steep-spire",
      severity: "info",
      badge: `Strome szczyty (${Math.round(dfm.max_slope_deg)}°)`,
      detail: `Wysoki relief (${dfm.relief_height_mm.toFixed(1)} mm, łącznie ${dfm.total_height_mm.toFixed(1)} mm) tworzy cienkie grzbiety wrażliwe na przegrzewanie końcówek.`,
      fixHint:
        "Rozważ lekkie zmniejszenie „Skali wysokości (Z)” lub włącz w slicerze minimalny czas warstwy (min layer time) i pełne chłodzenie.",
    });
  }

  return alerts;
}
